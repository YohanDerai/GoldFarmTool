-- Dungeon.lua : runs de donjon. Détecte l'entrée et la sortie, les boss tués, la fin du run.
--
-- En donjon, Forever cache le nom et l'identifiant des monstres aux addons. Restent lisibles :
--   les événements de boss (ENCOUNTER_END, BOSS_KILL), la source d'un butin, le portrait argenté et le niveau d'un rare.
local _, ns = ...
local L = ns.L
local D = ns.Module("Dungeon")
local B = ns.Bosses
local lower = B.Lower

local OUTSIDE_MAX = 1800   -- secondes dehors avant de considérer le run fini (le jeu réinitialise aussi à 30 min)
local TRIVIAL = 300        -- passage plus court que ça et sans boss : pas un run
local OTHER_DOOR = 60      -- secondes après un retour : aile différente = entré par une autre porte

D.inside = false           -- physiquement dans l'instance (faux si fantôme dehors)
D.spotted = {}             -- [nom] = true : rare aperçu (ou un de ses semblables)
D.found = {}               -- [nom] = true : ciblé par GFT, il est là

function D.Instance() return ns.char.instance end

--------------------------------------------------------------------------------
-- Boss
--------------------------------------------------------------------------------
-- Donjon à afficher : celui en cours, sinon le dernier fait (boss vivants, prêt pour le prochain run).
function D.Shown() return D.Instance() or ns.char.lastDungeon end

-- Clés à afficher : l'aile connue, sinon toutes celles de l'instance.
function D.Keys()
  local inst = D.Shown()
  if not inst then return {} end
  if inst.key and B.byKey[inst.key] then return { inst.key } end
  local out = {}
  for _, d in ipairs(B.byMap[inst.map] or {}) do out[#out + 1] = d.key end
  return out
end

D.BossName = B.Name
D.BossLabel = B.Label

local function build(keys)
  local alliance = ns.Call("UnitFactionGroup", "player") == "Alliance"
  local out = { rares = {}, bosses = {}, byNpc = {}, byItem = {} }
  for _, key in ipairs(keys) do
    for _, b in ipairs(B.byKey[key].bosses) do
      if not (b.horde and alliance) then -- alliés de l'Alliance
        -- kill : nom retenu à sa mort. L'arène (un seul boss sur six) compte une fois.
        local e = { boss = b, key = key, id = b[1], kill = b.group or b[1], npc = b.npcs[1], rare = b.rare or false, chest = b.chest }
        e.counts = not (b.rare or b.opt) and e.kill or nil -- compte pour « Boss x / y »
        table.insert(e.rare and out.rares or out.bosses, e)
        for _, npc in ipairs(b.npcs) do out.byNpc[npc] = e end
        -- Objet possédé par un seul boss ; utile à ceux qui n'ont pas d'événement de boss.
        for _, id in ipairs(b.i or {}) do
          out.byItem[id] = out.byItem[id] == nil and (b.rare or not b.e) and not b.chest and e or false
        end
      end
    end
  end
  return out
end

-- Liste à afficher : { rares, bosses, byNpc, byItem }. Reconstruite seulement si le donjon change.
function D.List()
  local keys = D.Keys()
  local sig = table.concat(keys, "|")
  if not D.list or D.listSig ~= sig then
    D.list, D.listSig = #keys > 0 and build(keys) or { rares = {}, bosses = {}, byNpc = {}, byItem = {} }, sig
  end
  return D.list, sig
end

-- N'importe quel donjon, pour le regarder sans y être : ses boss, son nom (comme dans l'historique), ses niveaux.
local lists = {}
function D.ListOf(key)
  lists[key] = lists[key] or build({ key })
  return lists[key]
end

function D.NameOf(key)
  local d, loc = B.byKey[key], ns.Call("GetLocale")
  local names = ns.MAP_NAMES[d.map]
  local name = names[loc == "frFR" and 2 or 1]
  if loc ~= "frFR" and loc ~= "enUS" and loc ~= "enGB" then -- autres langues : demandé au jeu
    local real = ns.Call("GetRealZoneText", d.map)
    if type(real) == "string" and not ns.IsSecret(real) and real ~= "" and real ~= ns.Call("GetRealZoneText") then name = real end
  end
  return d.wing and name .. " - " .. d.wing or name
end

function D.Levels(key)
  local lo, hi
  for _, b in ipairs(B.byKey[key].bosses) do
    if b.lv then lo, hi = math.min(lo or b.lv, b.lv), math.max(hi or 0, b.lv2 or b.lv) end
  end
  return lo, hi
