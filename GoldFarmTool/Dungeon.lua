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
  if inst.raid then D.LockRaid(inst.map) end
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
  -- Dans un donjon, le numéro de copie (5e champ) est faux et change à chaque cadavre (constaté le 01/01/2027) : il ne
  -- dit rien sur un reset. Seul le numéro du monstre est vrai.
  local npc = tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
  local e = npc and D.List().byNpc[npc]
  if e then D.MarkKilled(e.kill) end
end

-- Quelle aile ? Relu chaque seconde, d'après la salle où l'on est.
function D.Sync()
  local inst = D.Instance()
  if not inst or not D.inside then return end
  if D.seat then D.CheckSeat(); inst = D.Instance() end
  local key = B.Find(inst.map)
  if key and key ~= inst.key then
    -- Sorti puis rentré par la porte d'une autre aile : autre run.
    if inst.key and B.byKey[inst.key] and inst.back and ns.now() - inst.back < OTHER_DOOR and next(inst.killed) then
      D.Split(true); inst = D.Instance()
    end
    inst.key = key
    ns.Fire("GPH_UPDATE")
  end
end

--------------------------------------------------------------------------------
-- Resets restants
-- Règle constatée en jeu (14/12/2026) : 5 resets par heure, tous donjons confondus. Chaque reset prend une
-- place, rendue 1 h après le reset. Entrer dans un donjon neuf ne coûte rien, et un donjon que le jeu
-- réinitialise seul (30 min dehors) non plus. Ex. : 4 resets de LBRS, BRD accepté, reset de BRD, BRD refusé.
-- (Le correctif de Blizzard du 20/11 parle de « chaque donjon », mais le jeu applique une limite commune.)
-- Raids : même règle (constaté le 30/12/2026, Profondeurs des Saisons : 5 resets de 23:33 à 00:31, entrée refusée,
-- puis acceptée 1 h après le premier). Seuls les resets annoncés par le jeu comptent.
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

