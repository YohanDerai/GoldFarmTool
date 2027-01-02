-- Commands.lua : commandes /gft
local _, ns = ...
local L = ns.L
local C = ns.Module("Commands")

local HELP = {
  "/gft  - affiche / cache la fenêtre",
  "/gft start | pause | reset  - chrono (reset = enregistre la session dans l'historique)",
  "/gft annuler  - remet à zéro sans enregistrer ; dehors le chrono attend « Démarrer », en donjon il repart au combat",
  "/gft farming | donjon | metiers  - choisit l'onglet du haut (automatique en entrant dans un donjon)",
  "/gft stats  - résumé dans le chat",
  "/gft historique  - 10 dernières sessions (et le record)",
  "/gft prix auto | hv | vendeur  - source des prix des objets",
  "/gft scan  - relève les prix de l'HV (hôtel des ventes ouvert)   /gft scan auto  - à chaque ouverture (on/off)",
  "/gft objectif <minutes>  - durée d'un run (alerte à la fin), 0 = off",
  "/gft cible <po>  - objectif d'or de la session (barre + temps estimé), 0 = off",
  "/gft gris  - vente auto des objets gris chez le marchand (on/off)",
  "/gft sacs <n>  - alerte quand il reste n places (0 = off)",
  "/gft mini | normal | grand  - taille de la fenêtre (ou tirer ses bords à la souris)",
  "/gft recolte  - résumé par activité (pêche, plantes, filons, malles...)",
  "/gft options  - options (aussi : clic droit sur la fenêtre)",
  "/gft theme moderne | heure | region | obsidienne | classique | classe | faction | murloc | gobelin | fleau  - apparence   /gft tuto  - revoir le tutoriel",
  "/gft fond <0-100> | noir | transparent  - opacité du fond",
  "/gft remous <minutes>  - minuteur des remous élémentaires sur la minicarte (0 = off)",
  "/gft butin  - affiche / cache la liste des objets ramassés",
  "/gft auto  - démarrage auto du chrono au 1er kill (on/off)",
  "/gft son  - son des alertes (on/off)",
  "/gft fil  - fil de butin à l'écran (on/off)   /gft fil jeu  - masquer le butin du jeu (on/off)   /gft placer  - déplacer le fil et les chronos",
  "/gft chrono combat | recolte  - chrono de combat / de récolte à l'écran (on/off)",
  "/gft minicarte  - bouton de la minicarte (on/off)",
  "/gft lock  - verrouille la fenêtre   /gft echelle <0.5-2>",
  "/gft etat  - état du chrono et du donjon (à copier si quelque chose ne marche pas)",
  "/gft debug  - comment les kills sont détectés",
}

local function onOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end

-- /gft etat : tout ce qu'il faut pour comprendre un chrono qui ne démarre pas, sur quelques lignes.
local STATES = { running = "en marche", paused = "en pause", stopped = "arrêté" }
function C.PrintState()
  local S, D = ns.Session, ns.Dungeon
  local isIn, kind = ns.Call("IsInInstance")
  local info = { ns.Call("GetInstanceInfo") }
  local room = ns.Call("GetMinimapZoneText")
  ns.Print((L"version %s | jeu : %s (%s, n° %s) | salle : %s"):format(ns.VERSION,
    isIn and tostring(info[1] or "?") or L"dehors", tostring(kind), tostring(info[8]), tostring(room or "?")))
  local inst = D.Instance()
  ns.Print((L"addon : %s | donjon : %s | aile : %s"):format(ns.char.inDungeon and L"en donjon" or L"dehors",
    inst and tostring(ns.ZoneText(inst.name)) or L"aucun", inst and tostring(inst.key or L"inconnue") or "-"))
  local names = { farm = "Farming", dungeon = L"Donjon", craft = L"Métiers" }
  for _, mode in ipairs(S.MODES) do
    local s = S.In(mode, S.Get)
    ns.Print((L"chrono %s : %s%s | %s"):format(names[mode], L(STATES[S.In(mode, S.State)]),
      s.hold and L" (bloqué par Annuler)" or "", ns.FormatTime(S.In(mode, S.Elapsed))))
  end
  ns.Print((L"démarrage auto : %s | en combat : %s"):format(onOff(ns.db.autoStart), onOff(ns.Call("UnitAffectingCombat", "player"))))
end

