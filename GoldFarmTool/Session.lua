-- Session.lua : session de farm en cours (chrono, kills, butin), statistiques, historique.
local _, ns = ...
local S = ns.Module("Session")

local upgrade

local ZONE_FNS = { "GetRealZoneText", "GetZoneText" }
local function zoneName()
  for _, fn in ipairs(ZONE_FNS) do
    local z = ns.Call(fn)
    if type(z) == "string" and z ~= "" then return z end
  end
  return "?"
end
S.ZoneName = zoneName

-- Compte les kills et récoltes par zone : la session est rangée là où tu as vraiment farmé,
-- même si le chrono a démarré en ville.
local function countZone(s)
  local z = zoneName()
  if z == "?" then return end
  s.zoneHits = s.zoneHits or {}
  s.zoneHits[z] = (s.zoneHits[z] or 0) + 1
end

function S.FarmZone(s)
  local best, hits
  for z, n in pairs(s.zoneHits or {}) do
    if not hits or n > hits or (n == hits and z < best) then best, hits = z, n end
  end
  return best or s.zone or zoneName()
end

function S.New()
  return {
    created = ns.now(),
    elapsed = 0,        -- secondes déjà chronométrées (hors période en cours)
    running = false,
    runStart = nil,     -- epoch du dernier « démarrer »
    money = 0,          -- or brut ramassé (cuivre)
    kills = 0,
    mobs = {},          -- [nom] = { n =, money =, loot = { [itemId] = qté } }
    items = {},         -- [itemId] = { id, link, name, qty, times, opened, quality, vendor, ah, bind }
    cats = {},          -- [activité] = { n = actions, money =, loot = {} } (pêche, minage, monstres...)
    containers = {},    -- [nom de la malle] = { n = ouvertures, money =, loot = {} }
    destroyed = {},     -- [nom de l'objet désenchanté] = { n =, money =, loot = {} }
    used = {},          -- consommables utilisés : [itemId] = { id, link, qty, quality, vendor, ah, bind, at, dur }
    zone = nil,
    goalAlerted = false,
    targetAlerted = false, -- objectif d'or atteint (annoncé une fois)
    walletStart = ns.Call("GetMoney"),
  }
end

-- Trois sessions : « farm » (extérieur), « dungeon » (run de donjon) et « craft » (métiers, voir Craft.lua). Sans précision,
-- celle qui enregistre : craft quand son chrono tourne (jamais en donjon), dungeon en donjon, et dehors tant que son chrono tourne ou qu'il s'est arrêté en sortant (entre
-- deux runs, rien ne compte), sauf si le farm a été relancé à la main.
-- S.In(mode, fn) travaille sur l'autre (affichage, boutons).
S.MODES = { "farm", "dungeon", "craft" }
local SLOT = { farm = "session", dungeon = "run", craft = "craft" }
function S.Mode()
  if S.forced then return S.forced end
  local run, farm, craft = ns.char.run, ns.char.session, ns.char.craft
  if type(craft) == "table" and craft.running and not ns.char.inDungeon then return "craft" end
  if type(run) ~= "table" then return ns.char.inDungeon and "dungeon" or "farm" end
  local away = run.away and not (type(farm) == "table" and farm.running)
  return (ns.char.inDungeon or run.running or away) and "dungeon" or "farm"
end

function S.In(mode, fn, ...)
  local before = S.forced
  S.forced = mode
  local ok, a, b, c = pcall(fn, ...)
  S.forced = before
  if not ok then error(a, 0) end
  return a, b, c
end

local function slot() return SLOT[S.Mode()] end

function S.Set(s) ns.char[slot()] = s end

function S.Get()
  local key = slot()
  if type(ns.char[key]) ~= "table" then ns.char[key] = S.New() end
  return upgrade(ns.char[key])
end

function S.Elapsed()
  local s = S.Get()
  local e = s.elapsed or 0
  if s.running and s.runStart then e = e + math.max(0, ns.now() - s.runStart) end
  return e
end

-- Courbe de l'or par heure : un point toutes les 10 s, puis de plus en plus espacés (40 points au plus, toute la session).
function S.Sample()
  local s, e = S.Get(), S.Elapsed()
  if not s.running or e < 30 then return end
  local c = s.curve or { step = 10 }
  if c.at and e - c.at < c.step then return end
  s.curve = c
  c[#c + 1], c.at = math.floor(S.Stats().gph or 0), e
  if #c < 40 then return end
  for i = 1, 20 do c[i] = c[i * 2] end
  for i = 40, 21, -1 do c[i] = nil end
  c.step = c.step * 2
end

-- "stopped" (jamais démarré), "running", "paused"
function S.State()
  local s = S.Get()
  if s.running then return "running" end
  if (s.elapsed or 0) > 0 or s.kills > 0 or s.money > 0 or next(s.items) or s.trades and #s.trades > 0 then return "paused" end
  return "stopped"
end

function S.Start()
  local s = S.Get()
  if s.running then return end
  if S.State() == "stopped" then -- vrai début : pas l'heure ni l'or du dernier Reset / Annuler
    s.created, s.walletStart, s.hold = ns.now(), ns.Call("GetMoney"), nil
  end
  s.running, s.autoPaused, s.away, s.byCraft = true, nil, nil, nil
  s.runStart = ns.now()
  s.zone = s.zone or zoneName()
  if not s.walletStart then s.walletStart = ns.Call("GetMoney") end
  ns.Supplies.TakePrep()
  ns.Fire("GPH_UPDATE")
end

function S.Pause()
  local s = S.Get()
  if not s.running then return end
  s.elapsed = S.Elapsed()
  s.running, s.autoPaused = false, nil
  s.runStart, s.pausedAt = nil, ns.now()
  ns.Fire("GPH_UPDATE")
end

function S.Toggle()
  if S.Get().running then S.Pause() else S.Start() end
end

-- Un seul chrono tourne à la fois : celui-ci démarre, les autres s'arrêtent.
function S.StartOnly(mode)
  for _, m in ipairs(S.MODES) do
    if m ~= mode then
      S.In(m, function()
        local s = S.Get()
        local was = s.running
        S.Pause()
        if m == "farm" and mode == "craft" then s.byCraft = was or s.byCraft end -- le prochain monstre le relancera
        if m == "craft" and mode == "farm" then s.autoPaused = nil end -- choix du joueur : il ne reviendra pas tout seul
      end)
    end
  end
  S.In(mode, S.Start)
end

-- Métiers tourne encore et un monstre meurt, une plante est cueillie : retour au farm, sauf s'il avait été arrêté à la main.
local function leaveCraft()
  if S.Mode() ~= "craft" or not ns.db.autoStart then return end
  local farm = S.In("farm", S.Get)
  if not farm.byCraft and (farm.hold or S.In("farm", S.State) ~= "stopped") then return end
  S.StartOnly("farm")
  if ns.char.view == "craft" then ns.UI.SetView("farm") end
  ns.Print(ns.L"retour au farm : Métiers est en pause.")
end
local OUTDOOR = { herb = true, mining = true, skinning = true }

-- Faut-il enregistrer ce kill / ce butin ? En pause : non. Arrêté + démarrage auto : on démarre.
function S.Accepting()
  if S.Mode() == "craft" then return false end -- Métiers ne compte que les paiements
  local s = S.Get()
  if s.running then return true end
  -- Annuler bloque le démarrage auto dehors (monstres au passage), jamais en donjon.
  local dungeon = S.Mode() == "dungeon" and ns.char.inDungeon
  local auto = ns.db.autoStart
  if dungeon then auto = ns.Dungeon.AutoStart() end
  if auto and (S.State() == "stopped" and (not s.hold or dungeon) or s.byCraft) then
    S.Start()
    return true
  end
  -- De retour dans le donjon après une sortie : le premier butin relance le chrono, comme un combat.
  if dungeon and s.away and auto then
    S.Start()
    return true
  end
  return false
end

-- Libellés des activités (source du butin) et nom d'une « action » de chaque activité.
S.CATS = {
  { key = "mobs", label = "Monstres", title = "Cadavres", action = "cadavre", actions = "cadavres" },
  { key = "fishing", label = "Pêche", title = "Prises", action = "prise", actions = "prises" },
  { key = "herb", label = "Herboristerie", title = "Plantes", action = "plante", actions = "plantes" },
  { key = "mining", label = "Minage", title = "Filons", action = "filon", actions = "filons" },
  { key = "skinning", label = "Dépeçage", title = "Dépeçages", action = "dépeçage", actions = "dépeçages" },
  { key = "container", label = "Malles ouvertes", title = "Malles ouvertes", action = "malle", actions = "malles" },
  { key = "chest", label = "Coffres au sol", title = "Coffres", action = "coffre", actions = "coffres" },
  { key = "disenchant", label = "Désenchantement", title = "Désenchantés", action = "désenchantement", actions = "désenchantements" },
  { key = "other", label = "Autre", title = "Autres butins", action = "butin", actions = "butins" },
}
S.CAT = {}
for _, c in ipairs(S.CATS) do S.CAT[c.key] = c end

-- Compte un « seau » : { n = actions, money =, loot = { [itemId] = qté } }
local function bucket(tbl, key)
  key = key or "Inconnu"
  local b = tbl[key]
  if not b then b = { n = 0, money = 0, loot = {} }; tbl[key] = b end
  return b
end

-- Arme ou armure : ça ne s'ouvre pas. Une « malle » de ce genre a été désenchantée.
-- La classe d'un objet ne change jamais : demandée au jeu une fois (prix recalculés chaque seconde).
local gear = {}
function S.IsGear(id)
  if not id then return false end
  local known = gear[id]
  if known ~= nil then return known end
  local G = _G.C_Item
  local fn = G and G.GetItemInfoInstant or _G.GetItemInfoInstant
  if type(fn) ~= "function" then return false end
  local classID = select(6, ns.Call(fn, id))
  if classID == nil then return false end -- pas encore connu : redemandé la prochaine fois
  gear[id] = classID == 2 or classID == 4
  return gear[id]
end

-- Avant la 1.1.1, un objet désenchanté était rangé dans les malles ouvertes : on le range au bon endroit.
local function fixDisenchants(s)
  s.fixedDE = true
  for name, b in pairs(s.containers) do
    local gear = false
    for id, e in pairs(s.items) do if e.name == name and (e.opened or 0) > 0 and S.IsGear(id) then gear = true end end
    if gear then
      s.containers[name] = nil
      local to = bucket(s.destroyed, name)
      to.n, to.money = to.n + b.n, to.money + b.money
      for id, q in pairs(b.loot) do to.loot[id] = (to.loot[id] or 0) + q end
      local c, d = bucket(s.cats, "container"), bucket(s.cats, "disenchant")
      d.n, c.n = d.n + b.n, math.max(0, c.n - b.n)
      d.money, c.money = d.money + b.money, math.max(0, c.money - b.money)
      for id, q in pairs(b.loot) do
        d.loot[id] = (d.loot[id] or 0) + q
        c.loot[id] = (c.loot[id] or 0) - q
        if c.loot[id] <= 0 then c.loot[id] = nil end
      end
      if c.n == 0 and c.money == 0 and not next(c.loot) then s.cats.container = nil end
    end
  end
end

-- Anciennes sessions sauvegardées : champs ajoutés depuis.
function upgrade(s)
  s.cats = s.cats or {}
  s.containers = s.containers or {}
  s.destroyed = s.destroyed or {}
  s.used = s.used or {}
  if not s.fixedDE then fixDisenchants(s) end
  return s
end

local function mob(name) return bucket(S.Get().mobs, name) end

function S.AddKill(name)
  leaveCraft()
  if not S.Accepting() then return false end
  local s = S.Get()
  s.kills = s.kills + 1
  local m = mob(name)
  m.n = m.n + 1
  countZone(s)
  ns.Fire("GPH_UPDATE")
  return true
end

-- Une action de récolte / fouille (une prise de pêche, un filon, une malle ouverte...).
function S.AddAction(cat, containerName)
  if OUTDOOR[cat] then leaveCraft() end
  if not cat or not S.Accepting() then return false end
  local s = S.Get()
  bucket(s.cats, cat).n = bucket(s.cats, cat).n + 1
  if containerName then local c = bucket(s.containers, containerName); c.n = c.n + 1 end
  -- Ouvrir ses malles en ville ne fait pas de la ville une zone de farm ; les kills comptent déjà.
  if cat ~= "container" and cat ~= "other" and cat ~= "mobs" then countZone(s) end
  ns.Fire("GPH_UPDATE")
  return true
end

-- attr = { mob = nom du monstre, cat = activité, container = nom de la malle } (tout optionnel)
local function attribute(attr, fn)
  if type(attr) == "string" then attr = { mob = attr } end
  if type(attr) ~= "table" then attr = {} end
  local s = S.Get()
  if attr.mob then fn(mob(attr.mob)) end
  fn(bucket(s.cats, attr.cat or "other"))
  if attr.container then fn(bucket(s.containers, attr.container)) end
  if attr.destroyed then fn(bucket(s.destroyed, attr.destroyed)) end
end

function S.AddMoney(copper, attr)
  if not copper or copper <= 0 or not S.Accepting() then return false end
  local s = S.Get()
  s.money = s.money + copper
  if S.Mode() == "dungeon" then s.runMoney = (s.runMoney or 0) + copper end
  attribute(attr, function(b) b.money = b.money + copper end)
  ns.Fire("GPH_LOOT_MONEY", copper)
  ns.Fire("GPH_UPDATE")
  return true
end

function S.AddItem(link, qty, attr)
  local id = ns.ItemIdFromLink(link)
  if not id or not S.Accepting() then return false end
  qty = qty or 1
  local s = S.Get()
  local e = s.items[id]
  if not e then
    e = { id = id, link = link, qty = 0, times = 0 }
    e.name = link:match("%[(.-)%]")
    s.items[id] = e
  end
  e.qty = e.qty + qty
  e.times = e.times + 1
  if S.Mode() == "dungeon" then
    s.runLoot = s.runLoot or {}
    s.runLoot[id] = (s.runLoot[id] or 0) + qty
  end
  ns.Prices.Refresh(e)
  attribute(attr, function(b) b.loot[id] = (b.loot[id] or 0) + qty end)
  ns.Fire("GPH_LOOT_ITEM", e, qty)
  ns.Fire("GPH_UPDATE")
  return true
end

-- Une malle / un coffre ramassé pendant la session vient d'être ouvert : il disparaît des sacs,
-- sa valeur est remplacée par celle de son contenu (pas de double comptage).
function S.ConsumeContainer(itemId)
  local e = itemId and S.Get().items[itemId]
  if not e then return false end
  e.opened = math.min(e.qty, (e.opened or 0) + 1)
  return true
end

-- Objet de la session désenchanté : il ne vaut plus rien, son butin le remplace.
-- Retrouvé par son numéro, sinon par son nom. Renvoie son nom, ou nil s'il ne vient pas de cette session.
function S.ConsumeItem(id, name)
  local items = S.Get().items
  local e = id and items[id]
  if not e and name then
    for _, x in pairs(items) do if x.name == name and S.Kept(x) > 0 then e = x; break end end
  end
  if not e or S.Kept(e) <= 0 then return nil end
  e.opened = (e.opened or 0) + 1
  local label = e.name or name or "?"
  local b = bucket(S.Get().destroyed, label)
  b.n = b.n + 1
  return label
end

-- Objets désenchantés, le plus rentable d'abord.
function S.DestroyedList()
  local list = {}
  for name, b in pairs(S.Get().destroyed) do
    local total, per = S.SourceValue(b)
    list[#list + 1] = { name = name, n = b.n, total = total, per = per }
  end
  table.sort(list, function(a, b) return a.total > b.total end)
  return list
end

--------------------------------------------------------------------------------
-- Statistiques
--------------------------------------------------------------------------------
-- Quantité encore « en valeur » (les malles ouvertes et les objets donnés en échange ne comptent plus).
function S.Kept(e) return math.max(0, e.qty - (e.opened or 0) - (e.given or 0)) end

function S.ItemValue(e)
  local unit, src = ns.Prices.UnitValue(e)
  return unit * S.Kept(e), src, unit
end

-- Valeur unitaire effective (tient compte des malles ouvertes) pour les répartitions par source : ce qui a été
-- ramassé, même donné ensuite à un membre du groupe.
local function effUnit(e)
  if e.qty <= 0 then return 0 end
  return ns.Prices.UnitValue(e) * math.max(0, e.qty - (e.opened or 0)) / e.qty
end

function S.Stats()
  local s = S.Get()
  local st = { elapsed = S.Elapsed(), money = s.money, kills = s.kills, items = 0 }
  -- Deux scénarios de vente : tout à l'HV (ce qui peut y aller) / tout au PNJ.
  st.ahSale, st.ahMissing, st.ahBound, st.vendorSale = 0, 0, 0, 0
  for _, e in pairs(s.items) do
    local kept = S.Kept(e)
    st.items = st.items + (S.ItemValue(e))
    st.vendorSale = st.vendorSale + (e.vendor or 0) * kept
    local unit, why = ns.Prices.AHUnit(e)
    if unit then st.ahSale = st.ahSale + unit * kept
    elseif why == "pas de prix" then st.ahMissing = st.ahMissing + 1
    else st.ahBound = st.ahBound + 1 end
  end
  -- Consommables utilisés : retirés en entier du total, et peu à peu de l'or par heure (rest : pas encore compté).
  local spent
  st.cost, spent = ns.Supplies.Cost()
  st.trade = ns.Trade.Gold(s) -- or reçu moins or donné en échange
  st.gained = st.money + st.items + st.trade
  st.total = st.gained - st.cost
  st.rest = st.cost - spent
  local hours = st.elapsed / 3600
  -- Pas de moyenne horaire avant 30 s : elle serait absurde.
  st.gph = st.elapsed >= 30 and (st.total + st.rest) / hours or nil
  st.rawGph = st.elapsed >= 30 and st.money / hours or nil
  st.vendorGph = st.elapsed >= 30 and (st.money + st.vendorSale + st.trade - spent) / hours or nil
  st.kph = st.elapsed >= 30 and st.kills / hours or nil
  st.perKill = st.kills > 0 and st.total / st.kills or nil
  local goal = (ns.db.goalMinutes or 60) * 60
  st.goal = goal
  st.projection = st.gph and st.gph * goal / 3600 or nil
  -- Objectif d'or : part atteinte, reste, et temps estimé au rythme actuel.
  local target = (ns.db.goldGoal or 0) * 10000
  if target > 0 then
    st.target = target
    st.targetDone = math.max(0, math.min(1, st.total / target))
    st.targetLeft = math.max(0, target - st.total)
    st.targetEta = st.targetLeft > 0 and st.gph and st.gph > 0 and st.targetLeft / st.gph * 3600 or nil
  end
  local wallet = ns.Call("GetMoney")
  if wallet and s.walletStart then st.wallet = wallet - s.walletStart end
  return st
end

-- Valeur d'une source (monstre, activité, malle) : or + objets ; total et par action.
function S.SourceValue(b)
  local s = S.Get()
  local value = b.money
  for id, qty in pairs(b.loot) do
    local e = s.items[id]
    if e then value = value + effUnit(e) * qty end
  end
  return value, b.n > 0 and value / b.n or nil
end
S.MobValue = S.SourceValue

function S.MobList()
  local list = {}
  for name, m in pairs(S.Get().mobs) do
    local total, per = S.SourceValue(m)
    list[#list + 1] = { name = name, n = m.n, total = total, perKill = per }
  end
  table.sort(list, function(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return a.name < b.name
  end)
  return list
end

-- Activités triées par valeur, avec le rythme (par heure) et les objets les plus fréquents.
function S.CatList()
  local s = S.Get()
  local hours = S.Elapsed() / 3600
  local list = {}
  for key, b in pairs(s.cats) do
    local total, per = S.SourceValue(b)
    local n = key == "mobs" and s.kills or b.n
    if n > 0 or total > 0 then
      local items = {}
      for id, qty in pairs(b.loot) do
        local e = s.items[id]
        items[#items + 1] = { entry = e, qty = qty, rate = b.n > 0 and qty / b.n or nil }
      end
      table.sort(items, function(x, y) return x.qty > y.qty end)
      list[#list + 1] = { key = key, def = S.CAT[key] or S.CAT.other, n = n, actions = b.n, total = total,
        per = n > 0 and total / n or per, perHour = hours > 0.008 and n / hours or nil, items = items }
    end
  end
  table.sort(list, function(a, b) return a.total > b.total end)
  return list
end

function S.ContainerList()
  local list = {}
  for name, c in pairs(S.Get().containers) do
    local total, per = S.SourceValue(c)
    list[#list + 1] = { name = name, n = c.n, total = total, per = per }
  end
  table.sort(list, function(a, b) return a.total > b.total end)
  return list
end

function S.ItemList()
  local list = {}
  for _, e in pairs(S.Get().items) do
    local value, src, unit = S.ItemValue(e)
    list[#list + 1] = { entry = e, value = value, src = src, unit = unit }
  end
  table.sort(list, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return (a.entry.name or "") < (b.entry.name or "")
  end)
  return list
end

function S.RefreshPrices()
  for _, e in pairs(S.Get().items) do ns.Prices.Refresh(e) end
  for _, e in pairs(S.Get().used) do ns.Prices.Refresh(e) end
end

--------------------------------------------------------------------------------
-- Historique
--------------------------------------------------------------------------------
S.LOOT_MAX = 60 -- objets gardés par session dans l'historique (les plus précieux)

-- Butin figé pour l'historique : quantités (id -> nombre) avec les prix du moment, le plus précieux en premier.
-- Champs courts : l'historique garde jusqu'à 200 sessions.
function S.LootSnapshot(counts)
  local items, list, value = S.Get().items, {}, 0
  for id, n in pairs(counts) do
    local e = items[id]
    if e and n > 0 then
      local unit, src = ns.Prices.UnitValue(e)
      list[#list + 1] = { id = id, link = e.link, q = e.quality, n = n, ah = ns.Prices.AHUnit(e), v = e.vendor, u = unit,
        s = src == ns.L"HV" and "ah" or src and "vendor" or nil }
      value = value + unit * n
    end
  end
  table.sort(list, function(a, b)
    if a.u * a.n ~= b.u * b.n then return a.u * a.n > b.u * b.n end
    return a.id < b.id
  end)
  for i = #list, S.LOOT_MAX + 1, -1 do list[i] = nil end
  return list, value
end

-- Butin du run de donjon en cours (remis à zéro à la fin du run).
function S.RunLoot()
  local s = S.Get()
  local list, value = S.LootSnapshot(s.runLoot or {})
  return list, value + (s.runMoney or 0), s.runMoney or 0
end

function S.ClearRunLoot()
  local s = S.Get()
  s.runLoot, s.runMoney, s.runUsed = nil, nil, nil
end

function S.Archive()
  local s = S.Get()
  local st = S.Stats()
  if st.elapsed < 60 and st.total <= 0 and st.kills == 0 then return nil end
  local mobs, items, cats = S.MobList(), S.ItemList(), S.CatList()
  local counts = {}
  for _, c in ipairs(cats) do counts[c.key] = c.n end
  local entry = {
    date = s.created, ended = ns.now(), duration = st.elapsed, zone = S.FarmZone(s),
    money = st.money, items = st.items, total = st.total, kills = st.kills,
    gph = st.gph, kph = st.kph,
    topMob = mobs[1] and mobs[1].name, topItem = items[1] and items[1].entry.link,
    activity = cats[1] and cats[1].def.label, counts = counts,
  }
  local kept = {}
  for id, e in pairs(s.items) do kept[id] = S.Kept(e) end
  entry.loot = S.LootSnapshot(kept)
  entry.used, entry.cost = ns.Supplies.Snapshot() -- total et or par heure ci-dessus : coût déjà retiré
  if S.Mode() == "craft" then ns.Craft.Archive(entry) else entry.trades, entry.share = ns.Trade.Snapshot() end
  entry.rest = st.rest > 0 and st.rest or nil -- effets pas finis : pas comptés dans l'or par heure
  if S.Mode() == "dungeon" then
    local D = ns.Dungeon
    local runs = s.runs or {}
    local last = D.CurrentRun() -- pas encore réinitialisé : il compte aussi
    if last then runs[#runs + 1] = last end
    entry.dungeon, entry.zone = true, D.Name() or entry.zone
    if #runs > 0 then
      entry.runs, entry.bosses, entry.zone = runs, 0, runs[1].zone
      for _, r in ipairs(runs) do
        entry.bosses = entry.bosses + r.bosses
        if r.zone ~= entry.zone then entry.zone = "Plusieurs donjons" end
        if r.clear and (not entry.clear or r.clear < entry.clear) then entry.clear = r.clear end
      end
      entry.mainBosses, entry.bossTotal = runs[#runs].main, runs[#runs].total
    end
  end
  local h = ns.char.history
  table.insert(h, 1, entry)
  while #h > (ns.db.historyMax or 50) do table.remove(h) end
  return entry
end

function S.Reset()
  local archived = S.Archive()
  S.Set(S.New())
  if S.Mode() == "dungeon" then ns.Dungeon.Revive() end
  ns.Fire("GPH_UPDATE")
  return archived
end

-- Annuler : tout à zéro, rien dans l'historique. Les kills ne relancent plus le chrono
-- (quêtes, monstres au passage) jusqu'au prochain « Démarrer ».
function S.Cancel()
  S.Set(S.New())
  S.Get().hold = true
  if S.Mode() == "dungeon" then ns.Dungeon.Revive() end
  ns.Fire("GPH_UPDATE")
end

-- Nombre de runs d'une session de donjon et leur durée totale (sans les trajets). Ancienne session : un seul run.
function S.Runs(h)
  if not h.runs then return 1, h.duration or 0 end
  local time = 0
  for _, r in ipairs(h.runs) do time = time + r.time end
  return #h.runs, time
end

S.RELIABLE = 600 -- secondes : en dessous, l'or par heure ne veut rien dire

function S.Best(list)
  local best
  for _, h in ipairs(list or ns.char.history or {}) do
    if h.gph and h.duration >= S.RELIABLE and (not best or h.gph > best.gph) then best = h end
  end
  return best
end

-- Historique regroupé par zone, la plus rentable en premier. Or / heure = or total / temps total (sans les effets pas finis).
-- Les zones avec moins de 10 minutes en tout passent à la fin.
function S.ZoneList()
  local byName, list, mode = {}, {}, S.Mode()
  for _, h in ipairs(ns.char.history or {}) do if (h.dungeon and "dungeon" or h.craft and "craft" or "farm") == mode then
    local name = (h.zone and h.zone ~= "" and h.zone ~= "?") and h.zone or "Zone inconnue"
    local z = byName[name]
    if not z then
      z = { name = name, sessions = {}, total = 0, rest = 0, duration = 0 }
      byName[name] = z
      list[#list + 1] = z
    end
    z.sessions[#z.sessions + 1] = h
    z.total = z.total + (h.total or 0)
    z.rest = z.rest + (h.rest or 0)
    z.duration = z.duration + (h.duration or 0)
    if h.clear and (not z.clear or h.clear < z.clear) then z.clear = h.clear end
  end end
  for _, z in ipairs(list) do
    z.gph = z.duration >= 30 and (z.total + z.rest) * 3600 / z.duration or nil
    z.reliable = z.duration >= S.RELIABLE
    z.best = S.Best(z.sessions)
  end
  table.sort(list, function(a, b)
    if a.reliable ~= b.reliable then return a.reliable end
    if (a.gph or 0) ~= (b.gph or 0) then return (a.gph or 0) > (b.gph or 0) end
    return a.name < b.name
  end)
  return list
end

-- Supprime ces sessions de l'historique (définitif).
function S.DeleteHistory(sessions)
  local drop, h = {}, ns.char.history or {}
  for _, e in ipairs(sessions) do drop[e] = true end
  for i = #h, 1, -1 do if drop[h[i]] then table.remove(h, i) end end
end

--------------------------------------------------------------------------------
-- Déconnexion / reload : on fige le chrono pour ne pas compter le temps hors ligne.
--------------------------------------------------------------------------------
function S.OnLogout()
  for _, mode in ipairs(S.MODES) do
    S.In(mode, function()
      local s = S.Get()
      if s.running then
        S.Pause()
        s.resumeOnLogin = true
      end
    end)
  end
end

function S.OnLogin()
  for _, mode in ipairs(S.MODES) do
    S.In(mode, function()
      local s = S.Get()
      if s.resumeOnLogin then
        s.resumeOnLogin = nil
        S.Start()
      end
    end)
  end
end

function S.Init()
  S.Get()
  S.OnLogin()
  ns.On("PLAYER_LOGOUT", function() S.OnLogout() end)
  -- L'or du personnage n'est pas toujours connu au chargement de l'addon.
  ns.On("PLAYER_ENTERING_WORLD", function()
    local s = S.Get()
    if S.State() == "stopped" or not s.walletStart or s.walletStart == 0 then s.walletStart = ns.Call("GetMoney") end
  end)
end
