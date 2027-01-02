-- Trade.lua : échanges avec les membres du groupe pendant une session, et partage du butin.
-- Reçu : ajouté à la session. Donné : retiré, seulement si l'objet vient du farm (une potion donnée au soigneur ne
-- compte pas). Le partage est à parts égales entre toi et ceux qui farment avec toi ; chacun paie ses consommables.
-- Celui qui te paie en or sans te passer de butin (PL, objet du boss) est un client : pourboire compté, aucune part.
--
-- Total à partager = ce que tu as (or + butin) + ce que tu as déjà donné.   Part = total / nombre de joueurs.
-- Reste à donner à X = part - ce que X a déjà reçu de toi.
local _, ns = ...
local L = ns.L
local Tr = ns.Module("Trade")

Tr.KEEP = 3600      -- secondes : échange compté jusqu'à 1 h après la pause ou la sortie, et après la fin du groupe
local SLOTS = 6     -- la 7e case (« ne sera pas échangé ») ne compte pas
local LATE = 5      -- secondes : la ligne « Échange terminé » du jeu peut arriver après la fermeture

Tr.open, Tr.last = nil, nil -- échange ouvert, dernier échange fermé

--------------------------------------------------------------------------------
-- Membres du groupe, présents ou partis il y a peu
--------------------------------------------------------------------------------
Tr.members = {}
function Tr.OnRoster()
  local now = ns.now()
  local mates = ns.char.mates or {}
  ns.char.mates = mates
  for name in pairs(Tr.members) do mates[name] = now end
  Tr.members = {}
  local raid = ns.Call("IsInRaid")
  for i = 1, raid and 40 or 4 do
    local name = ns.Call("UnitName", (raid and "raid" or "party") .. i)
    if type(name) == "string" then Tr.members[name] = true; mates[name] = now end
  end
  for name, t in pairs(mates) do if now - t > Tr.KEEP then mates[name] = nil end end
end

local function isMate(name)
  if ns.Call("UnitInParty", "NPC") or ns.Call("UnitInRaid", "NPC") then return true end
  local t = name and (ns.char.mates or {})[name]
  return name ~= nil and (Tr.members[name] or t ~= nil and ns.now() - t <= Tr.KEEP) or false
end

