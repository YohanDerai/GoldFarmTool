-- Loot.lua : objets et argent ramassés (messages de chat), classés par activité :
-- monstres, pêche, herboristerie, minage, dépeçage, malles/coffres ouverts, coffres au sol.
local _, ns = ...
local L = ns.Module("Loot")

L.itemSource = {}    -- [itemId] = nom du monstre, pour la fenêtre de butin en cours
L.moneySource = nil
L.cat = nil          -- activité de la fenêtre de butin en cours
L.fishObject = nil   -- objet pêché (remous ou flotteur), si le jeu le donne
L.container = nil    -- nom de la malle / du coffre ouvert depuis les sacs
L.open = false
L.openedAt = nil
L.closedAt = nil
L.moneySnap = nil
L.lastSpell = nil    -- { cat, t } : dernier sort de récolte lancé
L.lastUse = nil      -- { id, link, name, t } : dernier objet utilisé dans les sacs

local KEEP_AFTER_CLOSE = 3 -- secondes : les messages de chat arrivent parfois après la fermeture
local SPELL_WINDOW = 5     -- secondes entre le sort de récolte et l'ouverture du butin
local USE_WINDOW = 5       -- secondes entre « utiliser une malle » et l'ouverture du butin

-- Sorts de récolte (tous rangs / extensions). Les noms localisés sont aussi reconnus.
L.SPELLS = {
  herb = { 2366, 2368, 3570, 11993, 28695, 50300, 74519, 110413, 158745, 195114, 265819, 366252 },
  mining = { 2575, 2576, 3564, 10248, 29354, 50310, 74517, 102161, 158754, 195122, 265837, 366260 },
  skinning = { 8613, 8617, 8618, 10768, 32678, 50305, 74522, 102216, 158756, 194174, 265855, 366263 },
  fishing = { 7620, 7731, 7732, 18248, 33095, 51294, 88868, 110410, 131474, 158743 },
  chest = { 3365, 6247, 6477, 6478, 21651, 21288, 22810 }, -- « Ouverture »
}
L.spellById, L.spellByName = {}, {}

-- Sorts qui détruisent un objet des sacs et donnent un butin à sa place.
L.DESTROY = { disenchant = { 13262 } }
L.destroyById, L.destroyByName = {}, {}
L.pending = nil   -- { name, use, t } : objet visé par le sort en cours
L.destroy = nil   -- { name, id, t } : objet détruit, en attente de son butin
L.destroyed = nil -- nom de l'objet désenchanté de la fenêtre de butin en cours (nil : pas compté)

local function spellName(id)
  local CS = _G.C_Spell
  if CS and type(CS.GetSpellName) == "function" then
    local n = ns.Call(CS.GetSpellName, id)
    if n then return n end
  end
  return (ns.Call("GetSpellInfo", id))
end

function L.BuildSpells()
  for cat, ids in pairs(L.SPELLS) do
    for _, id in ipairs(ids) do
      L.spellById[id] = cat
      local n = spellName(id)
      if type(n) == "string" and n ~= "" then L.spellByName[n] = cat end
    end
  end
  for cat, ids in pairs(L.DESTROY) do
    for _, id in ipairs(ids) do
      L.destroyById[id] = cat
      local n = spellName(id)
      if type(n) == "string" and n ~= "" then L.destroyByName[n] = cat end
    end
  end
end

local function destroySpell(spellId)
  if not spellId or ns.IsSecret(spellId) then return nil end
  return L.destroyById[spellId] or L.destroyByName[spellName(spellId) or ""]
end

-- Début du sort : le jeu donne le nom de l'objet visé.
function L.OnSpellSent(unit, target, _, spellId)
  if unit ~= "player" or not destroySpell(spellId) then return end
  local name = type(target) == "string" and not ns.IsSecret(target) and target ~= "" and target or nil
  local use = L.lastUse and ns.now() - L.lastUse.t <= USE_WINDOW and L.lastUse or nil
  L.pending = { name = name, use = use, t = ns.now() }
end

function L.OnSpellCast(unit, _, spellId)
  if unit ~= "player" or not spellId then return end
  if destroySpell(spellId) then
    local p = L.pending
    if p and ns.now() - p.t > 15 then p = nil end
    local use = p and p.use or (L.lastUse and ns.now() - L.lastUse.t <= USE_WINDOW and L.lastUse) or nil
    if use and p and p.name and use.name and use.name ~= p.name then use = nil end -- clic sur un autre objet
    L.destroy = { name = p and p.name or use and use.name, id = use and use.id, t = ns.now() }
    L.pending, L.lastUse = nil, nil -- ce n'est pas une malle ouverte
    return
  end
  local cat = L.spellById[spellId]
  if not cat then cat = L.spellByName[spellName(spellId) or ""] end
  if cat then L.lastSpell = { cat = cat, t = ns.now() } end
end