function C.PrintStats()
  local st = ns.Session.Stats()
  local M = ns.FormatMoney
  if ns.Session.Mode() == "craft" then
    local c = ns.Craft.Totals()
    ns.Print((L"%s | %d commissions | échanges %s + courrier %s + ventes HV %s = %s | %s/h"):format(ns.FormatTime(st.elapsed), c.n,
      M(c.trade, true), M(c.mail, true), M(c.sale, true), M(st.total, true), st.gph and M(st.gph, true) or "-"))
    return
  end
  ns.Print((L"%s | or %s + objets %s = %s | %s/h | %d kills (%s/h) | %s/kill"):format(
    ns.FormatTime(st.elapsed), M(st.money, true), M(st.items, true), M(st.total, true),
    st.gph and M(st.gph, true) or "-", st.kills, st.kph and ("%.0f"):format(st.kph) or "-",
    st.perKill and M(st.perKill, true) or "-"))
  if st.cost > 0 then ns.Print((L"consommables utilisés : %s, déjà retirés du total."):format(M(st.cost, true))) end
  if st.trade ~= 0 then ns.Print((L"or reçu moins or donné en échange : %s, compté dans le total."):format(M(st.trade, true))) end
  local items = ns.Session.ItemList()
  for i = 1, math.min(3, #items) do
    local it = items[i]
    ns.Print((L"  top %d : %s x%d = %s"):format(i, it.entry.link or it.entry.name or "?", it.entry.qty, M(it.value, true)))
  end
end

function C.PrintHistory()
  local h = ns.char.history or {}
  if #h == 0 then ns.Print(L"aucune session enregistrée (/gft reset en fin de run)."); return end
  for i = 1, math.min(10, #h) do
    local e = h[i]
    local ok, d = pcall(_G.date or os.date, L"%d/%m %H:%M", e.date)
    ns.Print((L"%s %s : %s en %s -> %s/h, %d kills"):format(ok and d or "?", ns.ZoneText(e.zone or "?"),
      ns.FormatMoney(e.total, true), ns.FormatTime(e.duration), ns.FormatMoney(e.gph or 0, true), e.kills or 0))
  end
  local best = ns.Session.Best()
  if best then ns.Print((L"record (run de 10 min ou plus) : %s/h à %s"):format(ns.FormatMoney(best.gph, true), ns.ZoneText(best.zone or "?"))) end
end

-- Session visée par les commandes : Métiers si son onglet est affiché, sinon celle qui enregistre.
local function target() return ns.UI.View() == "craft" and not ns.char.inDungeon and "craft" or ns.Session.Mode() end

function C.Handle(input)
  local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  local S, db = ns.Session, ns.db
  if cmd == "" or cmd == "show" or cmd == "toggle" then
    ns.UI.Toggle()
  elseif cmd == "start" or cmd == "go" then
    S.StartOnly(target()); ns.Print(L"chrono démarré.")
  elseif cmd == "pause" or cmd == "stop" then
    S.In(target(), S.Pause); ns.Print(L"chrono en pause (kills et butin ne sont plus comptés).")
  elseif cmd == "reset" then
    ns.UI.DoReset(target()); ns.Print(L"nouvelle session.")
  elseif cmd == "annuler" or cmd == "cancel" then
    ns.UI.ConfirmCancel(target())
  elseif cmd == "farming" or cmd == "farm" then
    ns.UI.Show(); ns.UI.SetView("farm")
  elseif cmd == "donjon" or cmd == "dungeon" then
    ns.UI.Show(); ns.UI.SetView("dungeon")
  elseif cmd == "metiers" or cmd == "métiers" or cmd == "crafting" then
    ns.UI.Show(); ns.UI.SetView("craft")
  elseif cmd == "etat" or cmd == "état" or cmd == "state" then
    C.PrintState()
  elseif cmd == "stats" then
    S.In(target(), C.PrintStats)
  elseif cmd == "historique" or cmd == "history" or cmd == "record" then
    C.PrintHistory()
  elseif cmd == "prix" or cmd == "price" then
    local map = { auto = "auto", hv = "ah", ah = "ah", vendeur = "vendor", vendor = "vendor" }
    if map[arg] then ns.Prices.SetMode(map[arg]); if ns.UI.MarkChoices then ns.UI.MarkChoices() end end
    ns.Print(L"prix : " .. ns.Prices.ModeText() .. ".")
  elseif cmd == "objectif" or cmd == "goal" then
    local n = tonumber(arg)
    if n and n >= 0 then db.goalMinutes = math.floor(n); S.Get().goalAlerted = false end
    ns.Print((L"objectif de run : %s."):format(db.goalMinutes > 0 and (db.goalMinutes .. " min") or "off"))
  elseif cmd == "cible" or cmd == "target" then
    local n = tonumber(arg)
    if n and n >= 0 then ns.UI.SetGoldGoal(n) end
    ns.Print((L"objectif d'or : %s."):format(db.goldGoal > 0 and ns.FormatMoney(db.goldGoal * 10000) or "off"))
  elseif cmd == "gris" or cmd == "junk" then
    ns.UI.SetSellJunk(not db.sellJunk)
    ns.Print(L"vente auto des objets gris : " .. onOff(db.sellJunk) .. ns.Junk.OwnerText())
  elseif cmd == "sacs" or cmd == "bags" then
    local n = tonumber(arg)
    if n and n >= 0 then db.bagAlert = math.floor(n); ns.Alerts.bagWarned = false end
    ns.Print((L"alerte sacs : %s."):format(db.bagAlert > 0 and (L"à " .. db.bagAlert .. L" place(s)") or "off"))
  elseif cmd == "remous" or cmd == "pools" then
    local n = tonumber(arg)
    if n and n >= 0 then db.poolMinutes = math.floor(n); ns.Pools.Refresh() end
    ns.Print((L"minuteur des remous : %s. %s."):format(db.poolMinutes > 0 and (db.poolMinutes .. " min") or "off", ns.Pools.DelayText()))
  elseif cmd == "butin" or cmd == "loot" then
    ns.UI.SetShowLoot(ns.db.showLoot == false)
    ns.Print(L"liste des objets ramassés : " .. onOff(ns.db.showLoot))
  elseif cmd == "mini" or cmd == "normal" or cmd == "grand" or cmd == "large" then
    ns.UI.SetSize(cmd == "large" and "grand" or cmd)
    ns.Print(L"taille de la fenêtre : " .. cmd)
  elseif cmd == "recolte" or cmd == "récolte" or cmd == "gather" then
    for _, c in ipairs(ns.Session.CatList()) do
      ns.Print((L"%s : %d, %s (%s par %s)"):format(L(c.def.label), c.n, ns.FormatMoney(c.total, true),
        c.per and ns.FormatMoney(c.per, true) or "-", c.key == "mobs" and "kill" or L(c.def.action)))
    end
  elseif cmd == "options" or cmd == "option" then
    ns.UI.ToggleOptions()
  elseif cmd == "theme" or cmd == "thème" then
    local map = { moderne = "modern", modern = "modern", heure = "aurora", time = "aurora", aurore = "aurora", aurora = "aurora",
      region = "zone", ["région"] = "zone", zone = "zone", ambiance = "zone", ambience = "zone",
      obsidienne = "holo", obsidian = "holo", classique = "classic", classic = "classic", holo = "holo", classe = "class", class = "class",
      faction = "faction", murloc = "murloc", gobelin = "goblin", goblin = "goblin", ["fléau"] = "scourge", fleau = "scourge", scourge = "scourge" }
    if map[arg] then ns.UI.SetTheme(map[arg]) end
    ns.Print(L"thème : " .. L(ns.Theme.NAMES[db.theme]))
  elseif cmd == "tuto" or cmd == "tutorial" then
    ns.UI.StartTour()
  elseif cmd == "fond" or cmd == "bg" then
    local v = (arg == "noir" or arg == "black") and 100 or arg == "transparent" and 0 or tonumber(arg)
    if v then ns.UI.SetBgAlpha(v / 100) end
    ns.Print((L"fond : %d %%"):format(math.floor(ns.UI.BgAlpha() * 100 + 0.5)))
  elseif cmd == "scan" then
    if arg == "auto" then
      db.autoScan = not db.autoScan
      ns.Print(L"lecture des prix à l'ouverture de l'HV : " .. onOff(db.autoScan))
    else
      local why = ns.Prices.Scan()
      if why then ns.Print(why) end
    end
  elseif cmd == "auto" then
    db.autoStart = not db.autoStart
    ns.Print(L"démarrage automatique : " .. onOff(db.autoStart))
  elseif cmd == "son" or cmd == "sound" then
    db.sound = not db.sound
    ns.Print(L"son des alertes : " .. onOff(db.sound))
  elseif cmd == "fil" or cmd == "feed" then
    if arg == "jeu" or arg == "game" then
      db.hideToasts = db.hideToasts == false
      ns.Print(L"butin du jeu masqué : " .. onOff(db.hideToasts))
    else
      db.feed = not db.feed
      ns.Print(L"fil de butin : " .. onOff(db.feed))
    end
  elseif cmd == "placer" or cmd == "move" then
    ns.Hud.SetEditing(not ns.Hud.editing)
  elseif cmd == "chrono" or cmd == "timer" then
    local key = (arg == "combat") and "combatTimer" or (arg == "recolte" or arg == "récolte" or arg == "gather") and "gatherTimer"
    if key then
      db[key] = not db[key]
      ns.Print((key == "combatTimer" and L"chrono de combat : " or L"chrono de récolte : ") .. onOff(db[key]))
    else
      ns.Print(L"/gft chrono combat | recolte")
    end
  elseif cmd == "minicarte" or cmd == "minimap" then
    ns.Hud.SetMinimap(db.minimap == false)
    ns.Print(L"bouton de la minicarte : " .. onOff(db.minimap))
  elseif cmd == "lock" then
    db.locked = not db.locked
    ns.Print(L"fenêtre verrouillée : " .. onOff(db.locked))
  elseif cmd == "echelle" or cmd == "scale" then
    local n = tonumber(arg)
    if n and n >= 0.5 and n <= 2 then
      ns.UI.SetScale(n)
    end
    ns.Print(L"échelle : " .. tostring(db.scale))
  elseif cmd == "journal" then
    if arg == "on" or arg == "off" or arg == "auto" then db.combatLog = arg end
    ns.Print(L"journal de combat : " .. db.combatLog .. L" (actif : " .. onOff(ns.Kills.combatLogActive)
      .. L") - effet après /reload")
  elseif cmd == "debug" then
    local K = ns.Kills
    ns.Print((L"kills détectés par : unités %d, XP %d, butin %d, journal %d"):format(
      K.sources.unit, K.sources.xp, K.sources.loot, K.sources.cleu))
    ns.Print(L"journal de combat : " .. onOff(K.combatLogActive) .. (K.IsForever() and L" (Forever : bloqué)" or ""))
    ns.Print(L"Auctionator (facultatif) : " .. onOff(ns.Prices.HasAuctionator())
      .. " (" .. L"Prix de l'HV" .. " " .. (ns.Prices.Source() == "gft" and "GFT" or "Auctionator") .. ")" .. L" | prix : " .. ns.Prices.ModeText())
    local i = ns.Loot.lastInfo
    if i then
      ns.Print((L"dernier butin : %s | pêche %s | sources %s | sort %s | %d emplacement(s)"):format(
        i.cat, i.fishing and L"oui" or L"non", L(i.kinds), L(i.spell), i.slots))
      if i.fishing then
        ns.Print((L"remous élémentaire : %s | objet pêché %s | position %s"):format(
          i.pool and L"oui" or L"non", tostring(i.object or L"inconnu"), ns.Pools.Position() and L"lue" or L"illisible"))
      end
    else
      ns.Print(L"dernier butin : aucune fenêtre de butin vue depuis le /reload")
    end
    local tr = ns.char.lastTrade
    if tr then
      ns.Print((L"dernier échange : %s | reçu %d objet(s), donné %d | %s"):format(tostring(tr.who or "?"), tr.got, tr.gave, tr.why or L"compté"))
    end
    local parts = {}
    for _, c in ipairs(ns.Session.CatList()) do parts[#parts + 1] = L(c.def.label) .. " " .. c.n end
    local keys = ns.Dungeon.Keys()
    ns.Print((L"donjon : %s | boss lus pour : %s"):format(ns.char.inDungeon and (ns.ZoneText(ns.Dungeon.Name()) or "?") or L"non",
      #keys > 0 and table.concat(keys, ", ") or L"aucun"))
    ns.Print(L"activités : " .. (#parts > 0 and table.concat(parts, ", ") or L"aucune"))
  else
    ns.Print(L"commandes :")
    for _, l in ipairs(HELP) do ns.Print(L(l)) end
  end
  if ns.UI.Refresh then ns.UI.Refresh() end
end

function C.Init()
  _G.SLASH_GOLDFARMTOOL1, _G.SLASH_GOLDFARMTOOL2 = "/gft", "/goldfarm"
  _G.SlashCmdList = _G.SlashCmdList or {}
  _G.SlashCmdList.GOLDFARMTOOL = C.Handle
end
