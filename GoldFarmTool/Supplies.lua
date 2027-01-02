-- Supplies.lua : consommables utilisés (élixirs, potions, parchemins, huiles, nourriture...) et leur prix à l'HV.
-- Leur coût est retiré de l'or total, en entier. Dans l'or par heure, il est réparti sur la durée de l'effet :
-- un élixir d'une heure à 5 po coûte 5 po / h dès la première minute (et pas 300 po / h).
--
-- Un consommable est compté quand deux choses arrivent ensemble : le joueur lance le sort de l'objet, et l'objet
-- quitte les sacs. Barre d'action, macro ou clic dans les sacs : tout passe par là. Vendre, envoyer par courrier,
-- ranger en banque ou détruire un objet ne lance pas son sort : rien n'est compté.
local _, ns = ...
local Su = ns.Module("Supplies")

local MATCH = 3      -- secondes au plus entre le sort et la disparition de l'objet (l'ordre varie)
Su.SPREAD = 600      -- secondes : potion ou autre effet immédiat, ou durée inconnue
Su.LONGEST = 7200    -- 2 h : flacons
Su.PREP = 600        -- secondes : bu juste avant de démarrer ou d'entrer dans un donjon, ça compte pour ce run

Su.counts = {}       -- [itemId] = nombre dans les sacs au dernier relevé (0 : il n'y en a plus)
Su.casts, Su.drops = {}, {} -- sorts et disparitions en attente l'un de l'autre
Su.blind = nil       -- heure du dernier sort caché par le jeu

-- Ce qui s'utilise sans être un consommable : contenants, armes, armures, recettes, clés.
local SKIP = { [1] = true, [2] = true, [4] = true, [9] = true, [13] = true }

-- Sort de l'objet : { id, name, class }, ou false s'il ne s'utilise pas. Demandé au jeu une fois par objet.
local spells = {}
function Su.ItemSpell(id)
  local known = spells[id]
  if known ~= nil then return known end
  local C = _G.C_Item or {}
  local class = select(6, ns.Call(C.GetItemInfoInstant or _G.GetItemInfoInstant, id))
  if class and SKIP[class] then spells[id] = false; return false end
  local name, spell = ns.Call(C.GetItemSpell or _G.GetItemSpell, id)
  if name or spell then
    spells[id] = { id = spell, name = name, class = class }
    return spells[id]
  end
  if class and ns.Prices.ItemInfo(id) then spells[id] = false end -- objet chargé et pas de sort ; sinon on redemandera
  return false
end

--------------------------------------------------------------------------------
-- Détection
--------------------------------------------------------------------------------
local function purge(list)
  for i = #list, 1, -1 do if ns.now() - list[i].t > MATCH then table.remove(list, i) end end
end

local function same(cast, spell)
  return cast.id == spell.id or cast.name ~= nil and cast.name == spell.name
end

-- Un exemplaire de cet objet vient de quitter les sacs.
local function onDrop(id)
  local spell = Su.ItemSpell(id)
  if not spell then return end
  for i, c in ipairs(Su.casts) do
    if same(c, spell) then table.remove(Su.casts, i); Su.Add(id); return end
  end
  -- Sort caché par le jeu (combat) : seuls les vrais consommables comptent, et jamais chez un marchand.
  if Su.blind and ns.now() - Su.blind <= MATCH and spell.class == 0 and not (ns.Junk and ns.Junk.merchant) then
    Su.Add(id)
    return
  end
  Su.drops[#Su.drops + 1] = { item = id, t = ns.now() }
end

function Su.OnCast(unit, _, spellId)
  if unit ~= "player" or spellId == nil then return end
  purge(Su.casts); purge(Su.drops)
  if ns.IsSecret(spellId) then
    Su.blind = ns.now()
    local waiting = Su.drops
    Su.drops = {}
    for _, d in ipairs(waiting) do onDrop(d.item) end
    return
  end
  local CS = _G.C_Spell
  local cast = { id = spellId, name = CS and ns.Call(CS.GetSpellName, spellId), t = ns.now() }
  for i, d in ipairs(Su.drops) do
    if same(cast, Su.ItemSpell(d.item)) then table.remove(Su.drops, i); Su.Add(d.item); return end
  end
  Su.casts[#Su.casts + 1] = cast
end

-- Relevé des sacs : seulement les objets qui s'utilisent. first : premier relevé, rien à comparer.
local seen = {}
function Su.ScanBags(first)
  local C, CI = _G.C_Container, _G.C_Item or {}
  if not C or type(C.GetContainerItemID) ~= "function" then return end
  local count = CI.GetItemCount or _G.GetItemCount
  if type(count) ~= "function" then return end
  for id in pairs(seen) do seen[id] = nil end
  for bag = 0, 5 do
    for slot = 1, ns.Call(C.GetContainerNumSlots, bag) or 0 do
      local id = ns.Call(C.GetContainerItemID, bag, slot)
      if id and not seen[id] and Su.ItemSpell(id) then seen[id] = ns.Call(count, id) or 0 end
    end
  end
  purge(Su.casts); purge(Su.drops)
  for id, before in pairs(Su.counts) do
    local now = seen[id] or 0
    if now ~= before then
      Su.counts[id] = now
      if not first then for _ = 1, math.min(5, before - now) do onDrop(id) end end
    end
  end
  for id, n in pairs(seen) do if not Su.counts[id] then Su.counts[id] = n end end
end

--------------------------------------------------------------------------------
-- Compte
--------------------------------------------------------------------------------
-- Prix d'achat : l'annonce de l'HV, sans la taxe (c'est le vendeur qui la paie). Pas de prix HV : le prix PNJ.
function Su.Unit(e)
  if e.ah and ns.Prices.AHSellable(e) then return e.ah, "ah" end
  if (e.vendor or 0) > 0 then return e.vendor, "vendor" end
  return 0, nil
end

-- Durée la plus longue écrite dans la description d'un sort, en secondes (« pendant 1 h », « for 30 min »).
local UNITS = { h = 3600, hr = 3600, hrs = 3600, hour = 3600, hours = 3600, heure = 3600, heures = 3600,
  m = 60, min = 60, mins = 60, minute = 60, minutes = 60 }
function Su.ParseDuration(text)
  local best = 0
  text = text:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("|4", ""):lower() -- espaces insécables, « |4heure:heures; »
  for n, unit in text:gmatch("(%d+) ?(%a+)") do
    if UNITS[unit] then best = math.max(best, tonumber(n) * UNITS[unit]) end
  end
  return best
end

local function keepDuration(e, sec) e.dur = math.max(Su.SPREAD, math.min(Su.LONGEST, sec)) end

-- Durée de l'effet : lue une fois dans la description du sort. Pas encore chargée : redemandée la prochaine fois.
function Su.Duration(e)
  if e.dur then return e.dur end
  local spell, CS = Su.ItemSpell(e.id), _G.C_Spell
  local text = spell and spell.id and CS and ns.Call(CS.GetSpellDescription, spell.id)
  if type(text) == "string" and text ~= "" then keepDuration(e, Su.ParseDuration(text)) end
  return e.dur or Su.SPREAD
end

-- Juste après l'usage, le jeu connaît la vraie durée de l'effet : elle remplace celle de la description.
local function readAura(e)
  local spell, A = Su.ItemSpell(e.id), _G.C_UnitAuras
  local aura = spell and spell.id and A and ns.Call(A.GetPlayerAuraBySpellID, spell.id)
  local sec = type(aura) == "table" and aura.duration
  if not ns.IsSecret(sec) and type(sec) == "number" and sec > Su.SPREAD then keepDuration(e, sec) end
end

-- Ajoute (n > 0) ou retire (n < 0) à la session en cours, et au run de donjon en cours.
function Su.Put(id, n)
  local S = ns.Session
  local s = S.Get()
  local e = s.used[id]
  if not e then
    if n < 0 then return end
    e = { id = id, qty = 0 }
    s.used[id] = e
  end
  ns.Prices.Refresh(e)
  if not e.name and e.link then e.name = e.link:match("%[(.-)%]") end
  e.qty = e.qty + n
  -- at : chrono de la session à chaque usage, pour répartir le coût dans l'or par heure
  e.at = e.at or {}
  for _ = 1, n do e.at[#e.at + 1] = S.Elapsed() end
  while #e.at > math.max(0, e.qty) do table.remove(e.at) end
  if n > 0 and _G.C_Timer then _G.C_Timer.After(1, function() readAura(e) end) end
  if e.qty <= 0 then s.used[id] = nil end
  if S.Mode() == "dungeon" then
    s.runUsed = s.runUsed or {}
    local r = (s.runUsed[id] or 0) + n
    s.runUsed[id] = r > 0 and r or nil
  end
  ns.Fire("GPH_UPDATE")
end

local function recent()
  ns.char.prep = ns.char.prep or {}
  local list = ns.char.prep
  for i = #list, 1, -1 do if ns.now() - list[i].t > Su.PREP then table.remove(list, i) end end
  return list
end

-- Un consommable vient d'être utilisé. Chrono arrêté dehors : gardé 10 min, pour la session qui va démarrer.
function Su.Add(id)
  local S = ns.Session
  local s, mode = S.Get(), S.Mode()
  -- Métiers n'a pas de consommables : bu en capitale, c'est pour le farm ou le donjon qui suit.
  local on = mode ~= "craft" and (s.running or ns.char.inDungeon or mode == "dungeon" and s.away)
  if on then Su.Put(id, 1) end
  if not ns.char.inDungeon then
    local list = recent()
    list[#list + 1] = { id = id, t = ns.now(), mode = on and mode or nil }
  end
end

-- La session démarre : ce qui a été bu juste avant est pour elle. enter : on entre dans un donjon, où les
-- élixirs bus devant l'entrée comptent même si le chrono de farm tournait.
function Su.TakePrep(enter)
  local S = ns.Session
  local mode = S.Mode()
  if mode == "craft" then return end
  for _, p in ipairs(recent()) do
    if not p.mode or enter and p.mode == "farm" then
      if p.mode then S.In("farm", Su.Put, p.id, -1) end
      p.mode = mode
      Su.Put(p.id, 1)
    end
  end
end

-- Liste utilisée, la plus chère d'abord : { entry, value, unit, src }, et le total.
function Su.List()
  local list, total = {}, 0
  for _, e in pairs(ns.Session.Get().used) do
    local unit, src = Su.Unit(e)
    list[#list + 1] = { entry = e, value = unit * e.qty, unit = unit, src = src }
    total = total + unit * e.qty
  end
  table.sort(list, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.entry.id < b.entry.id
  end)
  return list, total
end

-- Coût total, et la part déjà « consommée » : chaque exemplaire compte peu à peu, sur la durée de son effet.
function Su.Cost()
  local total, spent, now = 0, 0, ns.Session.Elapsed()
  for _, e in pairs(ns.Session.Get().used) do
    local unit, dur, at = Su.Unit(e), Su.Duration(e), e.at or {}
    total = total + unit * e.qty
    for i = 1, e.qty do spent = spent + unit * math.max(0, math.min(1, (now - (at[i] or 0)) / dur)) end
  end
  return total, spent
end

-- Figé pour l'historique : { id, link, q, n, u }, et le total. counts : quantités d'un run ; nil = toute la session.
function Su.Snapshot(counts)
  local out, total = {}, 0
  for _, it in ipairs((Su.List())) do
    local e = it.entry
    local n = counts and counts[e.id] or not counts and e.qty or 0
    if n > 0 then
      out[#out + 1] = { id = e.id, link = e.link, q = e.quality, n = n, u = it.unit }
      total = total + it.unit * n
    end
  end
  if #out == 0 then return nil, 0 end
  return out, total
end

-- Consommables à ajouter à la main : ceux des sacs, et ceux finis depuis la connexion.
function Su.Known()
  local out = {}
  for id, n in pairs(Su.counts) do
    local spell = Su.ItemSpell(id)
    if spell and spell.class == 0 then
      local name, link, quality = ns.Prices.ItemInfo(id)
      if name then out[#out + 1] = { id = id, n = n, name = name, sort = name:gsub("É", "E") .. id, link = link, quality = quality } end
    end
  end
  table.sort(out, function(a, b) return a.sort < b.sort end)
  return out
end

-- « gagné 20po - consommables 5po = net 15po » ; sans consommable : « gagné 20po ».
function Su.Balance(gained, cost)
  local M = ns.FormatMoney
  if (cost or 0) <= 0 then return (ns.L"gagné %s"):format(M(gained, true)) end
  return (ns.L"gagné %s - consommables %s = net %s"):format(M(gained, true), M(cost, true), M(gained - cost, true))
end

function Su.Init()
  ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, castGUID, spellId) Su.OnCast(unit, castGUID, spellId) end)
  ns.On("BAG_UPDATE_DELAYED", function() Su.ScanBags(not Su.ready); Su.ready = true end)
  ns.On("PLAYER_ENTERING_WORLD", function() if not Su.ready then Su.ScanBags(true) end end)
end
