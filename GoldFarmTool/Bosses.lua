-- Bosses.lua : lit Data.lua (donjons, boss, loots), reconnaît les ailes, les rares, et apprend les noms traduits.
local _, ns = ...
local B = ns.Module("Bosses")

B.byKey, B.byMap, B.encounters = {}, {}, {} -- encounters[numéro] = { key = donjon, boss... }

local function lower(s)
  if type(s) ~= "string" or ns.IsSecret(s) then return nil end
  return (s:lower():gsub("\226\128\153", "'"))
end
B.Lower = lower

for _, d in ipairs(ns.DUNGEONS) do
  B.byKey[d.key] = d
  B.byMap[d.map] = B.byMap[d.map] or {}
  table.insert(B.byMap[d.map], d)
  local rooms = {}
  for _, r in ipairs(d.rooms or {}) do rooms[lower(r)] = true end
  d.rooms = d.rooms and rooms or nil
  for _, b in ipairs(d.bosses) do
    b.npcs = type(b.npc) == "table" and b.npc or { b.npc }
    for _, id in ipairs(b.e or {}) do
      B.encounters[id] = B.encounters[id] or { key = d.key }
      table.insert(B.encounters[id], b)
    end
  end
end

-- Donjon de cette instance. Plusieurs ailes : celle de la salle où l'on est, nil tant qu'on ne sait pas.
function B.Find(map)
  local list = B.byMap[map]
  if not list then return nil end
  if #list == 1 then return list[1].key end
  for _, fn in ipairs({ "GetMinimapZoneText", "GetSubZoneText" }) do
    local room = lower(ns.Call(fn))
    for _, d in ipairs(list) do if room and d.rooms and d.rooms[room] then return d.key end end
  end
end

--------------------------------------------------------------------------------
-- Noms des boss. Français : fournis par Data.lua. Autres langues (et les rares noms manquants) : demandés au jeu
-- une seule fois, puis gardés.
--------------------------------------------------------------------------------
local function locale() return ns.Call("GetLocale") or "enUS" end

local function learned()
  local loc = locale()
  ns.db.names = ns.db.names or {}
  ns.db.names[loc] = ns.db.names[loc] or {}
  return ns.db.names[loc], loc
end

-- Nom tel que le jeu l'écrit : il faut l'exact pour cibler.
function B.Name(b)
  local names, loc = learned()
  return loc == "frFR" and b.fr or names[b.npcs[1] or b[1]] or b[1]
end

-- Nom affiché, dans la langue de l'addon (le ciblage garde B.Name, le nom exact du jeu).
function B.Label(b)
  if ns.Lang() == "fr" then return b.fr or B.Name(b) end
  return b[1]
end

local function ask(npc)
  local info = _G.C_TooltipInfo
  local data = ns.Call(info and info.GetHyperlink, ("unit:Creature-0-0-0-0-%d-0000000000"):format(npc))
  local line = type(data) == "table" and type(data.lines) == "table" and data.lines[1]
  local name = type(line) == "table" and line.leftText
  if type(name) ~= "string" or ns.IsSecret(name) or name == "" or name == _G.UNKNOWNOBJECT or name == _G.UNKNOWN
    or name == _G.RETRIEVING_DATA then return nil end
  return name
end

-- Appelé chaque seconde : 10 noms à la fois, 4 essais (le jeu répond souvent après coup).
function B.LearnStep()
  if B.learnDone or ns.char.inDungeon then return end
  local names, loc = learned()
  if not B.queue then
    B.queue, B.pass = {}, (B.pass or 0) + 1
    if B.pass > 4 or loc == "enUS" or loc == "enGB" then B.learnDone = true; return end
    for _, d in ipairs(ns.DUNGEONS) do
      for _, b in ipairs(d.bosses) do
        local npc = b.npcs[1]
        if npc and not names[npc] and not (loc == "frFR" and b.fr) then table.insert(B.queue, npc) end
      end
    end
    if #B.queue == 0 then B.learnDone = true; return end
  end
  for _ = 1, 10 do
    local npc = table.remove(B.queue)
    if not npc then B.queue = nil; return end
    names[npc] = ask(npc)
  end
end

