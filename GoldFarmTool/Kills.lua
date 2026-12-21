-- Kills.lua : détection des monstres tués, SANS dépendre du journal de combat
-- (bloqué pour les addons sur Forever, comme sur Midnight). Sources, de la plus fiable à la moins :
--   1. surveillance des unités (cible, survol, barres de vie) : un monstre engagé passe à « mort »
--   2. message d'expérience « X meurt, vous gagnez N points d'expérience »
--   3. fenêtre de butin : chaque cadavre fouillé (GUID) compte une fois
--   4. (optionnel) journal de combat PARTY_KILL / UNIT_DIED si le client l'autorise
-- Chaque monstre (GUID) n'est compté qu'une fois ; un message d'XP et une mort vue par une autre
-- source pour le même nom à quelques secondes d'écart ne font qu'un kill.
local _, ns = ...
local K = ns.Module("Kills")

K.counted = {}   -- [guid] = horodatage du kill
K.names = {}     -- [guid] = nom (cache)
K.engaged = {}   -- [guid] = horodatage : monstre en combat avec nous
K.seenAlive = {} -- [guid] = horodatage : vu vivant
K.recent = {}    -- kills récents { name, t, guid, xp, claimed } pour fusionner XP + autre source
K.lastCombat = nil
K.sources = { unit = 0, xp = 0, loot = 0, cleu = 0 }

local XP_WINDOW = 4        -- secondes : XP et mort vue en même temps
local LOOT_WINDOW = 180    -- secondes : on peut fouiller un cadavre bien après sa mort

function K.IsCreature(guid)
  return type(guid) == "string" and (guid:match("^Creature%-") or guid:match("^Vehicle%-")) and true or false
end

local function prune(now)
  for i = #K.recent, 1, -1 do
    if now - K.recent[i].t > LOOT_WINDOW then table.remove(K.recent, i) end
  end
end

local function pruneTables(now)
  for _, t in ipairs({ K.counted, K.engaged, K.seenAlive }) do
    for guid, at in pairs(t) do if now - at > 3600 then t[guid] = nil end end
  end
end

-- En donjon le jeu cache les monstres, mais PARTY_KILL annonce chaque mort du groupe : dès qu'il a parlé,
-- c'est la seule source, sinon un cadavre fouillé compterait deux fois.
K.partySpoke = false
function K.OnPartyKill()
  if not ns.char.inDungeon then return end
  K.partySpoke = true
  ns.Session.AddKill("Inconnu")
end

local registered = 0
-- Enregistre un kill. Renvoie true si c'est un nouveau kill.
function K.Register(guid, name, source)
  local now = ns.now()
  if guid then
    if K.counted[guid] then return false end
    K.counted[guid] = now
    name = name or K.names[guid]
  end
  if ns.char.inDungeon and K.partySpoke then return false end
  prune(now)
  local window = source == "loot" and LOOT_WINDOW or XP_WINDOW
  -- Fusion avec un kill déjà vu par une autre source.
  for _, r in ipairs(K.recent) do
    if not r.claimed and now - r.t <= window then
      if source == "xp" and not r.xp and r.name == name then
        r.claimed = true; return false
      elseif source ~= "xp" and r.xp and (r.name == name or (source == "loot" and not name)) then
        r.claimed = true; r.guid = guid
        if guid and not K.names[guid] then K.names[guid] = r.name end
        return false
      end
    end
  end
  name = name or "Inconnu"
  table.insert(K.recent, { name = name, t = now, guid = guid, xp = source == "xp", claimed = false })
  K.sources[source] = (K.sources[source] or 0) + 1
  registered = registered + 1
  if registered % 200 == 0 then pruneTables(now) end
  return ns.Session.AddKill(name)
end

--------------------------------------------------------------------------------
-- 1. Surveillance des unités
--------------------------------------------------------------------------------
local function inCombatRecently(now)
  if ns.Call("UnitAffectingCombat", "player") then K.lastCombat = now; return true end
  return K.lastCombat ~= nil and now - K.lastCombat <= 10
end

local function targetsUs(unit)
  local t = unit .. "target"
  return ns.Call("UnitIsUnit", t, "player") or ns.Call("UnitIsUnit", t, "pet")
end

function K.ScanUnit(unit)
  local guid = ns.Call("UnitGUID", unit)
  if not K.IsCreature(guid) then return end
  local now = ns.now()
  local name = ns.Call("UnitName", unit)
  if name then K.names[guid] = name end
  if K.counted[guid] then return end
  local dead = ns.Call("UnitIsDead", unit)
  if not dead then
    K.seenAlive[guid] = now
    if K.engaged[guid] then K.engaged[guid] = now; return end -- déjà engagé : la menace ne change plus rien
    local threat = ns.Call("UnitThreatSituation", "player", unit)
    if threat == nil then threat = ns.Call("UnitThreatSituation", "pet", unit) end
    if threat ~= nil or (ns.Call("UnitAffectingCombat", unit) and targetsUs(unit)) then
      K.engaged[guid] = now
    end
    return
  end
  -- Mort : à nous (ou au groupe) si personne d'autre ne l'a « tapé ».
  if ns.Call("UnitIsTapDenied", unit) then return end
  local ours = K.engaged[guid]
  if not ours and unit == "target" and K.seenAlive[guid] and inCombatRecently(now) then ours = true end
  if ours then K.Register(guid, name, "unit") end