-- Clic droit sur un objet des sacs (malle, coffre, palourde...) : on retient lequel.
function L.OnUseContainerItem(bag, slot)
  if ns.Junk and ns.Junk.merchant then return end -- chez un marchand, « utiliser » un objet le vend
  local C = _G.C_Container
  local link, id
  if C and type(C.GetContainerItemInfo) == "function" then
    local info = ns.Call(C.GetContainerItemInfo, bag, slot)
    if type(info) == "table" then link, id = info.hyperlink, info.itemID end
  end
  link = link or ns.Call((C and C.GetContainerItemLink) or _G.GetContainerItemLink, bag, slot)
  id = id or ns.ItemIdFromLink(link)
  if not id then return end
  local name = type(link) == "string" and link:match("%[(.-)%]")
  if not name then name = ns.Prices.ItemInfo(id) end
  L.lastUse = { id = id, link = link, name = name, t = ns.now() }
end

local function moneyType()
  local E = _G.Enum
  return (E and E.LootSlotType and E.LootSlotType.Money) or 2
end

local function guidKind(guid)
  if type(guid) ~= "string" then return nil end
  if ns.Kills.IsCreature(guid) then return "creature" end
  if guid:match("^GameObject%-") then return "object" end
  if guid:match("^Item%-") then return "item" end
  return "other"
end

-- Activité d'une fenêtre de butin, d'après ses sources et le dernier sort lancé.
function L.Classify(kinds)
  local now = ns.now()
  if L.destroy and now - L.destroy.t <= SPELL_WINDOW then return "disenchant" end
  if ns.Call("IsFishingLoot") then return "fishing" end
  local spell = L.lastSpell and now - L.lastSpell.t <= SPELL_WINDOW and L.lastSpell.cat or nil
  local used = L.lastUse and now - L.lastUse.t <= USE_WINDOW
  if kinds.item or (used and not kinds.creature and not kinds.object) then return "container" end
  if kinds.creature then
    if spell == "skinning" or spell == "herb" or spell == "mining" then return spell end
    return "mobs"
  end
  if kinds.object then
    if spell and spell ~= "skinning" then return spell end
    return "chest"
  end
  if spell then return spell end
  return "other"
end

-- Butin d'un objet désenchanté : l'objet sort de la session, son butin y entre à sa place.
-- Session arrêtée ou en pause, ou objet pas ramassé pendant la session : rien n'est compté (ni démarrage auto).
local function beginDestroy()
  local d = L.destroy
  L.destroy = nil
  L.cat, L.container, L.itemSource, L.moneySource = "disenchant", nil, {}, nil
  L.destroyed = ns.Session.Get().running and ns.Session.ConsumeItem(d.id, d.name) or nil
  if L.destroyed then ns.Session.AddAction("disenchant") end
end

