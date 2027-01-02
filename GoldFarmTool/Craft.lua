-- Craft.lua : onglet Métiers. Posé en capitale, tu travailles à la commission : l'or reçu en échange et celui du courrier.
--
-- Seul l'or compte. Les composants donnés par un client repartent dans son objet : ils sont notés, jamais ajoutés au gain.
-- Les paiements sont rangés avec les échanges de la session (s.trades), avec kind = "mail" (courrier) ou "sale" (vente à
-- l'HV) ; nil : un échange. off : affiché mais pas compté, un clic sur la croix le remet.
local _, ns = ...
local L = ns.L
local Cr = ns.Module("Craft")

local WAIT = 15 -- secondes au plus entre « prendre l'or » du courrier et l'arrivée de l'or
Cr.pending = {} -- courriers vidés, or pas encore arrivé
Cr.wallet = nil -- or du personnage au dernier relevé

local function session() return ns.Session.In("craft", ns.Session.Get) end

-- Métiers enregistre-t-il en ce moment ? start : un paiement arrive ; l'onglet Métiers affiché et rien d'autre en cours, il
-- démarre le chrono (comme le premier butin en farm). mate : membre du groupe, son échange va d'abord au run en cours.
function Cr.Open(start, mate)
  if ns.char.inDungeon then return false end
  local S, s = ns.Session, session()
  if s.running then return true end
  if not start or ns.char.view ~= "craft" or not ns.db.autoStart or s.hold or S.In("craft", S.State) ~= "stopped" then return false end
  if S.Get().running or mate and S.State() ~= "stopped" then return false end
  S.StartOnly("craft")
  return true
end

local function M(c) return ns.FormatMoney(c, true) end
local function net(p) return p.gotMoney - p.gaveMoney end
Cr.Net = net

-- Nom affiché : le client, l'expéditeur, ou l'hôtel des ventes.
function Cr.Name(p)
  if p.kind == "sale" then return L"Hôtel des ventes" end
  return p.who or L"Courrier"
end

local function add(p)
  local s = session()
  p.t, p.got, p.gave, p.gaveMoney = ns.now(), {}, {}, p.gaveMoney or 0
  s.trades = s.trades or {}
  s.trades[#s.trades + 1] = p
  if p.off then
    ns.Print((L"%s de %s : pas compté (%s)."):format(M(net(p)), Cr.Name(p), Cr.Why(p)))
  else
    local total = ns.Session.In("craft", ns.Session.Stats).total
    ns.Print((L"Métiers : %s de %s (total %s)."):format((net(p) >= 0 and "+" or "") .. M(net(p)), Cr.Name(p), M(total)))
    if net(p) > 0 then ns.Fire("GPH_LOOT_MONEY", net(p)) end -- fil de butin à l'écran
  end
  ns.Fire("GPH_UPDATE")
end

--------------------------------------------------------------------------------
-- Échanges : n'importe quel joueur, groupe ou pas. Renvoie vrai si l'échange est pour Métiers.
--------------------------------------------------------------------------------
function Cr.Takes(t)
  if not Cr.Open(t.gotMoney > 0, t.mate) then return false end
  local paid = t.gotMoney + t.gaveMoney > 0
  ns.char.lastTrade = { who = t.who, t = ns.now(), got = #t.got, gave = #t.gave, why = not paid and L"pas d'or dans cet échange" or nil }
  if paid then
    add({ who = t.who or "?", gotMoney = t.gotMoney, gaveMoney = t.gaveMoney, mats = ns.Trade.Merge(t.got), made = ns.Trade.Merge(t.gave) })
  end
  return true
end

--------------------------------------------------------------------------------
-- Courrier
--------------------------------------------------------------------------------
-- Ce personnage est-il à moi ? (ceux déjà connectés avec GFT sur ce compte)
local function isMine(name)
  local mine = ns.db.myChars or {}
  return mine[name] or mine[name:match("^[^%-%s]+") or ""] or false
end

-- Le sujet du courrier est-il ce texte du jeu (« Enchère remportée sur %s ») ?
local function isSubject(subject, fmt)
  if type(subject) ~= "string" or type(fmt) ~= "string" then return false end
  local a, b = fmt:find("%%%d?%$?s")
  if not a then return subject == fmt end
  local before, after = fmt:sub(1, a - 1), fmt:sub(b + 1)
  return #subject >= #before + #after and subject:sub(1, #before) == before and (after == "" or subject:sub(-#after) == after)
end

-- Pourquoi ce paiement n'est pas compté.
function Cr.Why(p)
  return p.why == "mine" and L"un de tes personnages" or p.why == "bid" and L"ta mise rendue par l'HV" or L"retiré à la main"
end

-- L'or d'un courrier va être pris : on note d'où il vient. Il est compté quand il arrive.
function Cr.OnTake(index)
  local _, _, sender, subject, money = ns.Call("GetInboxHeaderInfo", index)
  if type(money) ~= "number" or money <= 0 then return end
  local p = { money = money, at = ns.now(), subject = type(subject) == "string" and subject or nil }
  local kind, item, _, _, _, deposit = ns.Call("GetInboxInvoiceInfo", index)
  if kind == "seller" then
    -- La caution revient avec la vente : elle était déjà à toi.
    p.kind, p.subject, p.deposit = "sale", type(item) == "string" and item or p.subject, tonumber(deposit) or 0
  else
    p.kind, p.who = "mail", type(sender) == "string" and sender or nil
    if isSubject(subject, _G.AUCTION_OUTBID_MAIL_SUBJECT) or isSubject(subject, _G.AUCTION_REMOVED_MAIL_SUBJECT) then p.why = "bid"
    elseif p.who and isMine(p.who) then p.why = "mine" end
  end
  Cr.pending[#Cr.pending + 1] = p
end

local function arrived(p)
  local gain = p.money - (p.deposit or 0)
  if gain <= 0 or not Cr.Open(not p.why) then return end
  add({ who = p.who, kind = p.kind or "mail", subject = p.subject, deposit = (p.deposit or 0) > 0 and p.deposit or nil, gotMoney = gain, why = p.why, off = p.why and true or nil })
end

-- L'or du personnage a changé : de quel courrier vient-il ? Plusieurs courriers d'un coup arrivent parfois ensemble.
function Cr.OnMoney()
  local now = ns.Call("GetMoney")
  if type(now) ~= "number" then return end
  local gain = now - (Cr.wallet or now)
  Cr.wallet = now
  local list = Cr.pending
  while list[1] and ns.now() - list[1].at > WAIT do table.remove(list, 1) end
  if gain <= 0 then return end
  for i, p in ipairs(list) do
    if p.money == gain then table.remove(list, i); arrived(p); return end
  end
  local sum = 0
  for i, p in ipairs(list) do
    sum = sum + p.money
    if sum == gain then
      for _ = 1, i do arrived(table.remove(list, 1)) end
      return
    end
  end
  -- Boîte ouverte, courrier pas vu passer : compté quand même, sauf si c'est un échange.
  local Tr = ns.Trade
  local trading = Tr.open or Tr.last and ns.now() - (Tr.last.closedAt or 0) <= 3
  if Cr.mailOpen and not trading then arrived({ money = gain }) end
end

--------------------------------------------------------------------------------
-- Chiffres
--------------------------------------------------------------------------------
-- { n = commissions payées, trade, mail, sale = or de chaque source }
function Cr.Totals()
  local out = { n = 0, trade = 0, mail = 0, sale = 0 }
  for _, p in ipairs(ns.Session.Get().trades or {}) do
    if not p.off then
      local k = p.kind or "trade"
      out[k] = out[k] + net(p)
      if k == "trade" and net(p) > 0 then out.n = out.n + 1 end
    end
  end
  return out
end

-- Par client, le dernier qui a payé d'abord : { who, kind, n, money, t = heure de son dernier paiement }
function Cr.Clients()
  local list, by = {}, {}
  local trades = ns.Session.Get().trades or {}
  for i = #trades, 1, -1 do
    local p = trades[i]
    if not p.off then
      local key = p.kind == "sale" and "sale" or p.who or "?"
      local c = by[key]
      if not c then c = { who = p.who, kind = p.kind, n = 0, money = 0, t = p.t }; by[key] = c; list[#list + 1] = c end
      c.n, c.money = c.n + 1, c.money + net(p)
    end
  end
  return list
end

-- Pour l'historique : les totaux et les clients, le plus gros d'abord (60 au plus).
function Cr.Archive(entry)
  entry.craft, entry.pays, entry.clients = true, Cr.Totals(), Cr.Clients()
  table.sort(entry.clients, function(a, b)
    if a.money ~= b.money then return a.money > b.money end
    return a.t > b.t
  end)
  for i = #entry.clients, ns.Session.LOOT_MAX + 1, -1 do entry.clients[i] = nil end
end

function Cr.Init()
  ns.On("PLAYER_ENTERING_WORLD", function()
    Cr.wallet = ns.Call("GetMoney")
    local name = ns.Call("UnitName", "player")
    if type(name) == "string" then ns.db.myChars = ns.db.myChars or {}; ns.db.myChars[name] = true end
  end)
  ns.On("MAIL_SHOW", function() Cr.mailOpen, Cr.wallet = true, ns.Call("GetMoney") end)
  ns.On("MAIL_CLOSED", function() Cr.mailOpen = false end)
  ns.On("PLAYER_MONEY", function() Cr.OnMoney() end)
  local hook = _G.hooksecurefunc
  if type(hook) ~= "function" then return end
  for _, fn in ipairs({ "TakeInboxMoney", "AutoLootMailItem" }) do
    if type(_G[fn]) == "function" then pcall(hook, fn, function(index) Cr.OnTake(index) end) end
  end
end