end

-- Noms d'unités préparés une fois : ScanAll tourne deux fois par seconde en combat.
local MAIN_UNITS = { "target", "focus", "mouseover", "pettarget", "targettarget", "party1target", "party2target", "party3target", "party4target" }
local PLATES = {}
for i = 1, 40 do PLATES[i] = "nameplate" .. i end

function K.ScanAll()
  local now = ns.now()
  if not inCombatRecently(now) then
    K.ScanUnit("target") -- hors combat : seulement la cible (cadavre encore ciblé)
    return
  end
  for i = 1, 5 do K.ScanUnit(MAIN_UNITS[i]) end
  for _, u in ipairs(PLATES) do
    if ns.Call("UnitExists", u) then K.ScanUnit(u) end
  end
  for i = 6, 9 do K.ScanUnit(MAIN_UNITS[i]) end
end

--------------------------------------------------------------------------------
-- 2. Message d'expérience
--------------------------------------------------------------------------------
function K.OnXPMessage(msg)
  local name = ns.Parse.ParseXPKill(msg)
  if name then ns.Bosses.OnDeadName(name); return K.Register(nil, name, "xp") end
  return false
end

--------------------------------------------------------------------------------
-- 3. Cadavres fouillés (appelé par Loot.lua)
--------------------------------------------------------------------------------
function K.OnLootSource(guid)
  if not K.IsCreature(guid) or K.counted[guid] then return false end
  local name = K.names[guid]
  if not name then
    for _, u in ipairs({ "mouseover", "target" }) do
      if ns.Call("UnitGUID", u) == guid then name = ns.Call("UnitName", u) end
    end
    if name then K.names[guid] = name end
  end
  return K.Register(guid, name, "loot")
end

--------------------------------------------------------------------------------
-- 4. Journal de combat (si autorisé)
--------------------------------------------------------------------------------
function K.IsForever()
  return _G.WOW_PROJECT_ID ~= nil and _G.WOW_PROJECT_CAMELOT ~= nil and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_CAMELOT
end

function K.CombatLogWanted()
  local mode = ns.db.combatLog or "auto"
  if mode == "off" then return false end
  if mode == "auto" and K.IsForever() then return false end
  local EU = _G.C_EventUtils
  if EU and type(EU.IsEventValid) == "function" and not ns.Call(EU.IsEventValid, "COMBAT_LOG_EVENT_UNFILTERED") then
    return false
  end
  return type(_G.CombatLogGetCurrentEventInfo) == "function"
end

-- Drapeaux d'affiliation : 1 = moi, 2 = groupe, 4 = raid (3 bits de poids faible).
local function ours(flags) return type(flags) == "number" and flags % 8 ~= 0 end

local DAMAGE = { SWING_DAMAGE = true, RANGE_DAMAGE = true, SPELL_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true }

function K.OnCombatLog(_, sub, _, srcGUID, _, srcFlags, _, destGUID, destName)
  if not K.IsCreature(destGUID) then return end
  if destName then K.names[destGUID] = destName end
  if DAMAGE[sub] and ours(srcFlags) then
    K.engaged[destGUID] = ns.now()
  elseif sub == "PARTY_KILL" and ours(srcFlags) then
    K.Register(destGUID, destName, "cleu")
  elseif sub == "UNIT_DIED" and K.engaged[destGUID] then
    K.Register(destGUID, destName, "cleu")
  end
end

K.combatLogActive = false
function K.EnableCombatLog()
  if K.combatLogActive or not K.CombatLogWanted() then return false end
  K.combatLogActive = ns.On("COMBAT_LOG_EVENT_UNFILTERED", function()
    -- ns.Call : jamais d'erreur, valeurs secrètes remplacées par nil
    K.OnCombatLog(ns.Call(_G.CombatLogGetCurrentEventInfo))
  end)
  return K.combatLogActive
end

function K.Init()
  ns.On("CHAT_MSG_COMBAT_XP_GAIN", function(_, msg) K.OnXPMessage(msg) end)
  ns.On("PARTY_KILL", function() K.OnPartyKill() end)
  ns.On("PLAYER_TARGET_CHANGED", function() K.ScanUnit("target") end)
  ns.On("UPDATE_MOUSEOVER_UNIT", function() K.ScanUnit("mouseover") end)
  ns.On("PLAYER_REGEN_DISABLED", function() K.lastCombat = ns.now() end)
  ns.On("PLAYER_REGEN_ENABLED", function() K.lastCombat = ns.now(); K.ScanAll() end)
  local function unitEvent(_, unit) if type(unit) == "string" then K.ScanUnit(unit) end end
  for _, e in ipairs({ "UNIT_HEALTH", "UNIT_FLAGS", "UNIT_THREAT_LIST_UPDATE", "UNIT_TARGET",
                       "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
    ns.On(e, unitEvent)
  end
  if _G.C_Timer and type(_G.C_Timer.NewTicker) == "function" then
    K.ticker = _G.C_Timer.NewTicker(0.5, function() K.ScanAll() end)
  end
  K.EnableCombatLog()
end