--------------------------------------------------------------------------------
-- Rares : le jeu cache leur nom en donjon, mais pas leur portrait argenté, leur niveau ni leur type d'énergie.
--------------------------------------------------------------------------------
-- Rares qui se partagent la même place : jamais deux à la fois. Les autres rares ont chacun la leur.
local mates = {} -- [nom] = { nom du partenaire, ... }
for _, group in ipairs({
  { "Spirestone Battle Lord", "Spirestone Lord Magus" },        -- à côté d'Omokk
  { "Azshir the Sleepless", "Fallen Champion", "Ironspine" },   -- cour du Cimetière
}) do
  for _, a in ipairs(group) do
    mates[a] = {}
    for _, b in ipairs(group) do if a ~= b then table.insert(mates[a], b) end end
  end
end

function B.Mates(e) return mates[e.boss[1]] or {} end

-- Le niveau visible d'un rare peut-il être celui d'un autre ?
local function sameLevel(a, b)
  if not a.lv or not b.lv then return true end
  return a.lv <= (b.lv2 or b.lv) and b.lv <= (a.lv2 or a.lv)
end

-- On sait quel rare c'était : les autres candidats ne sont plus signalés. Un autre rare bien là le sera de nouveau.
function B.Settle(e)
  local D = ns.Dungeon
  for _, o in ipairs(D.List().rares) do
    if o ~= e and sameLevel(o.boss, e.boss) then D.spotted[o.id] = nil end
    for _, name in ipairs(B.Mates(e)) do if o.boss[1] == name then D.spotted[o.id], D.found[o.id] = nil, nil end end
  end
end

local function mateFound(e)
  for _, o in ipairs(ns.Dungeon.List().rares) do
    for _, name in ipairs(B.Mates(e)) do if o.boss[1] == name and ns.Dungeon.found[o.id] then return true end end
  end
end

