-- Prices.lua : valeur d'un objet. Prix de l'hôtel des ventes si connu, sinon prix vendeur.
-- GFT relève lui-même les prix de l'HV. Si Auctionator est installé, ses prix passent en premier (facultatif).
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

--------------------------------------------------------------------------------
-- Prix relevés par GFT : le moins cher vu à l'HV, par royaume et faction
--------------------------------------------------------------------------------
local SCAN_WAIT = 15 * 60 -- le jeu n'autorise une lecture complète que toutes les 15 min
local BATCH = 500         -- enchères lues d'un coup, pour ne pas figer le jeu

local function book()
  local key = tostring(ns.Call("GetRealmName") or "?") .. "-" .. tostring(ns.Call("UnitFactionGroup", "player") or "?")
  ns.db.ahPrices = ns.db.ahPrices or {}
  ns.db.ahPrices[key] = ns.db.ahPrices[key] or {}
  return ns.db.ahPrices[key]
end

-- Quand chaque prix a été vu (epoch), pour garder le plus récent face à Auctionator.
local function seen()
  local key = tostring(ns.Call("GetRealmName") or "?") .. "-" .. tostring(ns.Call("UnitFactionGroup", "player") or "?")
  ns.db.ahSeen = ns.db.ahSeen or {}
  ns.db.ahSeen[key] = ns.db.ahSeen[key] or {}
  return ns.db.ahSeen[key]
end

local function keep(best, id, price)
  if type(id) == "number" and type(price) == "number" and price > 0 and (not best[id] or price < best[id]) then best[id] = price end
end

local function save(best)
  local p, t, n, now = book(), seen(), 0, ns.now()
  for id, price in pairs(best) do p[id], t[id], n = price, now, n + 1 end
  return n
end

-- Toute recherche faite à l'HV par le joueur met les prix à jour.
function Pr.OnBrowse(results)
  local best = {}
  for _, r in ipairs(type(results) == "table" and results or {}) do
    keep(best, type(r.itemKey) == "table" and r.itemKey.itemID, r.minPrice)
  end
  save(best)
end

-- Lecture complète de l'HV. Renvoie nil, ou pourquoi c'est impossible.
function Pr.Scan()
  if not Pr.atAH then return L"ouvre d'abord l'hôtel des ventes." end
  local AH = _G.C_AuctionHouse
  if type(AH) ~= "table" or type(AH.ReplicateItems) ~= "function" then return L"lecture de l'HV impossible sur ce jeu." end
  if Pr.scan then return L"lecture déjà en cours." end
  local wait = SCAN_WAIT - (ns.now() - (ns.db.scanAt or 0))
  if wait > 0 then return (L"prochaine lecture possible dans %d min."):format(math.ceil(wait / 60)) end
  ns.db.scanAt = ns.now()
  Pr.scan = { best = {} }
  ns.Print(L"lecture des prix de l'HV, garde la fenêtre ouverte...")
  if not pcall(AH.ReplicateItems) then Pr.scan = nil; return L"le jeu a refusé la lecture de l'HV." end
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
  ns.Print((L"prix de l'HV enregistrés : %d objets."):format(save(scan.best)))
  if ns.UI.MarkChoices then ns.UI.MarkChoices() end
  ns.Session.RefreshPrices()
  ns.Fire("GPH_UPDATE")
end

function Pr.OnReplicate()
  local scan = Pr.scan
  if not scan or scan.total then return end
  local total = ns.Call(_G.C_AuctionHouse.GetNumReplicateItems) or 0
  if total == 0 then return end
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
  local wait = SCAN_WAIT - (ns.now() - (last or 0))
  if Pr.scan then lines[#lines + 1] = L"Scan en cours..."
  elseif not Pr.atAH then lines[#lines + 1] = L"Ouvre l'hôtel des ventes, puis clique."
  elseif wait > 0 then lines[#lines + 1] = (L"Prochain scan possible dans %d min (limite du jeu)."):format(math.ceil(wait / 60))
  else lines[#lines + 1] = L"Clique pour lire tous les prix de l'HV." end
  return table.concat(lines, "\n")
end

function Pr.HasPrices() return Pr.HasAuctionator() or next(book()) ~= nil end

function Pr.Init()
  ns.On("AUCTION_HOUSE_SHOW", function()
    Pr.atAH = true
    if ns.UI.MarkChoices then ns.UI.MarkChoices() end
    Pr.WatchAuctionator()
    -- Auctionator fait déjà sa propre lecture, et le jeu n'en permet qu'une.
    if ns.db.autoScan and not Pr.HasAuctionator() and ns.now() - (ns.db.scanAt or 0) >= SCAN_WAIT then
      _G.C_Timer.After(1, function() if Pr.atAH then Pr.Scan() end end)
    end
  end)
  ns.On("AUCTION_HOUSE_CLOSED", function()
    Pr.atAH = false
    if ns.UI.MarkChoices then ns.UI.MarkChoices() end
    if Pr.scan then Pr.scan = nil; ns.Print(L"HV fermé trop tôt : prix non enregistrés.") end
  end)
  ns.On("REPLICATE_ITEM_LIST_UPDATE", function() Pr.OnReplicate() end)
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

-- Prix HV et son âge en jours (nil : inconnu). Le plus récent des deux sources ; le même jour, Auctionator.
function Pr.AuctionPrice(itemId, link)
  local a, aAge = Pr.AuctionatorPrice(itemId, link)
  local g = itemId and book()[itemId]
  local t = itemId and seen()[itemId]
  local gAge = t and math.max(0, math.floor((ns.now() - t) / 86400)) or nil
  if g and (not a or gAge and (aAge == nil or gAge < aAge)) then return g, gAge end
  if a then return a, aAge end
  return nil
end

function Pr.AuctionatorPrice(itemId, link)
  if not Pr.HasAuctionator() then return nil end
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

-- Prix HV unitaire (nil si invendable à l'HV ou prix inconnu) + raison.
function Pr.AHUnit(entry)
  if not Pr.AHSellable(entry) then return nil, entry.quality == 0 and "gris" or "lié" end
  if entry.ah then return entry.ah end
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
function Pr.Group(entry)
  local q = entry.quality
  if q == 1 then return ns.Session.IsGear(entry.id) and "white" or "mats" end
  return ({ [2] = "green", [3] = "blue", [4] = "epic", [5] = "epic" })[q]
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
  if mode ~= "vendor" and entry.ah and not noAH then
    if mode == "ah" or entry.ah > vendor then return entry.ah, L"HV" end
  end
  if vendor > 0 then return vendor, "vendeur" end
  if mode == "ah" and entry.ah and not noAH then return entry.ah, L"HV" end
  return 0, nil
end

function Pr.ModeText()
  local mode = ns.db.priceMode or "auto"
  if mode == "vendor" then return L"prix vendeur" end
  local ok = Pr.HasPrices()
  if mode == "ah" then return ok and L"prix HV" or L"prix HV : aucun pour l'instant, ouvre l'hôtel des ventes" end
  return ok and L"HV si connu, sinon vendeur" or L"prix vendeur (ouvre l'hôtel des ventes pour avoir ceux de l'HV)"
end