end

function D.Name()
  local inst = D.Shown()
  if not inst then return nil end
  local d = B.byKey[inst.key or ""]
  return d and d.wing and inst.name .. " - " .. d.wing or inst.name
end

function D.Killed(id)
  local inst = D.Instance()
  return inst and inst.killed[id] or nil
end

-- Boss tués / total (depuis « since » si donné).
function D.Progress(since)
  local inst, total, done, n, m = D.Instance(), {}, {}, 0, 0
  local killed = inst and inst.killed or {}
  for _, e in ipairs(D.List().bosses) do
    if e.counts then
      if not total[e.counts] then total[e.counts] = true; m = m + 1 end
      local k = killed[e.counts]
      if k and not done[e.counts] and (not since or k.t >= since) then done[e.counts] = true; n = n + 1 end
    end
  end
  return n, m
end

-- Boss et rares tués pendant le run en cours (un Reset en plein donjon repart de zéro).
function D.RunBosses()
  local inst, n = D.Instance(), 0
  local since = ns.Session.In("dungeon", ns.Session.Get).created
  for _, k in pairs(inst and inst.killed or {}) do if k.t >= since then n = n + 1 end end
  return n
end

--------------------------------------------------------------------------------
-- Boss tués
--------------------------------------------------------------------------------
local function isFinal(id)
  local d = B.byKey[D.Instance().key or ""]
  return d ~= nil and d.final == id
end

function D.MarkKilled(id, t)
  local inst = D.Instance()
  if not inst or inst.killed[id] then return false end
  inst.killed[id] = { t = t or ns.now(), at = D.RunTime() } -- at : depuis le début du run
  D.spotted[id], D.found[id], D.unsure = nil, nil, nil
  for _, group in ipairs({ D.List().rares, D.List().bosses }) do
    for _, e in ipairs(group) do if e.kill == id and (e.rare or e.boss.silver) then B.Settle(e) end end
  end
  local n, m = D.Progress()
  local s = ns.Session.In("dungeon", ns.Session.Get)
  -- Temps du donjon : seulement si tous les boss morts l'ont été pendant ce run (pas après un Reset en route).
  if not s.clear and not inst.cut and ((m > 0 and n >= m) or isFinal(id)) and D.Progress(s.created) == n and inst.killed[id].at > 0 then
    s.clear = inst.killed[id].at
  end
  ns.Fire("GPH_UPDATE")
  return true
end

-- Reset ou Annuler : tous les boss repassent vivants.
function D.Revive()
  local inst = D.Instance()
  if not inst then return end
  if next(inst.killed) then inst.cut = true end -- run coupé en route : pas de « Fini en »
  inst.killed, inst.back = {}, nil
  D.spotted, D.found, D.unsure = {}, {}, nil
end

-- Clic molette sur un portrait : corrige à la main (mort ou vivant).
function D.ToggleKilled(id)
  local inst = D.Instance()
  if not inst then return end
  if inst.killed[id] then inst.killed[id] = nil; ns.Fire("GPH_UPDATE") else D.MarkKilled(id) end
end