-- Heure du reset (les instances réinitialisées avant la 1.4.1 n'ont que leur heure de sortie).
local function resetTime(e)
  return e.resetAt or (e.reset and e.manual ~= false and e.left) or nil
end

local function addEntry(map, name, t, raid)
  local list, now = entries(), ns.now()
  local old = lastEntry(map)
  -- Même donjon, instance neuve sans reset vu : le jeu l'a réinitialisée seul (30 min dehors), ça ne compte pas.
  if old and not old.reset then old.left, old.reset, old.manual = old.left or t, true, false end
  for i = #list, 1, -1 do
    local e = list[i]
    -- Une instance quittée (ou jamais quittée : déconnexion dedans) depuis plus de 2 h ne sert plus à rien.
    if now - math.max(e.t, e.left or 0, e.resetAt or 0) > 2 * HOUR then table.remove(list, i) end
  end
  list[#list + 1] = { map = map, name = name, t = t, raid = raid or nil }
end

-- Entrée dans un donjon : instance neuve, ou retour dans la même (pas réinitialisée, sortie il y a moins de 30 min) ?
local function trackEnter(map, name, raid)
  local e = lastEntry(map)
  if e and not e.reset and ns.now() - (e.left or ns.now()) < OUTSIDE_MAX then
    e.left = nil
    for i, x in ipairs(entries()) do if x == e then table.remove(entries(), i); break end end
    table.insert(entries(), e) -- le dernier visité est celui qu'on affiche
  else
    addEntry(map, name, ns.now(), raid)
  end
  ns.char.refused = nil
end

local function trackLeave()
  local e = lastEntry()
  if not e then return end
  e.left = e.left or ns.now()
  -- with : le groupe de ce run. Seul quelqu'un qui en était peut avoir réinitialisé ce donjon-là. nil : groupe illisible.
  e.with = {}
  ns.Trade.OnRoster()
  for name in pairs(ns.Trade.members) do e.with[name] = true end
  local unknown = e.with[_G.UNKNOWNOBJECT or "Unknown"] or e.with.Inconnu -- nom pas encore reçu par le jeu
  if unknown or not next(e.with) and ns.Call("IsInGroup") then e.with = nil end
end

-- Dernier donjon visité, et secondes avant le retour de chaque place prise (tous donjons), la plus proche d'abord.
-- refused : le jeu vient de refuser une entrée alors qu'on croyait avoir une place.
function D.Resets()
  local last, now, waits = lastEntry(), ns.now(), {}
  if not last then return nil, waits, false end
  for i = #entries(), 1, -1 do -- un raid ne compte qu'une fois réinitialisé
    local e = entries()[i]
    if not e.raid or e.resetAt then last = e; break end
  end
  for _, e in ipairs(entries()) do
    local t = resetTime(e)
    if t and t + HOUR > now then waits[#waits + 1] = t + HOUR - now end
  end
  table.sort(waits)
  while #waits > D.MAX_RESETS do table.remove(waits, 1) end
  local r = ns.char.refused
  return last, waits, r ~= nil and now - r.t < 600
end

function D.ResetsLeft()
  local _, waits, refused = D.Resets()
  return refused and 0 or D.MAX_RESETS - #waits
end

-- Resets de l'heure, du plus ancien au plus récent : { name, wait } (pour l'infobulle).
function D.ResetList()
  local out, now = {}, ns.now()
  for _, e in ipairs(entries()) do
    local t = resetTime(e)
    if t and t + HOUR > now then out[#out + 1] = { name = e.name, wait = t + HOUR - now } end
  end
  table.sort(out, function(a, b) return a.wait < b.wait end)
  return out
end

-- Boss de raid mort : le raid est verrouillé, il ne se réinitialise plus à la demande.
function D.LockRaid(map)
  local e = lastEntry(map)
  if e then e.saved = true end
end

-- Dernier donjon pas encore réinitialisé (le jeu le fait seul après 30 min dehors).
local function toReset()
  local list = entries()
  for i = #list, 1, -1 do
    local e = list[i]
    if not e.reset and not e.saved and ns.now() - (e.left or ns.now()) < OUTSIDE_MAX then return e end
  end
end

-- Instance en cours (dedans, ou sortie depuis moins de 30 min sans reset) : elle prendra une place au reset.
function D.CurrentEntry() return toReset() end

-- Peut-on réinitialiser les donjons dans le jeu ? Sinon, pourquoi (mêmes règles que le menu du portrait).
function D.CanResetGame()
  if type(_G.ResetInstances) ~= "function" then return false, L"impossible sur ce jeu." end
  if ns.char.inDungeon or ns.Call("IsInInstance") then return false, L"sors d'abord du donjon." end
  if ns.Call("IsInGroup") and not ns.Call("UnitIsGroupLeader", "player") then return false, L"seul le chef du groupe peut le faire." end
  if not toReset() then return false end -- rien à réinitialiser
  return true
end

local function minutes(sec) return math.max(1, math.ceil(sec / 60)) .. " min" end

local function announce(e)
  local _, waits = D.Resets()
  local n = D.MAX_RESETS - #waits
  ns.Print((L"%s réinitialisé : %s%s"):format(ns.ZoneText(e.name), n == 0 and L"plus aucun reset, prochain dans " .. minutes(waits[1])
    or (n > 1 and L"%d resets restants sur %d" or L"%d reset restant sur %d"):format(n, D.MAX_RESETS),
    #waits > 0 and L", tous de retour dans " .. minutes(waits[#waits]) .. "." or "."))
end

-- La place est prise, rendue 1 h après t.
local function markReset(e, t)
  if e.reset then return end
  e.reset, e.resetAt = true, t
  announce(e)
end

-- Comme « Réinitialiser les instances » du menu du portrait. À appeler depuis un clic. Le chrono n'est pas touché.
-- Groupe dissous : le jeu a déjà abandonné l'instance et ne répond rien, ni réussite ni échec (constaté le 21/12/2026).
-- L'instance a servi : sa place compte comme prise.
function D.ResetGame()
  local ok, why = D.CanResetGame()
  if not ok then
    if why then ns.Print(L"donjon pas réinitialisé dans le jeu : " .. why) end
    return false
  end
  local e, t = toReset(), ns.now()
  D.resetFailed = nil
  pcall(_G.ResetInstances)
  if _G.C_Timer then
    _G.C_Timer.After(3, function()
      if e.reset or not e.left then return end -- fait, ou retourné dedans entre-temps
      if D.resetFailed or e.raid then ns.Print(ns.ZoneText(e.name) .. L" n'a pas été réinitialisé par le jeu : quelqu'un est sûrement encore dedans."); return end
      local inst = D.Instance()
      if inst and inst.map == e.map then D.CloseRun() end
      markReset(e, t)
      ns.Fire("GPH_UPDATE")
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

-- « Vous êtes entré dans trop d'instances récemment. » alors qu'on croyait avoir une place :
-- 0 affiché pendant 10 min (ou jusqu'à la prochaine entrée acceptée).
function D.OnRefused(msg)
  local text = _G.TRANSFER_ABORT_TOO_MANY_INSTANCES
  if ns.IsSecret(msg) or type(text) ~= "string" or msg ~= text then return end
  if not lastEntry() then return end
  if D.ResetsLeft() > 0 then ns.char.refused = { t = ns.now() } end
  ns.Fire("GPH_UPDATE")
end

-- Prévient quand une place se libère après avoir été bloqué.
function D.CheckResets()
  if not lastEntry() then return end
  if D.ResetsLeft() == 0 then D.blocked = true
  elseif D.blocked then
    D.blocked = nil
    ns.Print(L"un reset de donjon est de nouveau disponible.")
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
-- Le chrono de l'onglet Donjon démarre au premier combat ou dès l'entrée (option), et s'arrête en sortant.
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
  local used, cost = S.In("dungeon", ns.Supplies.Snapshot, s.runUsed or {})
  return { zone = D.Name(), time = time, bosses = bosses, main = n, total = m, clear = s.clear,
           loot = loot, value = value, money = money, used = used, cost = cost } -- value : butin, coût pas retiré
end

-- L'instance est finie : note le temps du run. Le chrono n'est pas touché.
function D.CloseRun()
  local s, run = ns.Session.In("dungeon", ns.Session.Get), D.CurrentRun()
  if run then
    s.runs = s.runs or {}
    s.runs[#s.runs + 1] = run
    ns.Session.In("dungeon", ns.Session.ClearRunLoot)
    ns.Print((L"run %d terminé : %s, %d boss en %s."):format(#s.runs, ns.ZoneText(run.zone), run.bosses, ns.FormatTime(run.time)))
    if run.value > 0 or run.cost > 0 then ns.Print(("run %d : %s."):format(#s.runs, ns.Supplies.Balance(run.value, run.cost))) end
  end
  s.clear, s.lapStart, s.lapEnd = nil, nil, nil
  local inst = D.Instance()
  if inst then ns.char.lastDungeon = { map = inst.map, name = inst.name, key = inst.key } end
  ns.char.instance, D.spotted, D.found, D.unsure = nil, {}, {}, nil
  ns.Fire("GPH_UPDATE")
end

-- On s'aperçoit après coup que l'instance est neuve : l'ancien run s'arrête à la dernière sortie.
-- Dehors moins de 30 min : le jeu ne l'a pas réinitialisée seul, quelqu'un l'a fait, et ça prend une place.
-- door : seulement une autre aile, pas la preuve d'un reset. at : heure du reset, si on la connaît.
function D.Split(door, at)
  local inst, s = D.Instance(), ns.Session.In("dungeon", ns.Session.Get)
  local same, later = s.created <= inst.back, {} -- un Reset depuis le retour : le run repart déjà de zéro
  for id, k in pairs(inst.killed) do if k.t >= inst.back then later[id] = k end end
  for id in pairs(later) do inst.killed[id] = nil end
  if same then s.lapEnd = inst.outElapsed; D.CloseRun() end
  newInstance(inst.map, inst.name, inst.back)
  local old = lastEntry(inst.map)
  if old and not door then 
    old.left = old.left or inst.back
    D.fresh = { e = old, from = inst.out or inst.back, to = inst.back } -- heure exacte : donnée par l'autre compte
    markReset(old, at or inst.back)
  end
  addEntry(inst.map, inst.name, inst.back, inst.raid)
  ns.char.instance.raid, ns.char.instance.killed = inst.raid, later
  if same then
    s.lapStart = inst.backElapsed or 0
    for _, k in pairs(later) do k.at = math.max(0, k.at + (inst.lapStart or 0) - s.lapStart) end
  end
end

function D.Enter(map, name, raid)
  local S, inst, now = ns.Session, D.Instance(), ns.now()
  trackEnter(map, name, raid)
  D.inside = true
  -- Le farm en extérieur et Métiers se mettent en pause tout seuls.
  for _, m in ipairs({ "farm", "craft" }) do
    S.In(m, function()
      local s = S.Get()
      if s.running then S.Pause(); s.autoPaused = true end
    end)
  end
  ns.char.inDungeon = true
  S.In("dungeon", function()
    local s = S.Get()
    if inst and inst.map == map and now - (inst.leftAt or now) < OUTSIDE_MAX then
      if inst.leftAt and not D.reloading then -- un /reload n'est pas une sortie
        inst.out = inst.leftAt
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
    ns.Supplies.TakePrep(true) -- élixirs bus devant l'entrée
    if s.autoPaused then S.Start() end -- mis en pause par une ancienne version
    if ns.db.dungeonStart == "enter" and D.AutoStart() and not s.running then s.hold = nil; S.Start() end
  end)
  ns.UI.SetView("dungeon")
end

function D.Leave()
  local S, inst = ns.Session, D.Instance()
  D.inside, ns.char.inDungeon = false, nil
  trackLeave()
  if inst then inst.leftAt = inst.leftAt or ns.now() end
  if S.In("dungeon", S.State) == "stopped" then -- rien en cours : retour au farm, ou à Métiers
    local back = S.In("craft", S.Get).autoPaused and "craft" or "farm"
    S.In(back, function() if S.Get().autoPaused then S.Start() end end)
    ns.UI.SetView(back)
    return
  end
  local s = S.In("dungeon", S.Get)
  s.lapEnd = S.In("dungeon", S.Elapsed)
  S.In("dungeon", S.Pause) -- dehors, le chrono s'arrête ; il repart au retour (combat ou entrée)
  s.away, s.pausedAt = true, ns.now()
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

local function room()
  local a, b = ns.Call("GetMinimapZoneText"), ns.Call("GetSubZoneText")
  a, b = not ns.IsSecret(a) and a or "", not ns.IsSecret(b) and b or ""
  return a .. b ~= "" and a .. "/" .. b or nil
end

-- On se reconnecte là où l'on s'est déconnecté. Dans une autre salle : le jeu nous a remis à l'entrée, l'instance est
-- neuve (constaté le 01/01/2027 : le deuxième compte réinitialise, le druide réapparaît dans le donjon, à l'entrée).
-- Le nom de la salle peut arriver un peu après l'écran de chargement : relu pendant 3 secondes.
function D.CheckSeat()
  local seat, now = D.seat, room()
  if now or ns.now() > seat.to then D.seat = nil end
  local inst = D.Instance()
  if now and now ~= seat.room and inst and inst.back then D.Split() end
end

-- Connexion (pas un /reload). Dedans : même salle qu'à la déconnexion ? Dehors, déconnecté dedans il y a moins de 30 min :
-- quelqu'un du groupe a réinitialisé pendant l'absence et le jeu n'en dit rien : run fini, place prise.
-- Un raid verrouillé ne se réinitialise pas ; mort dehors en fantôme : on ne peut pas savoir.
function D.OnLogin()
  local e, inside, inst = lastEntry(), ns.char.inDungeon, D.Instance()
  local seat = inside and inst and inst.room
  D.Check()
  D.AskResets(true)
  if D.inside and seat and D.Instance() == inst then D.seat = { room = seat, to = ns.now() + 3 }; D.Sync() end
  if not inside or ns.char.inDungeon or not e or e.reset or e.saved then return end
  if not e.left or ns.now() - e.left >= OUTSIDE_MAX then return end
  if D.Instance() and inst.map == e.map then D.CloseRun() end
  D.fresh = { e = e, from = e.left, to = ns.now() }
  markReset(e, ns.now())
  ns.Fire("GPH_UPDATE")
end

-- Dehors depuis trop longtemps : le run est fini.
function D.CheckTimeout()
  local inst = D.Instance()
  if inst and not ns.char.inDungeon and inst.leftAt and ns.now() - inst.leftAt >= OUTSIDE_MAX then
    D.CloseRun()
  end
end

-- Le message du jeu « text » est-il « fmt » avec ce nom de donjon ?
local function says(text, fmt, name)
  fmt = lower(fmt)
  local a, b = (fmt or ""):find("%%%d?%$?s")
  return a ~= nil and text == fmt:sub(1, a - 1) .. (lower(name) or "") .. fmt:sub(b + 1)
end

-- Le nom du donjon dans « Zul'Farrak a été réinitialisé. », nil si c'est un autre message.
local function resetName(msg)
  local fmt = _G.INSTANCE_RESET_SUCCESS or "%s has been reset."
  local a, b = fmt:find("%%%d?%$?s")
  if not a then return end
  local before, after = fmt:sub(1, a - 1), fmt:sub(b + 1)
  local name = msg:sub(#before + 1, #msg - #after)
  return name ~= "" and msg == before .. name .. after and name or nil
end

local PREFIX = "GFTRESET"
local function send(msg)
  local C = _G.C_ChatInfo
  if not C or not C.SendAddonMessage or not ns.Call("IsInGroup") then return end
  pcall(C.SendAddonMessage, PREFIX, msg, ns.Call("IsInRaid") and "RAID" or "PARTY")
end

-- Reset fait pour le groupe par un personnage qui n'est pas entré dans ce donjon (deuxième compte, chef resté dehors) :
-- aucune instance connue à marquer, le reset compte quand même.
local function addReset(name)
  if ns.Call("IsInGroup") and not ns.Call("UnitIsGroupLeader", "player") then return end
  local now = ns.now()
  local e = { name = name, t = now, left = now, mine = true } -- mine : reset vu par ce personnage
  table.insert(entries(), e)
  markReset(e, now)
  send("R|0|" .. name)
end

-- « Zul'Farrak a été réinitialisé. », ou le refus : joueurs encore dedans, hors ligne, en train d'entrer.
local FAILED = { "INSTANCE_RESET_FAILED", "INSTANCE_RESET_FAILED_OFFLINE", "INSTANCE_RESET_FAILED_ZONING" }
function D.OnSystemMessage(msg)
  local inst, text = D.Instance(), lower(msg)
  if not text or D.inside then return end
  local function is(name) return says(text, _G.INSTANCE_RESET_SUCCESS or "%s has been reset.", name) end
  local current = toReset()
  if current then
    for _, key in ipairs(FAILED) do
      if says(text, _G[key], current.name) then D.resetFailed = true; return end
    end
  end
  if inst and is(inst.name) then
    D.CloseRun()
  end
  local list, known = entries(), false
  for i = #list, 1, -1 do
    local e = list[i]
    if is(e.name) and not (e.reset and ns.now() - (resetTime(e) or 0) > 10) then -- moins de 10 s : le même reset
      markReset(e, ns.now())
      known, e.mine = true, true
      send("R|0|" .. e.name)
      break
    end
  end
  local name = not known and resetName(msg)
  if name then addReset(name) end
  ns.Fire("GPH_UPDATE")
end

--------------------------------------------------------------------------------
-- Entre GFT du même groupe : celui qui réinitialise l'annonce (« R|0|donjon »), car le jeu ne le dit qu'à lui. Après un
-- écran de chargement (connexion, entrée, sortie), on demande les resets manqués (« Q ») ; celui qui en a fait répond
-- « R|secondes écoulées|donjon ». Messages d'addon, invisibles dans le chat.
--------------------------------------------------------------------------------
-- Dès la connexion. Le groupe n'est pas toujours connu tout de suite : redemandé jusqu'à la réponse, 10 secondes au plus.
function D.AskResets(login)
  local e = lastEntry()
  if not e or ns.now() - (e.left or ns.now()) >= OUTSIDE_MAX then return end
  D.answered, D.askEnd = nil, ns.now() + 12
  send("Q")
  if not _G.C_Timer then return end
  for _, sec in ipairs(login and { 0.5, 1, 2, 4, 7, 10 } or { 1, 5 }) do _G.C_Timer.After(sec, function() if not D.answered then send("Q") end end) end
end

-- Ce joueur était-il dans mon groupe pendant ce run ? « Prénom-Nom » ou « Prénom-Royaume » : le début suffit.
local function wasWith(e, sender)
  if not e.with or type(sender) ~= "string" or ns.IsSecret(sender) then return true end
  return e.with[sender] or e.with[sender:match("^[^%-%s]+") or ""] or false
end

function D.OnAddonMessage(prefix, msg, channel, sender)
  if channel ~= "PARTY" and channel ~= "RAID" then return end -- le groupe seulement
  if ns.IsSecret(prefix) or ns.IsSecret(msg) or prefix ~= PREFIX then return end
  local now = ns.now()
  if msg == "Q" then
    for _, e in ipairs(entries()) do
      if e.mine and e.resetAt and now - e.resetAt < OUTSIDE_MAX then send(("R|%d|%s"):format(now - e.resetAt, e.name)) end
    end
    return
  end
  local sec, name = msg:match("^R|(%d+)|(.+)$")
  sec = tonumber(sec)
  if not sec or sec > 2 and (not D.askEnd or now > D.askEnd) then return end -- annonce du moment, ou réponse à ma question
  local at, inst, fresh, mine = now - sec, D.Instance(), D.fresh, nil
  for _, e in ipairs(entries()) do if lower(e.name) == lower(name) then mine = e end end
  -- Le reset d'un inconnu invité après le run ne me concerne pas.
  if not mine then return end
  if fresh and wasWith(fresh.e, sender) and lower(name) == lower(fresh.e.name) and at >= fresh.from - 2 and at <= fresh.to + 2 then -- déjà vu : l'heure exacte
    fresh.e.resetAt, D.answered = at, true
    ns.Fire("GPH_UPDATE")
    return
  end
  if not wasWith(mine, sender) then return end
  if not D.inside then -- sorti à pied, le donjon est réinitialisé derrière moi
    if mine.reset or mine.saved or mine.mine or not mine.left or at < mine.left - 2 or now - mine.left >= OUTSIDE_MAX then return end
    D.answered = true
    if inst and inst.map == mine.map then D.CloseRun() end
    markReset(mine, at)
    ns.Fire("GPH_UPDATE")
    return
  end
  if not inst or not inst.back or not inst.out or lower(name) ~= lower(inst.name) then return end
  if at >= inst.out - 2 and at <= inst.back + 2 then D.answered = true; D.Split(nil, at) end -- réinitialisé entre la sortie et le retour
end

-- Le chrono part au premier combat (l'attente du groupe à l'entrée ne compte pas, sauf option), et repart s'il était en pause
-- ou annulé : en donjon, un combat lance toujours le chrono.
-- Le chrono Donjon démarre-t-il seul ? (option « Manuel » : seulement avec Démarrer)
function D.AutoStart() return ns.db.autoStart and ns.db.dungeonStart ~= "manual" end

function D.OnCombat()
  if not ns.char.inDungeon then D.Check() end -- entrée pas encore vue
  if not ns.char.inDungeon or not D.AutoStart() then return end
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
  if not ns.char.inDungeon or not D.AutoStart() then return end
  if not ns.Session.In("dungeon", ns.Session.Get).running and groupFighting() then D.OnCombat() end
end

function D.Init()
  -- Jusqu'à la 2.0.4, une instance trouvée neuve moins de 30 min après la sortie n'était pas comptée comme un reset.
  local list = entries()
  for i, e in ipairs(list) do
    local n = list[i + 1]
    if e.reset and e.manual == false and not e.resetAt and n and n.map == e.map and n.t == e.left then e.resetAt = e.left end
  end
  if _G.C_ChatInfo and _G.C_ChatInfo.RegisterAddonMessagePrefix then pcall(_G.C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
  ns.On("CHAT_MSG_ADDON", function(_, prefix, msg, channel, sender) D.OnAddonMessage(prefix, msg, channel, sender) end)
  ns.On("PLAYER_ENTERING_WORLD", function(_, login, reload)
    D.reloading = reload == true
    if login == true then D.OnLogin() else D.Check(); D.AskResets() end
    D.reloading = nil
  end)
  for _, e in ipairs({ "PLAYER_ALIVE", "PLAYER_UNGHOST", "ZONE_CHANGED_NEW_AREA" }) do
    ns.On(e, function() D.Check() end)
  end
  ns.On("PLAYER_LOGOUT", function()
    local inst = D.Instance()
    if inst and ns.char.inDungeon then
      inst.leftAt, inst.room = ns.now(), D.inside and room() or nil
      trackLeave()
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