-- À qui ressemble ce portrait argenté ? Niveau d'abord, puis énergie (rage ou mana), les deux seules choses lisibles en donjon.
-- Renvoie les candidats, et vrai si le niveau est sûr.
local function candidates(unit, list)
  local level, all, same, exact = ns.Call("UnitLevel", unit), {}, {}, false
  for _, group in ipairs({ list.rares, list.bosses }) do
    for _, e in ipairs(group) do
      local b = e.boss
      if (e.rare and not b.plain) or b.silver then
        all[#all + 1] = e
        local hit = b.lv and level and level >= b.lv and level <= (b.lv2 or b.lv)
        if hit then exact = true end
        if hit or not b.lv then same[#same + 1] = e end
      end
    end
  end
  local found, power, fits = exact and same or all, B.powerOK and ns.Call("UnitPowerType", unit), {}
  for _, e in ipairs(found) do if not power or not e.boss.pw or e.boss.pw == power then fits[#fits + 1] = e end end
  return #fits > 0 and fits or found, exact
end

-- Boss du combat en cours (ENCOUNTER_START).
local function fighting(e)
  for _, b in ipairs(B.fight or {}) do if b == e.boss then return true end end
end

-- Corps d'un rare. died : on l'avait en cible vivant, il vient de mourir.
local function onCorpse(found, died)
  local D, left = ns.Dungeon, {}
  if #found == 1 then D.MarkKilled(found[1].kill); return end
  for _, e in ipairs(found) do
    if D.Killed(e.kill) then
      if not died then return end -- sans doute son corps
      if e.boss.e and ns.now() - (B.fightEnd or 0) < 5 then return end -- il vient de mourir, le jeu l'a dit
    elseif fighting(e) then return -- le jeu dira s'il meurt
    elseif not e.boss.e then left[#left + 1] = e end -- avec un événement de boss, sa mort serait déjà notée
  end
  if #left == 1 then D.MarkKilled(left[1].kill); return end
  -- Plusieurs rares possibles, aucun noté mort : on demande au joueur, en attendant le butin.
  for _, e in ipairs(left) do D.spotted[e.id] = nil end -- l'un d'eux est mort : plus de lueur
  if #left > 1 and not D.unsure then D.unsure = true; ns.Fire("GPH_UPDATE") end
end

-- Renvoie vrai si c'est un portrait argenté vivant.
function B.OnUnit(unit, died)
  local D = ns.Dungeon
  if not D.inside or not ns.char.inDungeon then return end
  -- Un monstre avec de la rage : la preuve que le jeu dit vrai sur l'énergie des monstres.
  if not B.powerOK and ns.Call("UnitPowerType", unit) == 1 and ns.Call("UnitIsPlayer", unit) == false then B.powerOK = true end
  local class = ns.Call("UnitClassification", unit)
  if class ~= "rare" and class ~= "rareelite" then return end
  local found, exact = candidates(unit, D.List())
  if ns.Call("UnitIsDead", unit) then onCorpse(found, died); return end
  local new, old = false, #found > 0 and exact
  local back = D.Instance().back
  for _, e in ipairs(found) do
    local k = D.Killed(e.kill)
    if not (k and back and k.t < back) then old = false end
    -- Dans le doute avec un boss normal au portrait argenté, on signale quand même le rare, sauf si on combat ce boss.
    if not k and not e.rare and fighting(e) then return true end
  end
  -- Déjà mort, et revu vivant après une sortie : l'instance a été réinitialisée entre-temps.
  if old then D.Split(); D.Sync(); found = candidates(unit, D.List()) end
  for _, e in ipairs(found) do
    if e.rare and not D.Killed(e.kill) and not mateFound(e) and not D.spotted[e.id] then D.spotted[e.id], new = true, true end
  end
  if new then
    ns.Fire("GPH_UPDATE")
    if ns.Rares then ns.Rares.Alert(unit) end -- repéré au survol ou en cible, sans barre de vie
  end
  return true
end

-- Début d'un combat de boss. Seul moyen de reconnaître les rares sans portrait argenté.
function B.OnFight(id)
  local D = ns.Dungeon
  if not D.inside or ns.IsSecret(id) then return end
  B.fight = B.encounters[tonumber(id) or 0]
  for _, e in ipairs(D.List().rares) do
    if fighting(e) and not D.Killed(e.kill) then D.found[e.id] = true; B.Settle(e); ns.Fire("GPH_UPDATE") end
  end
end

-- Un objet que seul ce rare possède vient de tomber (ramassé ou tiré aux dés par n'importe qui du groupe) : il est mort.
function B.OnItem(text)
  local D = ns.Dungeon
  if not D.inside or not ns.char.inDungeon or type(text) ~= "string" or ns.IsSecret(text) then return end
  for id in text:gmatch("item:(%d+)") do
    local e = D.List().byItem[tonumber(id)]
    if e then D.MarkKilled(e.kill) end
  end
end

-- Message d'expérience : il donne le nom du mort.
function B.OnDeadName(name)
  local D, low = ns.Dungeon, lower(name)
  if not low or not D.inside or not ns.char.inDungeon then return end
  for _, e in ipairs(D.List().rares) do if lower(B.Name(e.boss)) == low then D.MarkKilled(e.kill) end end
end

-- Rare ciblé en cliquant sur son portrait : c'est lui, sans aucun doute, jusqu'au prochain changement de cible.
function B.OnExactTarget(e)
  B.exact = e
  if e.rare then B.Settle(e) end
  if ns.Call("UnitIsDead", "target") then ns.Dungeon.MarkKilled(e.kill) end
end

function B.Init()
  ns.On("CHAT_MSG_LOOT", function(_, msg) B.OnItem(msg) end)
  ns.On("START_LOOT_ROLL", function(_, roll) B.OnItem(ns.Call("GetLootRollItemLink", roll)) end)
  for _, event in ipairs({ "UNIT_HEALTH", "UNIT_FLAGS" }) do
    ns.On(event, function(_, unit)
      if ns.IsSecret(unit) or unit ~= "target" then return end
      if B.exact then B.OnExactTarget(B.exact)
      elseif B.alive and ns.Call("UnitIsDead", "target") then B.alive = nil; B.OnUnit("target", true) end
    end)
  end
  ns.On("PLAYER_TARGET_CHANGED", function() B.exact = nil; B.alive = B.OnUnit("target") end)
  ns.On("UNIT_TARGET", function(_, unit) -- cible d'un membre du groupe
    if type(unit) == "string" and not ns.IsSecret(unit) and unit:match("^party%d$") then B.OnUnit(unit .. "target") end
  end)
  ns.On("ENCOUNTER_START", function(_, id) B.OnFight(id) end)
  ns.On("ENCOUNTER_END", function() B.fight, B.fightEnd = nil, ns.now() end)
  ns.On("PLAYER_ENTERING_WORLD", function() B.fight = nil end)
  ns.On("UPDATE_MOUSEOVER_UNIT", function() B.OnUnit("mouseover") end)
  ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit) B.OnUnit(unit) end)
end