-- Événement de boss : numéro de rencontre + nom dans la langue du jeu.
function D.OnEncounter(id, name)
  local inst = D.Instance()
  if not ns.char.inDungeon or not inst then return end
  if ns.IsSecret(id) then id = nil end
  local hit = B.encounters[tonumber(id) or 0]
  local ids = {}
  if hit then
    inst.key = hit.key -- l'aile est sûre
    for _, b in ipairs(hit) do ids[#ids + 1] = b.group or b[1] end
  else
    local low = lower(name)
    if not low then return end
    ids[1] = name
    local list = D.List()
    for _, group in ipairs({ list.rares, list.bosses }) do
      for _, e in ipairs(group) do if lower(B.Name(e.boss)) == low then ids[1] = e.kill end end
    end
  end
  -- Un boss déjà mort meurt encore après une sortie : l'instance a été réinitialisée entre-temps.
  local before = inst.killed[ids[1]]
  if before and inst.back and before.t < inst.back then D.Split() end
  for _, x in ipairs(ids) do D.MarkKilled(x) end
end

-- Cadavre fouillé : reconnaît les rares, qui n'ont souvent pas d'événement de boss.
function D.OnLootSource(guid)
  if not ns.char.inDungeon then return end
  local npc = tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
  local e = npc and D.List().byNpc[npc]
  if e then D.MarkKilled(e.kill) end
end

-- Quelle aile ? Relu chaque seconde, d'après la salle où l'on est.
function D.Sync()
  local inst = D.Instance()
  if not inst or not D.inside then return end
  local key = B.Find(inst.map)
  if key and key ~= inst.key then
    -- Sorti puis rentré par la porte d'une autre aile : autre run.
    if inst.key and B.byKey[inst.key] and inst.back and ns.now() - inst.back < OTHER_DOOR and next(inst.killed) then
      D.Split(); inst = D.Instance()
    end
    inst.key = key
    ns.Fire("GPH_UPDATE")
  end
end

--------------------------------------------------------------------------------
-- Resets restants
-- Règle de Blizzard (20/11/2026) : réinitialiser et entrer 5 fois par heure au maximum, pour chaque donjon.
-- Blizzard ne dit pas d'où part l'heure. Hypothèse, comme sur Classic : chaque entrée dans une instance neuve
-- rend sa place 60 min plus tard. Si le jeu refuse l'entrée plus tôt que prévu, on compte depuis la sortie
-- quand cela explique le refus.
--------------------------------------------------------------------------------
D.MAX_RESETS = 5
local HOUR = 3600

local function entries()
  ns.char.entries = ns.char.entries or {}
  return ns.char.entries
end

-- Dernière instance connue de ce donjon (ou de n'importe lequel).
local function lastEntry(map)
  local list = entries()
  for i = #list, 1, -1 do if not map or list[i].map == map then return list[i] end end
end

local function addEntry(map, name, t)
  local list, now = entries(), ns.now()
  local old = lastEntry(map)
  if old then old.left, old.reset = old.left or t, true end
  for i = #list, 1, -1 do
    local e = list[i]
    if e.left and now - e.left > HOUR then table.remove(list, i) end
  end
  list[#list + 1] = { map = map, name = name, t = t }
end

-- Entrée dans un donjon : instance neuve, ou retour dans la même (pas réinitialisée, sortie il y a moins de 30 min) ?
local function trackEnter(map, name)
  local e = lastEntry(map)
  if e and not e.reset and ns.now() - (e.left or ns.now()) < OUTSIDE_MAX then
    e.left = nil
    for i, x in ipairs(entries()) do if x == e then table.remove(entries(), i); break end end
    table.insert(entries(), e) -- le dernier visité est celui qu'on affiche
  else
    if #select(2, D.Resets(map)) >= D.MAX_RESETS then ns.db.resetFrom = nil end -- entrée acceptée : on comptait trop large
    addEntry(map, name, ns.now())
  end
  ns.char.refused = nil
end

local function trackLeave()
  local e = lastEntry()
  if e then e.left = e.left or ns.now() end
end

-- Donjon affiché (le dernier visité), et secondes avant le retour de chaque place prise, la plus proche d'abord.
function D.Resets(map, from)
  local last, now, waits = lastEntry(map), ns.now(), {}
  if not last then return nil, waits, false end
  for _, e in ipairs(entries()) do
    if e.map == last.map then
      local start = (from or ns.db.resetFrom) == "left" and (e.left or now) or e.t
      if start + HOUR > now then waits[#waits + 1] = start + HOUR - now end
    end
  end
  table.sort(waits)
  while #waits > D.MAX_RESETS do table.remove(waits, 1) end
  local r = ns.char.refused
  return last, waits, r ~= nil and r.map == last.map and now - r.t < 600
end

function D.ResetsLeft(map)
  local _, waits, refused = D.Resets(map)
  return refused and 0 or D.MAX_RESETS - #waits
end

-- Dernière instance de chaque donjon gardé en mémoire, du plus récent au plus ancien.
local function dungeons()
  local list, seen, out = entries(), {}, {}
  for i = #list, 1, -1 do
    local e = list[i]
    if not seen[e.map] then seen[e.map] = true; out[#out + 1] = e end
  end
  return out
end

-- Les autres donjons faits dans l'heure (places encore prises), le plus bloqué d'abord :
-- { map, name, left, waits }. Le donjon de la barre (le dernier visité) n'y est pas.
function D.OtherResets()
  local out = {}
  for i, e in ipairs(dungeons()) do
    if i > 1 then
      local _, waits = D.Resets(e.map)
      if #waits > 0 then out[#out + 1] = { map = e.map, name = e.name, left = D.ResetsLeft(e.map), waits = waits } end
    end
  end
  table.sort(out, function(a, b)
    if a.left ~= b.left then return a.left < b.left end
    return a.waits[1] < b.waits[1]
  end)
  return out
end

-- Dernier donjon pas encore réinitialisé (le jeu le fait seul après 30 min dehors).
local function toReset()
  local list = entries()
  for i = #list, 1, -1 do
    local e = list[i]
    if not e.reset and ns.now() - (e.left or ns.now()) < OUTSIDE_MAX then return e end
  end
end

-- Peut-on réinitialiser les donjons dans le jeu ? Sinon, pourquoi (mêmes règles que le menu du portrait).
function D.CanResetGame()
  if type(_G.ResetInstances) ~= "function" then return false, L"impossible sur ce jeu." end
  if ns.char.inDungeon or ns.Call("IsInInstance") then return false, L"sors d'abord du donjon." end
  if ns.Call("IsInGroup") and not ns.Call("UnitIsGroupLeader", "player") then return false, L"seul le chef du groupe peut le faire." end
  if not toReset() then return false end -- rien à réinitialiser
  return true
end

-- Comme « Réinitialiser les instances » du menu du portrait. À appeler depuis un clic. Le chrono n'est pas touché.
function D.ResetGame()
  local ok, why = D.CanResetGame()
  if not ok then
    if why then ns.Print(L"donjon pas réinitialisé dans le jeu : " .. why) end
    return false
  end
  local e = toReset()
  pcall(_G.ResetInstances)
  if _G.C_Timer then
    _G.C_Timer.After(3, function()
      if not e.reset then ns.Print(e.name .. L" n'a pas été réinitialisé par le jeu. Essaie avec un clic droit sur ton portrait.") end
    end)
  end
  return true
end

-- Dernier boss mort : le run est fini.
function D.RunDone()
  local inst = D.Instance()
  local d = inst and B.byKey[inst.key or ""]
  return not inst or d ~= nil and inst.killed[d.final] ~= nil
end

local function minutes(sec) return math.max(1, math.ceil(sec / 60)) .. " min" end

local function announce(e)
  local _, waits = D.Resets(e.map)
  local n = D.MAX_RESETS - #waits
  ns.Print((L"%s réinitialisé : %s%s"):format(e.name, n == 0 and L"plus aucun reset, prochain dans " .. minutes(waits[1])
    or (n > 1 and L"%d resets restants sur %d" or L"%d reset restant sur %d"):format(n, D.MAX_RESETS),
    #waits > 0 and L", tous de retour dans " .. minutes(waits[#waits]) .. "." or "."))
end

-- « Vous êtes entré dans trop d'instances récemment. »
function D.OnRefused(msg)
  local text = _G.TRANSFER_ABORT_TOO_MANY_INSTANCES
  if ns.IsSecret(msg) or type(text) ~= "string" or msg ~= text then return end
  local last, waits = D.Resets()
  if not last then return end
  -- Le jeu ne dit pas pour quel donjon. Un autre donjon déjà à 0 (ex. LBRS plein, on sort de BRD) :
  -- c'est lui qu'on a voulu retenter, le compteur du dernier donjon ne change pas.
  for _, o in ipairs(D.OtherResets()) do
    if o.left == 0 then ns.Fire("GPH_UPDATE"); return end
  end
  if #waits < D.MAX_RESETS then
    local _, other = D.Resets(last.map, "left")
    if #other >= D.MAX_RESETS then ns.db.resetFrom = "left" else ns.char.refused = { map = last.map, t = ns.now() } end
  end
  ns.Fire("GPH_UPDATE")
end

-- Prévient quand une place se libère après avoir été bloqué, pour chaque donjon (même celui qu'on a quitté).
function D.CheckResets()
  D.blocked = D.blocked or {}
  local still = {}
  for _, e in ipairs(dungeons()) do
    if D.ResetsLeft(e.map) == 0 then D.blocked[e.map] = e.name; still[e.map] = true end
  end
  for map, name in pairs(D.blocked) do
    if not still[map] then
      D.blocked[map] = nil
      ns.Print((L"%s : un reset est de nouveau disponible."):format(name))
    end
  end
end

--------------------------------------------------------------------------------
-- Début et fin de run
--------------------------------------------------------------------------------
local function newInstance(map, name, from)
  ns.char.instance = { map = map, name = name, from = from or ns.now(), killed = {} }
  D.spotted, D.found, D.unsure = {}, {}, nil
  ns.char.instance.key = B.Find(map)
end

--------------------------------------------------------------------------------
-- Le chrono de l'onglet Donjon ne s'arrête que si le joueur le demande : il continue dehors et d'un run à l'autre.
-- La session retient le temps de chaque run : runs = runs finis, lapStart / lapEnd = début et sortie du run en cours
-- (en secondes de chrono).
--------------------------------------------------------------------------------
function D.RunTime()
  return ns.Session.In("dungeon", function()
    local s = ns.Session.Get()
    return math.max(0, (s.lapEnd or ns.Session.Elapsed()) - (s.lapStart or 0))
  end)
end

-- Run en cours, nil s'il ne compte pas (simple passage).
function D.CurrentRun()
  local inst, S = D.Instance(), ns.Session
  if not inst or S.In("dungeon", S.State) == "stopped" then return nil end
  local s, time, bosses = S.In("dungeon", S.Get), D.RunTime(), D.RunBosses()
  if time < TRIVIAL and bosses == 0 then return nil end
  local n, m = D.Progress(s.created)
  local loot, value, money = S.In("dungeon", S.RunLoot)
  return { zone = D.Name(), time = time, bosses = bosses, main = n, total = m, clear = s.clear,
           loot = loot, value = value, money = money }
end

-- L'instance est finie : note le temps du run. Le chrono n'est pas touché.
function D.CloseRun()
  local s, run = ns.Session.In("dungeon", ns.Session.Get), D.CurrentRun()
  if run then
    s.runs = s.runs or {}
    s.runs[#s.runs + 1] = run
    ns.Session.In("dungeon", ns.Session.ClearRunLoot)
    ns.Print((L"run %d terminé : %s, %d boss en %s."):format(#s.runs, ns.ZoneText(run.zone), run.bosses, ns.FormatTime(run.time)))
  end
  s.clear, s.lapStart, s.lapEnd = nil, nil, nil
  local inst = D.Instance()
  if inst then ns.char.lastDungeon = { map = inst.map, name = inst.name, key = inst.key } end
  ns.char.instance, D.spotted, D.found, D.unsure = nil, {}, {}, nil
  ns.Fire("GPH_UPDATE")
end

-- On s'aperçoit après coup que l'instance est neuve : l'ancien run s'arrête à la dernière sortie.
function D.Split()
  local inst, s = D.Instance(), ns.Session.In("dungeon", ns.Session.Get)
  local same, later = s.created <= inst.back, {} -- un Reset depuis le retour : le run repart déjà de zéro
  for id, k in pairs(inst.killed) do if k.t >= inst.back then later[id] = k end end
  for id in pairs(later) do inst.killed[id] = nil end
  if same then s.lapEnd = inst.outElapsed; D.CloseRun() end
  newInstance(inst.map, inst.name, inst.back)
  if not inst.raid then addEntry(inst.map, inst.name, inst.back) end
  ns.char.instance.raid, ns.char.instance.killed = inst.raid, later
  if same then
    s.lapStart = inst.backElapsed or 0
    for _, k in pairs(later) do k.at = math.max(0, k.at + (inst.lapStart or 0) - s.lapStart) end
  end
end

function D.Enter(map, name, raid)
  local S, inst, now = ns.Session, D.Instance(), ns.now()
  if not raid then trackEnter(map, name) end -- les raids ont leur propre verrou
  D.inside = true
  -- Le farm en extérieur se met en pause tout seul.
  S.In("farm", function()
    local s = S.Get()
    if s.running then S.Pause(); s.autoPaused = true end
  end)
  ns.char.inDungeon = true
  S.In("dungeon", function()
    local s = S.Get()
    if inst and inst.map == map and now - (inst.leftAt or now) < OUTSIDE_MAX then
      if inst.leftAt then
        inst.back, inst.outElapsed, inst.backElapsed, inst.lapStart = now, s.lapEnd or S.Elapsed(), S.Elapsed(), s.lapStart
        s.lapEnd = nil
      end
      inst.leftAt = nil
    else
      if inst then D.CloseRun() end
      newInstance(map, name)
      ns.char.instance.raid = raid or nil
      s.lapStart, s.lapEnd = S.Elapsed(), nil
      s.hold = nil -- nouveau donjon : un ancien Annuler ne bloque plus le chrono
    end
    if s.autoPaused then S.Start() end -- mis en pause par une ancienne version
  end)
  ns.UI.SetView("dungeon")
end

function D.Leave()
  local S, inst = ns.Session, D.Instance()
  D.inside, ns.char.inDungeon = false, nil
  if not (inst and inst.raid) then trackLeave() end
  if inst then inst.leftAt = inst.leftAt or ns.now() end
  if S.In("dungeon", S.State) == "stopped" then -- rien en cours : retour au farm
    S.In("farm", function() if S.Get().autoPaused then S.Start() end end)
    ns.UI.SetView("farm")
    return
  end
  local s = S.In("dungeon", S.Get)
  s.lapEnd = S.In("dungeon", S.Elapsed)
  ns.Fire("GPH_UPDATE")
end

-- Où est-on ? Mort et fantôme dehors : toujours dans le run (le chrono continue).
function D.Check()
  local isIn, kind = ns.Call("IsInInstance")
  if isIn and (kind == "party" or kind == "raid") then
    local info = { ns.Call("GetInstanceInfo") }
    local map, name = tonumber(info[8]), info[1]
    if not map then return end
    local inst = D.Instance()
    if D.inside and inst and inst.map == map then D.Sync() else D.Enter(map, name or L"Donjon", kind == "raid") end
    return
  end
  D.inside = false
  if ns.char.inDungeon and not ns.Call("UnitIsDeadOrGhost", "player") then D.Leave() end
end

-- Dehors depuis trop longtemps : le run est fini.
function D.CheckTimeout()
  local inst = D.Instance()
  if inst and not ns.char.inDungeon and inst.leftAt and ns.now() - inst.leftAt >= OUTSIDE_MAX then
    D.CloseRun()
  end
end

-- « Zul'Farrak a été réinitialisé. »
function D.OnSystemMessage(msg)
  local inst, text = D.Instance(), lower(msg)
  local fmt = lower(_G.INSTANCE_RESET_SUCCESS or "%s has been reset.")
  if not text or not fmt or D.inside then return end
  local a, b = fmt:find("%%%d?%$?s")
  if not a then return end
  local function is(name) return text == fmt:sub(1, a - 1) .. (lower(name) or "") .. fmt:sub(b + 1) end
  if inst and is(inst.name) then
    D.CloseRun()
  end
  local list = entries()
  for i = #list, 1, -1 do
    local e = list[i]
    if is(e.name) then
      if not e.reset then e.reset = true; announce(e) end
      break
    end
  end
  ns.Fire("GPH_UPDATE")
end

-- Le chrono part au premier combat (l'attente du groupe à l'entrée ne compte pas), et repart s'il était en pause
-- ou annulé : en donjon, un combat lance toujours le chrono.
function D.OnCombat()
  if not ns.char.inDungeon then D.Check() end -- entrée pas encore vue
  if not ns.char.inDungeon or not ns.db.autoStart then return end
  local S = ns.Session
  S.In("dungeon", function()
    local s = S.Get()
    if not s.running then s.hold = nil; S.Start() end
  end)
end

-- Toi ou quelqu'un du groupe en combat ? (le tank tire les monstres avant que tu ne frappes)
local function groupFighting()
  if ns.Call("UnitAffectingCombat", "player") then return true end
  local raid = ns.Call("IsInRaid")
  for i = 1, raid and 40 or 4 do
    if ns.Call("UnitAffectingCombat", (raid and "raid" or "party") .. i) then return true end
  end
  return false
end

-- Chaque seconde : le groupe se bat et le chrono ne tourne pas.
function D.CheckCombat()
  if not ns.char.inDungeon or not ns.db.autoStart then return end
  if not ns.Session.In("dungeon", ns.Session.Get).running and groupFighting() then D.OnCombat() end
end

function D.Init()
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "ZONE_CHANGED_NEW_AREA" }) do
    ns.On(e, function() D.Check() end)
  end
  ns.On("PLAYER_LOGOUT", function()
    local inst = D.Instance()
    if inst and ns.char.inDungeon then
      inst.leftAt = ns.now()
      if not inst.raid then trackLeave() end
    end
  end)
  ns.On("ENCOUNTER_END", function(_, id, name, _, _, success)
    if not ns.IsSecret(success) and (success == 1 or success == true) then D.OnEncounter(id, name) end
  end)
  ns.On("BOSS_KILL", function(_, id, name) D.OnEncounter(id, name) end)
  ns.On("PLAYER_REGEN_DISABLED", function() D.OnCombat() end)
  ns.On("CHAT_MSG_SYSTEM", function(_, msg) D.OnSystemMessage(msg); D.OnRefused(msg) end)
  ns.On("UI_ERROR_MESSAGE", function(_, _, msg) D.OnRefused(msg) end)
end
