-- Prices.lua : valeur d'un objet. Prix de l'hôtel des ventes si connu, sinon prix vendeur.
-- GFT relève lui-même les prix de l'HV. Si Auctionator est installé, ses prix passent en premier (facultatif, réglable).
local _, ns = ...
local L = ns.L
local Pr = ns.Module("Prices")

local CALLER = "GoldFarmTool"

-- Infos d'objet : nom, lien, qualité, prix vendeur (cuivre), lié quand ramassé.
function Pr.ItemInfo(item)
  local getInfo = (_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo
  local name, link, quality, _, _, _, _, _, _, _, sellPrice, _, _, bindType = ns.Call(getInfo, item)
  return name, link, quality, sellPrice, bindType
end

function Pr.HasAuctionator()
  local A = _G.Auctionator
  return type(A) == "table" and type(A.API) == "table" and type(A.API.v1) == "table"
    and type(A.API.v1.GetAuctionPriceByItemID) == "function"
end

-- Source des prix HV vraiment utilisée : auctionator | gft (choix du joueur, et Auctionator absent = GFT).
function Pr.Source()
  return ns.db.ahSource ~= "gft" and Pr.HasAuctionator() and "auctionator" or "gft"
end

-- Auctionator lit-il l'HV tout seul ? Son scan automatique est coupé d'origine : GFT scanne alors à sa place.
-- Réglage illisible, ou lecture complète réservée à Auctionator (une seule par 15 min) : on le laisse faire.
function Pr.AuctionatorScans()
  local C = _G.Auctionator and _G.Auctionator.Config
  if type(C) ~= "table" or type(C.Get) ~= "function" or type(C.Options) ~= "table" then return true end
  local function get(key)
    if key == nil then return nil end
    local ok, v = pcall(C.Get, key)
    if ok then return v end
  end
  return get(C.Options.AUTOSCAN) ~= false or get(C.Options.REPLICATE_SCAN) == true
end

-- Change la source : le butin et les consommables en cours sont réévalués tout de suite.
function Pr.SetSource(source)
  ns.db.ahSource = source
  for _, mode in ipairs({ "farm", "dungeon" }) do ns.Session.In(mode, ns.Session.RefreshPrices) end
  ns.Fire("GPH_UPDATE")
end

--------------------------------------------------------------------------------
-- Prix relevés par GFT : le moins cher vu à l'HV, par royaume et faction
--------------------------------------------------------------------------------
local SCAN_WAIT = 15 * 60 -- le jeu n'autorise une lecture complète que toutes les 15 min
local RETRY = 5 * 60      -- scan refusé : nouvel essai possible après
local NO_REPLY = 180      -- secondes sans réponse : le jeu a refusé sans le dire
local BATCH = 500         -- enchères lues d'un coup, pour ne pas figer le jeu

-- Les prix sont rangés par « royaume-faction ». La clé est gardée dès que le jeu donne les deux.
local realmKey
local function realm(field)
  local key = realmKey
  if not key then
    local name, faction = ns.Call("GetRealmName"), ns.Call("UnitFactionGroup", "player")
    key = tostring(name or "?") .. "-" .. tostring(faction or "?")
    if name and faction then realmKey = key end
  end
  local all = ns.db[field] or {}
  ns.db[field] = all
  all[key] = all[key] or {}
  return all[key]
end

local function book() return realm("ahPrices") end
-- Quand chaque prix a été vu (epoch), pour garder le plus récent face à Auctionator.
local function seen() return realm("ahSeen") end

local function keep(best, id, price)
  if type(id) == "number" and type(price) == "number" and price > 0 and (not best[id] or price < best[id]) then best[id] = price end
end

--------------------------------------------------------------------------------
-- Historique des prix : le plus bas vu chaque jour, gardé quelques jours, pour suivre la tendance.
--------------------------------------------------------------------------------
Pr.TREND_DAYS = 7 -- jours montrés dans le graphique
Pr.KEEP_DAYS = 8  -- jours gardés par GFT (Auctionator garde les siens)

local function dayOf(t) return math.floor(t / 86400) end
Pr.Day = dayOf

local function hist() return realm("ahHist") end

local function prune(days, today)
  for d in pairs(days) do if d <= today - Pr.KEEP_DAYS then days[d] = nil end end
end

-- Jours trop vieux retirés de tout l'historique (une fois par connexion).
function Pr.PruneHistory()
  local h, today = hist(), dayOf(ns.now())
  for id, days in pairs(h) do
    prune(days, today)
    if next(days) == nil then h[id] = nil end
  end
end

local function save(best)
  local p, t, h, n, now = book(), seen(), hist(), 0, ns.now()
  local today = dayOf(now)
  for id, price in pairs(best) do
    p[id], t[id], n = price, now, n + 1
    local days = h[id]
    if not days then days = {}; h[id] = days end
    if not days[today] or price < days[today] then days[today] = price end
    prune(days, today)
  end
  return n
end

-- Historique d'Auctionator (facultatif) : un prix bas et un prix haut par jour. id : objet, ou clé d'Auctionator.
function Pr.AuctionatorHistory(id)
  if ns.db.ahSource == "gft" then return {} end
  local A = _G.Auctionator
  local db = type(A) == "table" and A.Database
  local zero = type(A) == "table" and type(A.Constants) == "table" and A.Constants.SCAN_DAY_0
  if not id or type(db) ~= "table" or type(db.GetPriceHistory) ~= "function" or type(zero) ~= "number" then return {} end
  local ok, rows = pcall(db.GetPriceHistory, db, tostring(id))
  local out = {}
  for _, r in ipairs(ok and type(rows) == "table" and rows or {}) do
    if type(r) == "table" and type(r.rawDay) == "number" then
      out[#out + 1] = { day = dayOf(r.rawDay * 86400 + zero), lo = r.minSeen, hi = r.maxSeen }
    end
  end
  return out
end

-- Prix HV des derniers jours, du plus ancien au plus récent : { day, lo, hi }.
-- lo : le moins cher vu ce jour-là ; hi : le plus haut de ces prix bas (le pic du jour).
function Pr.History(id, days)
  local today = dayOf(ns.now())
  local from, byDay, list = today - (days or Pr.TREND_DAYS) + 1, {}, {}
  local function add(d, lo, hi)
    if type(d) ~= "number" or d < from or d > today or type(lo) ~= "number" or lo <= 0 then return end
    hi = type(hi) == "number" and hi > lo and hi or lo
    local p = byDay[d]
    if not p then
      p = { day = d, lo = lo, hi = hi }
      byDay[d] = p
      list[#list + 1] = p
    else
      p.lo, p.hi = math.min(p.lo, lo), math.max(p.hi, hi)
    end
  end
  for d, price in pairs(id and hist()[id] or {}) do add(d, price) end
  for _, r in ipairs(Pr.AuctionatorHistory(id)) do add(r.day, r.lo, r.hi) end
  table.sort(list, function(a, b) return a.day < b.day end)
  return list
end

Pr.TREND_SPAN = 3 -- jours : « il y a 3 jours il valait... »

-- Tendance : prix du dernier jour connu comparé à celui d'il y a 3 jours (ou au plus ancien connu).
function Pr.Trend(points)
  local last = points[#points]
  if not last then return nil end
  local t = { now = last.lo, nowDay = last.day, peak = last.hi, peakDay = last.day, low = last.lo, lowDay = last.day, days = #points }
  for i = #points - 1, 1, -1 do
    if points[i].day <= last.day - Pr.TREND_SPAN then t.ref = points[i]; break end
  end
  t.ref = t.ref or (#points > 1 and points[1] or nil)
  for _, p in ipairs(points) do
    if p.hi > t.peak then t.peak, t.peakDay = p.hi, p.day end
    if p.lo < t.low then t.low, t.lowDay = p.lo, p.day end
  end
  if t.ref then t.pct = (last.lo - t.ref.lo) * 100 / t.ref.lo end
  return t
end

-- Conseil de vente, d'après les prix des derniers jours :
-- sell : bien au-dessus de son prix habituel ; hold : bien en dessous ; vendor : le PNJ paie plus que l'HV net ;
-- dear : il ne reste que des annonces bien trop chères (équipement) ; ok : prix normal. nil : invendable à l'HV ou pas assez de jours relevés.
Pr.ADVICE_GAP = 0.15 -- écart avec le prix habituel (médiane des derniers jours) pour conseiller d'agir
Pr.ADVICE_DAYS = 3   -- jours relevés nécessaires
Pr.DEAR = 1.5        -- annonce la moins chère / prix retenu : au-delà, trop cher pour y croire

local function median(points)
  local v = {}
  for _, p in ipairs(points) do v[#v + 1] = p.lo end
  table.sort(v)
  local n = #v
  return n % 2 == 1 and v[(n + 1) / 2] or (v[n / 2] + v[n / 2 + 1]) / 2
end

function Pr.Advice(entry, points)
  if not entry or not entry.id then return nil end
  if entry.quality == nil or entry.vendor == nil then Pr.Refresh(entry) end
  if entry.quality == nil or not Pr.AHSellable(entry) then return nil end
  points = points or Pr.History(entry.id)
  local t = Pr.Trend(points)
  if not t then return nil end
  local price, _, ask = Pr.AuctionPrice(entry.id, entry.link)
  local dear = price and ask > price * Pr.DEAR
  local net = Pr.Net(dear and price or t.now)
  if (entry.vendor or 0) >= net then return { kind = "vendor", net = net } end
  if dear then return { kind = "dear", net = net } end
  if #points < Pr.ADVICE_DAYS then return nil end
  local usual = median(points)
  local gap = usual > 0 and (t.now - usual) / usual or 0
  local a = { usual = usual, pct = math.floor(math.abs(gap) * 100 + 0.5), net = net }
  a.kind = gap >= Pr.ADVICE_GAP and "sell" or gap <= -Pr.ADVICE_GAP and "hold" or "ok"
  return a
end

-- Toute recherche faite à l'HV par le joueur met les prix à jour.
function Pr.OnBrowse(results)
  local best = {}
  for _, r in ipairs(type(results) == "table" and results or {}) do
    keep(best, type(r.itemKey) == "table" and r.itemKey.itemID, r.minPrice)
  end
  save(best)
end

-- Secondes avant de pouvoir relancer un scan (0 : tout de suite).
-- Le jeu n'en accepte qu'un toutes les 15 min, tous addons confondus.
function Pr.ScanWait()
  local now = ns.now()
  return math.max(0, SCAN_WAIT - (now - (ns.db.scanAt or 0)), Pr.refusedAt and RETRY - (now - Pr.refusedAt) or 0)
end

-- Un autre addon vient-il de demander ce scan ? Sa liste arrive pour tout le monde : inutile d'en demander une autre.
function Pr.OtherScanning()
  return Pr.otherAt ~= nil and ns.now() - Pr.otherAt < NO_REPLY
end

-- Scan demandé mais jamais reçu : il ne compte pas comme fait.
local function dropScan(scan)
  ns.db.scanAt, Pr.refusedAt, Pr.scan = scan.before, ns.now(), nil
  if ns.UI.MarkChoices then ns.UI.MarkChoices() end
end

function Pr.OnRefused()
  local scan = Pr.scan
  if not scan or scan.total then return end
  dropScan(scan)
  ns.Print(L"scan refusé : le jeu n'en permet qu'un toutes les 15 min, tous addons confondus. Nouvel essai dans 5 min.")
end

-- Lecture complète de l'HV. Renvoie nil, ou pourquoi c'est impossible.
function Pr.Scan()
  if not Pr.atAH then return L"ouvre d'abord l'hôtel des ventes." end
  local AH = _G.C_AuctionHouse
  if type(AH) ~= "table" or type(AH.ReplicateItems) ~= "function" then return L"lecture de l'HV impossible sur ce jeu." end
  if Pr.scan then return L"lecture déjà en cours." end
  if Pr.OtherScanning() then return L"un autre addon scanne déjà l'HV, GFT prendra ses prix. Garde la fenêtre ouverte." end
  local wait = Pr.ScanWait()
  if wait > 0 then return (L"prochaine lecture possible dans %d min."):format(math.ceil(wait / 60)) end
  local scan = { best = {}, before = ns.db.scanAt, at = ns.now() }
  ns.db.scanAt, Pr.scan = scan.at, scan
  ns.Print(L"lecture des prix de l'HV, garde la fenêtre ouverte...")
  Pr.asking = true
  local ok = pcall(AH.ReplicateItems)
  Pr.asking = false
  if not ok then dropScan(scan); return L"le jeu a refusé la lecture de l'HV." end
  _G.C_Timer.After(NO_REPLY, function() if Pr.scan == scan and ns.now() - scan.at >= NO_REPLY then Pr.OnRefused() end end)
  if ns.UI.MarkChoices then ns.UI.MarkChoices() end
end

function Pr.ReadBatch(scan)
  if Pr.scan ~= scan then return end -- HV fermé entre-temps
  local AH = _G.C_AuctionHouse
  local stop = math.min(scan.next + BATCH, scan.total)
  for i = scan.next, stop - 1 do
    local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = ns.Call(AH.GetReplicateItemInfo, i)
    if type(buyout) == "number" and type(count) == "number" and count > 0 then keep(scan.best, id, math.floor(buyout / count)) end
  end
  scan.next = stop
  if stop < scan.total then
    _G.C_Timer.After(0.05, function() Pr.ReadBatch(scan) end)
    return
  end
  Pr.scan = nil
  ns.Print((L"prix de l'HV enregistrés : %d objets."):format(save(scan.best)) .. (scan.other and L" (scan d'un autre addon)" or ""))
  if ns.UI.MarkChoices then ns.UI.MarkChoices() end
  ns.Session.RefreshPrices()
  ns.Fire("GPH_UPDATE")
end

-- Liste complète reçue, demandée par GFT ou par un autre addon : dans les deux cas, GFT la lit.
function Pr.OnReplicate()
  local scan, now = Pr.scan, ns.now()
  if scan and scan.total then return end
  -- Le jeu peut annoncer plusieurs fois la même liste.
  if not scan and (not Pr.atAH or Pr.listAt and now - Pr.listAt < 60) then return end
  local total = ns.Call(_G.C_AuctionHouse and _G.C_AuctionHouse.GetNumReplicateItems) or 0
  if total == 0 then return end
  if not scan then
    scan = { best = {}, other = true }
    Pr.scan, ns.db.scanAt = scan, now -- le scan permis par le jeu est utilisé
  end
  Pr.listAt, Pr.otherAt, Pr.refusedAt = now, nil, nil
  scan.total, scan.next = total, 0
  Pr.ReadBatch(scan)
end

-- Infobulle du bouton Scanner : où on en est.
function Pr.ScanText()
  local n = 0
  for _ in pairs(book()) do n = n + 1 end
  local lines = { (L"%d prix relevés par GFT, sans autre addon."):format(n) }
  local last = ns.db.scanAt
  if last then lines[#lines + 1] = (L"Dernier scan : il y a %s."):format(ns.FormatTime(ns.now() - last)) end
  local wait = Pr.ScanWait()
  if Pr.scan or Pr.OtherScanning() then lines[#lines + 1] = L"Scan en cours..."
  elseif not Pr.atAH then lines[#lines + 1] = L"Ouvre l'hôtel des ventes, puis clique."
  elseif wait > 0 then lines[#lines + 1] = (L"Prochain scan possible dans %d min (limite du jeu)."):format(math.ceil(wait / 60))
  else lines[#lines + 1] = L"Clique pour lire tous les prix de l'HV." end
  return table.concat(lines, "\n")
end

function Pr.HasPrices() return Pr.Source() == "auctionator" or next(book()) ~= nil end

function Pr.Init()
  Pr.PruneHistory()
  ns.On("AUCTION_HOUSE_SHOW", function()
    Pr.atAH = true
    if ns.UI.MarkChoices then ns.UI.MarkChoices() end
    Pr.WatchAuctionator()
    -- Rien à faire si les prix viennent d'Auctionator et qu'il scanne déjà.
    if ns.db.autoScan and not (Pr.Source() == "auctionator" and Pr.AuctionatorScans()) and Pr.ScanWait() <= 0 then
      _G.C_Timer.After(1, function() if Pr.atAH and not Pr.OtherScanning() then Pr.Scan() end end)
    end
  end)
  ns.On("AUCTION_HOUSE_CLOSED", function()
    Pr.atAH = false
    if ns.UI.MarkChoices then ns.UI.MarkChoices() end
    Pr.otherAt = nil
    if Pr.scan then
      if not Pr.scan.total then dropScan(Pr.scan) end
      Pr.scan = nil
      ns.Print(L"HV fermé trop tôt : prix non enregistrés.")
    end
  end)
  ns.On("REPLICATE_ITEM_LIST_UPDATE", function() Pr.OnReplicate() end)
  ns.On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() Pr.OnRefused() end)
  -- Scan demandé par un autre addon : le savoir évite d'en demander un second, que le jeu refuserait.
  local AH = _G.C_AuctionHouse
  if type(_G.hooksecurefunc) == "function" and type(AH) == "table" and type(AH.ReplicateItems) == "function" then
    pcall(_G.hooksecurefunc, AH, "ReplicateItems", function() if not Pr.asking then Pr.otherAt = ns.now() end end)
  end
  ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
    Pr.OnBrowse(ns.Call(_G.C_AuctionHouse and _G.C_AuctionHouse.GetBrowseResults))
  end)
  ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(_, added) Pr.OnBrowse(added) end)
end

-- Scan d'Auctionator fini : les prix de la session suivent tout de suite.
function Pr.WatchAuctionator()
  if Pr.watching or not Pr.HasAuctionator() then return end
  local api = _G.Auctionator.API.v1
  if type(api.RegisterForDBUpdate) ~= "function" then return end
  Pr.watching = pcall(api.RegisterForDBUpdate, CALLER, function()
    ns.Session.RefreshPrices()
    ns.Fire("GPH_UPDATE")
  end)
end

--------------------------------------------------------------------------------
-- Équipement : une annonce n'est pas une vente
-- Un vert « de l'épervier », « de protection... » n'a souvent que 1 à 3 annonces à l'HV. Les moins chères parties,
-- il reste celle à 50 po d'un objet qui se vend 3 po. GFT compte donc au plus le prix bas habituel des derniers jours.
--------------------------------------------------------------------------------
Pr.GEAR_DAYS = 3 -- jours relevés pour se fier aux prix d'un suffixe précis ; en dessous, ceux de l'objet en général

-- Clé d'Auctionator pour ce suffixe précis (« de l'épervier »), nil si l'objet n'en a pas.
local function suffixKey(id, link)
  local U = type(_G.Auctionator) == "table" and _G.Auctionator.Utilities
  if not link or type(U) ~= "table" or type(U.DBKeyFromLink) ~= "function" then return nil end
  local key
  pcall(U.DBKeyFromLink, link, function(keys) key = type(keys) == "table" and keys[1] or nil end)
  return type(key) == "string" and key ~= tostring(id) and key or nil
end

-- Prix bas habituel : le quart le moins cher des jours relevés. Renvoie aussi le nombre de jours.
local function usualLow(byDay)
  local v = {}
  for _, price in pairs(byDay) do v[#v + 1] = price end
  table.sort(v)
  return v[math.max(1, math.ceil(#v / 4))], #v
end

local function addDays(byDay, rows)
  for _, r in ipairs(rows) do
    if type(r.lo) == "number" and r.lo > 0 then byDay[r.day] = math.min(byDay[r.day] or r.lo, r.lo) end
  end
  return byDay
end

function Pr.GearPrice(id, link, price)
  if not price or not ns.Session.IsGear(id) then return price end
  local key = suffixKey(id, link)
  local low, days = nil, 0
  if key then low, days = usualLow(addDays({}, Pr.AuctionatorHistory(key))) end
  if days < Pr.GEAR_DAYS then
    local all = {}
    for d, p in pairs(hist()[id] or {}) do all[d] = p end
    local base = usualLow(addDays(all, Pr.AuctionatorHistory(id)))
    low = low and base and math.min(low, base) or low or base
  end
  return low and math.min(price, low) or price
end

-- Prix HV retenu et son âge en jours (nil : inconnu), puis le prix de l'annonce la moins chère en ce moment.
function Pr.AuctionPrice(itemId, link)
  local price, age = Pr.LastPrice(itemId, link)
  if not price then return nil end
  return Pr.GearPrice(itemId, link, price), age, price
end

-- Dernier prix vu. Le plus récent des deux sources ; le même jour, Auctionator.
function Pr.LastPrice(itemId, link)
  local a, aAge = Pr.AuctionatorPrice(itemId, link)
  local g = itemId and book()[itemId]
  local t = itemId and seen()[itemId]
  local gAge = t and math.max(0, math.floor((ns.now() - t) / 86400)) or nil
  if g and (not a or gAge and (aAge == nil or gAge < aAge)) then return g, gAge end
  if a then return a, aAge end
  return nil
end

function Pr.AuctionatorPrice(itemId, link)
  if Pr.Source() ~= "auctionator" then return nil end
  local api = _G.Auctionator.API.v1
  local price, age
  if link and type(api.GetAuctionPriceByItemLink) == "function" then
    price = ns.Call(api.GetAuctionPriceByItemLink, CALLER, link)
    if type(api.GetAuctionAgeByItemLink) == "function" then age = ns.Call(api.GetAuctionAgeByItemLink, CALLER, link) end
  end
  if (type(price) ~= "number" or price <= 0) and itemId then
    price = ns.Call(api.GetAuctionPriceByItemID, CALLER, itemId)
    age = nil
  end
  if age == nil and itemId and type(api.GetAuctionAgeByItemID) == "function" then
    age = ns.Call(api.GetAuctionAgeByItemID, CALLER, itemId)
  end
  if type(price) == "number" and price > 0 then return price, type(age) == "number" and age or nil end
  return nil
end

Pr.OLD = 2 -- jours : un prix plus vieux est affiché en gris

-- Met à jour les prix connus d'une entrée de butin (appelé au ramassage puis à l'affichage).
function Pr.Refresh(entry)
  local _, link, quality, sellPrice, bindType = Pr.ItemInfo(entry.link or entry.id)
  if link and not entry.link then entry.link = link end
  if quality then entry.quality = quality end
  if type(sellPrice) == "number" then entry.vendor = sellPrice end
  if bindType then entry.bind = bindType end
  local ah, age = Pr.AuctionPrice(entry.id, entry.link)
  if ah then entry.ah, entry.ahAge = ah, age end
end

-- Peut-on le vendre à l'HV ? Non pour les objets gris, liés quand ramassés et objets de quête.
function Pr.AHSellable(entry)
  return entry.quality ~= 0 and entry.bind ~= 1 and entry.bind ~= 4
end

-- L'HV garde 5 % de chaque vente : tout ce que GFT compte est le prix net, ce que le joueur touche vraiment.
Pr.CUT = 0.05
function Pr.Net(price) return price and math.floor(price * (1 - Pr.CUT) + 0.5) end

-- Prix HV net unitaire (nil si invendable à l'HV ou prix inconnu) + raison.
function Pr.AHUnit(entry)
  if not Pr.AHSellable(entry) then return nil, entry.quality == 0 and "gris" or "lié" end
  if entry.ah then return Pr.Net(entry.ah) end
  return nil, "pas de prix"
end

-- Règles par qualité : chaque groupe suit la source générale, ou force HV / vendeur.
-- Ex. : les cuirs au prix HV, les armes blanches au prix PNJ.
Pr.GROUPS = {
  { key = "mats", label = "Blancs : matériaux", color = { 1, 1, 1 } },
  { key = "white", label = "Blancs : équipement", color = { 1, 1, 1 } },
  { key = "green", label = "Verts", color = { 0.12, 1, 0 } },
  { key = "blue", label = "Bleus", color = { 0, 0.44, 0.87 } },
  { key = "epic", label = "Violets", color = { 0.64, 0.21, 0.93 } },
}

-- Groupe d'un objet (nil : gris ou qualité inconnue, toujours au prix vendeur).
local GROUP_OF = { [2] = "green", [3] = "blue", [4] = "epic", [5] = "epic" }
function Pr.Group(entry)
  local q = entry.quality
  if q == 1 then return ns.Session.IsGear(entry.id) and "white" or "mats" end
  return GROUP_OF[q]
end

-- Source retenue pour cet objet : auto | ah | vendor.
function Pr.Mode(entry)
  local rules, group = ns.db.priceRules, Pr.Group(entry)
  return rules and group and rules[group] or ns.db.priceMode or "auto"
end

function Pr.SetRule(group, mode)
  ns.db.priceRules = ns.db.priceRules or {}
  ns.db.priceRules[group] = mode
  ns.Fire("GPH_UPDATE")
end

function Pr.SetMode(mode)
  ns.db.priceMode = mode
  ns.Fire("GPH_UPDATE")
end

-- Prix unitaire retenu + source ("HV", "vendeur" ou nil si aucun prix).
function Pr.UnitValue(entry)
  local mode = Pr.Mode(entry)
  local vendor = entry.vendor or 0
  -- Objets gris ou liés quand ramassés : invendables à l'HV.
  local noAH = not Pr.AHSellable(entry)
  local net = Pr.Net(entry.ah)
  if mode ~= "vendor" and net and not noAH then
    if mode == "ah" or net > vendor then return net, L"HV" end
  end
  if vendor > 0 then return vendor, "vendeur" end
  if mode == "ah" and net and not noAH then return net, L"HV" end
  return 0, nil
end

function Pr.ModeText()
  local mode = ns.db.priceMode or "auto"
  if mode == "vendor" then return L"prix vendeur" end
  local ok = Pr.HasPrices()
  if mode == "ah" then return ok and L"prix HV" or L"prix HV : aucun pour l'instant, ouvre l'hôtel des ventes" end
  return ok and L"HV si connu, sinon vendeur" or L"prix vendeur (ouvre l'hôtel des ventes pour avoir ceux de l'HV)"
end