--------------------------------------------------------------------------------
-- Lecture de la fenêtre d'échange (« NPC » : le joueur en face)
--------------------------------------------------------------------------------
local function side(kind)
  local list = {}
  for slot = 1, SLOTS do
    local name, _, n = ns.Call("GetTrade" .. kind .. "ItemInfo", slot)
    local link = ns.Call("GetTrade" .. kind .. "ItemLink", slot)
    local id = ns.ItemIdFromLink(link)
    if id then list[#list + 1] = { id = id, link = link, n = math.max(1, tonumber(n) or 1) }
    elseif name then list.unread = true end
  end
  return list
end

local function read(t)
  t.got, t.gave = side("Target"), side("Player")
  t.gotMoney = tonumber(ns.Call("GetTargetTradeMoney")) or 0
  t.gaveMoney = tonumber(ns.Call("GetPlayerTradeMoney")) or 0
  local name = ns.Call("UnitName", "NPC")
  if type(name) == "string" then t.who = name end
  t.mate = t.mate or isMate(t.who)
end

local function isEmpty(t) return #t.got + #t.gave == 0 and t.gotMoney + t.gaveMoney == 0 end

function Tr.OnShow()
  Tr.open = { mine = 0, theirs = 0 }
  read(Tr.open)
end

-- Contenu modifié. Une fois accepté par l'un des deux, il est figé : la fenêtre se vide avant de se fermer.
-- Un vrai changement annule les acceptations, et OnAccept relit tout.
function Tr.OnChange()
  local t = Tr.open
  if t and t.mine ~= 1 and t.theirs ~= 1 then read(t) end
end

function Tr.OnAccept(mine, theirs)
  local t = Tr.open
  if not t then return end
  t.mine, t.theirs = tonumber(mine) or 0, tonumber(theirs) or 0
  local now = {}
  read(now)
  if isEmpty(now) and not isEmpty(t) and (t.mine == 1 or t.theirs == 1) then return end -- déjà vidée
  t.got, t.gave, t.gotMoney, t.gaveMoney = now.got, now.gave, now.gotMoney, now.gaveMoney
  t.who, t.mate = now.who or t.who, now.mate or t.mate
end

local function finish(t)
  if t.done or t.failed then return end
  t.done = true
  Tr.Commit(t)
end

function Tr.OnClosed()
  local t = Tr.open
  if not t then return end
  Tr.open, Tr.last = nil, t
  t.closedAt = ns.now()
  if t.complete then finish(t); return end
  -- Les deux avaient accepté : l'échange a eu lieu, sauf si le jeu dit le contraire dans la seconde.
  if t.mine == 1 and t.theirs == 1 and _G.C_Timer then _G.C_Timer.After(1.5, function() finish(t) end) end
end

-- « Échange terminé. », ou la raison de l'échec.
local FAILS = { "ERR_TRADE_CANCELLED", "ERR_TRADE_BAG_FULL", "ERR_TRADE_TARGET_BAG_FULL", "ERR_TRADE_TOO_FAR", "ERR_TRADE_TARGET_DEAD",
  "ERR_TRADE_MAX_COUNT_EXCEEDED", "ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED", "ERR_TRADE_BOUND_ITEM", "ERR_TRADE_QUEST_ITEM" }
function Tr.OnMessage(a, b)
  local msg = type(b) == "string" and b or a
  if ns.IsSecret(msg) or type(msg) ~= "string" then return end
  local open, last = Tr.open, Tr.last
  if last and (last.done or ns.now() - last.closedAt > LATE) then last = nil end
  local t = open and (open.mine == 1 or open.theirs == 1 or not last) and open or last
  if not t then return end
  if msg == _G.ERR_TRADE_COMPLETE then
    t.complete = true
    if t.closedAt then finish(t) end
    return
  end
  for _, key in ipairs(FAILS) do if msg == _G[key] then t.failed = true end end
end

--------------------------------------------------------------------------------
-- Compte
--------------------------------------------------------------------------------
-- Ajoute (sign 1) ou retire (sign -1) un échange du butin de la session.
local function apply(s, tr, sign)
  for _, r in ipairs(tr.got) do
    local e = s.items[r.id]
    if not e then
      e = { id = r.id, link = r.link, qty = 0, times = 0, name = r.link and r.link:match("%[(.-)%]") }
      s.items[r.id] = e
    end
    e.qty = math.max(0, e.qty + sign * r.n)
    ns.Prices.Refresh(e)
  end
  for _, r in ipairs(tr.gave) do
    local e = s.items[r.id]
    if e then e.given = math.max(0, (e.given or 0) + sign * r.n) end
  end
  for _, r in ipairs(tr.got) do
    local e = s.items[r.id]
    if e and e.qty == 0 and (e.given or 0) == 0 then s.items[r.id] = nil end
  end
end

-- Regroupe les piles d'un même objet.
function Tr.Merge(list)
  local out, by = {}, {}
  for _, r in ipairs(list) do
    if by[r.id] then by[r.id].n = by[r.id].n + r.n
    else by[r.id] = { id = r.id, link = r.link, n = r.n }; out[#out + 1] = by[r.id] end
  end
  return out
end

-- Eau et nourriture de mage : un consommable qui ne se vend nulle part n'est pas du butin.
local function isLoot(r)
  local e = { id = r.id, link = r.link }
  ns.Prices.Refresh(e)
  if ns.Prices.UnitValue(e) > 0 then return true end
  local C = _G.C_Item or {}
  return select(6, ns.Call(C.GetItemInfoInstant or _G.GetItemInfoInstant, r.id)) ~= 0
end

-- Session qui reçoit l'échange : en cours, ou arrêtée depuis moins d'une heure (partage à la sortie).
local function session()
  local S = ns.Session
  local s = S.Get()
  if S.State() == "stopped" then return nil end
  if s.running or ns.char.inDungeon or s.pausedAt and ns.now() - s.pausedAt <= Tr.KEEP then return s end
end

function Tr.Commit(t)
  if ns.Craft.Takes(t) then return end -- commission payée : onglet Métiers
  local s = session()
  local why = not t.mate and L"pas dans ton groupe" or not s and L"aucune session en cours" or nil
  local tr
  if not why then
    tr = { who = t.who or "?", t = ns.now(), got = {}, gave = {}, gotMoney = t.gotMoney, gaveMoney = t.gaveMoney }
    for _, r in ipairs(Tr.Merge(t.got)) do if isLoot(r) then tr.got[#tr.got + 1] = r end end
    apply(s, tr, 1) -- reçu d'abord : on peut rendre un objet dans le même échange
    for _, r in ipairs(Tr.Merge(t.gave)) do
      local e = s.items[r.id]
      r.n = e and math.min(r.n, ns.Session.Kept(e)) or 0
      if r.n > 0 then e.given = (e.given or 0) + r.n; tr.gave[#tr.gave + 1] = r end
    end
    if isEmpty(tr) then why = L"rien qui vienne du farm" end
  end
  ns.char.lastTrade = { who = t.who, t = ns.now(), got = #t.got, gave = #t.gave, why = why } -- pour /gft debug
  if why then return end
  s.trades = s.trades or {}
  s.trades[#s.trades + 1] = tr
  local M = function(c) return ns.FormatMoney(c, true) end
  ns.Print((L"échange avec %s compté : reçu %s, donné %s."):format(tr.who, M(Tr.Value(s, tr.got) + tr.gotMoney), M(Tr.Value(s, tr.gave) + tr.gaveMoney)))
  if t.got.unread or t.gave.unread then ns.Print(L"un objet de l'échange n'a pas pu être lu : il n'est pas compté.") end
  local _, partners, clients = Tr.Share()
  for _, p in ipairs(clients) do
    if p.who == tr.who and tr.gotMoney > 0 then ns.Print((L"%s te paie en or : pourboire, pas de partage."):format(p.who)) end
  end
  for _, p in ipairs(partners) do
    if p.who == tr.who and p.due > 0 then ns.Print((L"partage à parts égales : reste %s à donner à %s."):format(M(p.due), p.who)) end
  end
  ns.Fire("GPH_UPDATE")
end

-- Croix d'un échange : ne plus le compter, ou le compter de nouveau.
function Tr.Toggle(tr)
  apply(ns.Session.Get(), tr, tr.off and 1 or -1)
  tr.off = not tr.off or nil
  ns.Fire("GPH_UPDATE")
end

-- Reste payé autrement que par un échange (courrier...) : noté comme de l'or donné.
function Tr.MarkPaid(who, copper)
  local s = ns.Session.Get()
  copper = math.floor(copper + 0.5)
  if not s.trades or copper <= 0 then return end
  s.trades[#s.trades + 1] = { who = who, t = ns.now(), got = {}, gave = {}, gotMoney = 0, gaveMoney = copper, manual = true }
  ns.Fire("GPH_UPDATE")
end

-- Valeur d'une liste d'objets échangés, aux prix du butin.
function Tr.Value(s, list)
  local v = 0
  for _, r in ipairs(list) do
    local e = s.items[r.id]
    if e then v = v + ns.Prices.UnitValue(e) * r.n end
  end
  return v
end

-- Or reçu moins or donné.
function Tr.Gold(s)
  local n = 0
  for _, tr in ipairs(s.trades or {}) do if not tr.off then n = n + tr.gotMoney - tr.gaveMoney end end
  return n
end

-- Client (PL) ou partenaire de farm ? Ton choix d'abord, sinon ce qui a été échangé :
--   il t'a passé du butin -> partenaire ; de l'or seulement -> client ;
--   rien encore : client si tu ne lui as donné qu'un seul objet (celui du boss), partenaire au-delà.
local function isClient(s, p)
  local deal = (s.deals or {})[p.who]
  if deal then return deal == "tip" end
  if p.items > 0 then return false end
  return p.gold > 0 or p.count <= 1 and p.paid == 0
end

-- kind = "tip" (pourboire) ou "share" (partage), jusqu'au prochain Reset.
function Tr.SetDeal(who, kind)
  local s = ns.Session.Get()
  s.deals = s.deals or {}
  s.deals[who] = kind
  ns.Fire("GPH_UPDATE")
end

-- Partage de la session : { pot, parts, part, net }, la liste des partenaires { who, got, gave, due }, puis celle des
-- clients { who, got, gave }. Partage nil : aucun partenaire. due négatif : X a reçu plus que sa part.
function Tr.Share()
  local s = ns.Session.Get()
  local all, by, partners, clients, given = {}, {}, {}, {}, 0
  for _, tr in ipairs(s.trades or {}) do
    if not tr.off then
      local p = by[tr.who]
      if not p then p = { who = tr.who, got = 0, gave = 0, items = 0, count = 0, gold = 0, paid = 0 }; by[tr.who] = p; all[#all + 1] = p end
      p.got, p.gave = p.got + Tr.Value(s, tr.got) + tr.gotMoney, p.gave + Tr.Value(s, tr.gave) + tr.gaveMoney
      p.items, p.gold, p.paid = p.items + #tr.got, p.gold + tr.gotMoney, p.paid + tr.gaveMoney
      for _, r in ipairs(tr.gave) do p.count = p.count + r.n end
    end
  end
  for _, p in ipairs(all) do
    if isClient(s, p) then clients[#clients + 1] = p
    else partners[#partners + 1] = p; given = given + p.gave end
  end
  if #partners == 0 then return nil, partners, clients end
  local st = ns.Session.Stats()
  local share = { pot = st.gained + given, parts = #partners + 1 }
  share.part = share.pot / share.parts
  share.net = share.part - st.cost
  for _, p in ipairs(partners) do
    p.due = share.part - p.gave
    -- Payé : les prix de l'HV bougent encore un peu après.
    if p.gave > 0 and math.abs(p.due) < math.max(100, share.part * 0.01) then p.due = 0 end
  end
  return share, partners, clients
end

-- Figé pour l'historique : { who, got, gave (butin figé), gotMoney, gaveMoney, due } par joueur (due nil : client), et le partage.
function Tr.Snapshot()
  local share, people, clients = Tr.Share()
  for _, p in ipairs(clients) do people[#people + 1] = p end
  if #people == 0 then return nil end
  local out = {}
  for _, p in ipairs(people) do
    local got, gave = {}, {}
    local x = { who = p.who, gotMoney = 0, gaveMoney = 0, due = p.due }
    for _, tr in ipairs(ns.Session.Get().trades) do
      if tr.who == p.who and not tr.off then
        for _, r in ipairs(tr.got) do got[r.id] = (got[r.id] or 0) + r.n end
        for _, r in ipairs(tr.gave) do gave[r.id] = (gave[r.id] or 0) + r.n end
        x.gotMoney, x.gaveMoney = x.gotMoney + tr.gotMoney, x.gaveMoney + tr.gaveMoney
      end
    end
    x.got, x.gave = ns.Session.LootSnapshot(got), ns.Session.LootSnapshot(gave)
    out[#out + 1] = x
  end
  return out, share
end

function Tr.Init()
  for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do ns.On(e, function() Tr.OnRoster() end) end
  ns.On("TRADE_SHOW", function() Tr.OnShow() end)
  for _, e in ipairs({ "TRADE_TARGET_ITEM_CHANGED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_MONEY_CHANGED", "PLAYER_TRADE_MONEY", "TRADE_UPDATE" }) do
    ns.On(e, function() Tr.OnChange() end)
  end
  ns.On("TRADE_ACCEPT_UPDATE", function(_, mine, theirs) Tr.OnAccept(mine, theirs) end)
  ns.On("TRADE_CLOSED", function() Tr.OnClosed() end)
  ns.On("UI_INFO_MESSAGE", function(_, a, b) Tr.OnMessage(a, b) end)
  ns.On("UI_ERROR_MESSAGE", function(_, a, b) Tr.OnMessage(a, b) end)
end