-- Lecture de la fenêtre de butin : activité, kills, attribution des objets.
function L.OnLootOpened(event)
  local now = ns.now()
  -- LOOT_READY puis LOOT_OPENED pour la même fenêtre : une seule lecture, celle de LOOT_READY.
  -- Avec un addon de butin rapide, la fenêtre est souvent déjà vidée et fermée quand LOOT_OPENED arrive.
  if event == "LOOT_OPENED" and L.readyAt and now - L.readyAt <= 2 then return end
  if L.open and L.openedAt and now - L.openedAt <= 2 then return end
  L.readyAt = event == "LOOT_READY" and now or nil
  L.open, L.openedAt, L.closedAt = true, now, nil
  L.itemSource, L.moneySource, L.container = {}, nil, nil
  L.moneySnap = ns.Call("GetMoney")
  local n = ns.Call("GetNumLootItems") or 0
  local slots, kinds, guids = {}, {}, {}
  for slot = 1, n do
    -- GetLootSourceInfo : guid1, qté1, guid2, qté2... (butin de zone = plusieurs cadavres)
    local sources = { ns.Call("GetLootSourceInfo", slot) }
    local first
    for i = 1, #sources, 2 do
      local guid = sources[i]
      local kind = guidKind(guid)
      if kind then
        kinds[kind] = true
        if not guids[guid] then guids[guid] = kind; guids[#guids + 1] = guid end
        first = first or guid
      end
    end
    slots[slot] = first
  end
  local cat = L.Classify(kinds)
  if cat == "disenchant" then
    beginDestroy()
    L.lastInfo = { cat = cat, slots = n, kinds = "désenchantement", spell = L.destroyed or "objet hors session" }
    return
  end
  L.cat = cat
  -- Pour /gft debug : comment cette fenêtre a été classée.
  local k = {}
  for kind in pairs(kinds) do k[#k + 1] = kind end
  table.sort(k)
  L.lastInfo = { cat = cat, fishing = ns.Call("IsFishingLoot") and true or false, slots = n,
    kinds = #k > 0 and table.concat(k, ",") or "aucune",
    spell = L.lastSpell and L.lastSpell.cat or "aucun" }
  L.fishObject = nil
  if cat == "fishing" then
    local ids = {}
    for _, guid in ipairs(guids) do
      if guids[guid] == "object" then L.fishObject = L.fishObject or tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)")) end
    end
    for slot = 1, n do ids[#ids + 1] = ns.ItemIdFromLink(ns.Call("GetLootSlotLink", slot)) end
    L.lastInfo.object = L.fishObject
    L.lastInfo.pool = ns.Pools.OnFishing(L.fishObject, ids)
  end
  for _, guid in ipairs(guids) do
    if guids[guid] == "creature" then ns.Dungeon.OnLootSource(guid) end
  end
  if cat == "mobs" then
    for _, guid in ipairs(guids) do
      if guids[guid] == "creature" then ns.Kills.OnLootSource(guid) end
    end
    for slot = 1, n do
      local guid = slots[slot]
      if guid and guids[guid] == "creature" then
        local name = ns.Kills.names[guid] or "Inconnu"
        if ns.Call("GetLootSlotType", slot) == moneyType() then
          L.moneySource = name
        else
          local id = ns.ItemIdFromLink(ns.Call("GetLootSlotLink", slot))
          if id then L.itemSource[id] = name end
        end
      end
    end
  elseif cat == "container" then
    local use = L.lastUse
    local id = use and use.id
    for _, guid in ipairs(guids) do
      if guids[guid] == "item" then
        local G = _G.C_Item
        local gid = G and ns.Call(G.GetItemIDByGUID, guid)
        if gid then id = gid end
      end
    end
    local name = (use and use.id == id and use.name) or (id and ns.Prices.ItemInfo(id)) or "Conteneur"
    if ns.Session.IsGear(id) then -- arme ou armure : désenchantée, pas ouverte
      L.destroy, L.lastUse = { id = id, name = name, t = now }, nil
      beginDestroy()
      return
    end
    L.container = name
    L.lastUse = nil
    ns.Session.ConsumeContainer(id)
  end
  if cat == "skinning" or cat == "herb" or cat == "mining" or cat == "chest" then L.lastSpell = nil end
  ns.Session.AddAction(cat, L.container)
end

function L.OnLootClosed()
  L.open = false
  L.closedAt = ns.now()
end

local function attributionActive()
  return L.open or (L.closedAt and ns.now() - L.closedAt <= KEEP_AFTER_CLOSE)
end

local function attr(id, isMoney)
  if not attributionActive() then return { cat = "other" } end
  if L.cat == "disenchant" then return L.destroyed and { cat = "disenchant", destroyed = L.destroyed } or nil end
  local mob
  if L.cat == "mobs" then mob = isMoney and L.moneySource or (id and L.itemSource[id]) end
  return { cat = L.cat or "other", mob = mob, container = L.container }
end

function L.OnChatLoot(msg)
  local link, qty = ns.Parse.ParseLoot(msg)
  if not link then return false end
  local id = ns.ItemIdFromLink(link)
  -- Désenchantement sans fenêtre de butin lue.
  if not attributionActive() and L.destroy and ns.now() - L.destroy.t <= SPELL_WINDOW then
    beginDestroy(); L.closedAt = ns.now()
  end
  -- Au cas où la fenêtre de butin n'aurait pas pu être lue.
  if L.cat == "fishing" and attributionActive() then ns.Pools.OnFishing(L.fishObject, { id }) end
  local a = attr(id, false)
  if not a then return false end -- butin d'un objet qui n'était pas compté
  return ns.Session.AddItem(link, qty, a)
end

function L.OnChatMoney(msg)
  local copper = ns.Parse.ParseMoney(msg)
  if copper <= 0 and L.moneySnap then
    -- Message illisible : on se rabat sur la variation de l'or du personnage.
    local now = ns.Call("GetMoney")
    if now and now > L.moneySnap then copper = now - L.moneySnap end
  end
  local current = ns.Call("GetMoney")
  if current then L.moneySnap = current end
  if copper <= 0 then return false end
  local a = attr(nil, true)
  if not a then return false end
  return ns.Session.AddMoney(copper, a)
end

function L.Init()
  L.BuildSpells()
  ns.On("LOOT_READY", function() L.OnLootOpened("LOOT_READY") end)
  ns.On("LOOT_OPENED", function() L.OnLootOpened("LOOT_OPENED") end)
  ns.On("LOOT_CLOSED", function() L.OnLootClosed() end)
  ns.On("CHAT_MSG_LOOT", function(_, msg) L.OnChatLoot(msg) end)
  ns.On("CHAT_MSG_MONEY", function(_, msg) L.OnChatMoney(msg) end)
  ns.On("UNIT_SPELLCAST_SENT", function(_, unit, target, castGUID, spellId) L.OnSpellSent(unit, target, castGUID, spellId) end)
  ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, castGUID, spellId) L.OnSpellCast(unit, castGUID, spellId) end)
  local hook = _G.hooksecurefunc
  if type(hook) == "function" then
    local C = _G.C_Container
    if C and type(C.UseContainerItem) == "function" then
      pcall(hook, C, "UseContainerItem", function(bag, slot) L.OnUseContainerItem(bag, slot) end)
    elseif type(_G.UseContainerItem) == "function" then
      pcall(hook, "UseContainerItem", function(bag, slot) L.OnUseContainerItem(bag, slot) end)
    end
  end
end
