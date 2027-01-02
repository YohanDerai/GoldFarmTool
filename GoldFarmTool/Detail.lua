-- Detail.lua : détail d'une session de l'historique (son butin, run par run) et tendance du prix HV
-- d'un objet sur les derniers jours (graphique, pic, plus bas, variation sur 3 jours).
local _, ns = ...
local L = ns.L
local UI, T = ns.UI, ns.Theme
local Det = ns.Module("Detail")

local MUTED, GREEN, SEP
T.OnTheme(function() MUTED, GREEN, SEP = T.MUTED, T.GREEN, T.SEP end)

local function M(c) return ns.FormatMoney(c, true) end
local grey, clock, dateText = UI.Grey, UI.Clock, UI.DateText
local function minutes(sec)
  local min = math.floor((sec or 0) / 60)
  if min < 60 then return min .. " min" end
  return ("%d h %02d"):format(math.floor(min / 60), min % 60)
end
-- Jour de l'historique des prix -> « 12/12 » (midi : le même jour partout en Europe).
local function dayText(d) return dateText(d * 86400 + 43200, L"%d/%m") end

local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local DETAIL_W, DETAIL_MAX = 310, 440
local TREND_W, TREND_H = 310, 342
local GRAPH_X, GRAPH_Y = 62, 82 -- coin haut gauche du graphique dans la fenêtre
local GRAPH_W, GRAPH_H = TREND_W - GRAPH_X - 24, 118

--------------------------------------------------------------------------------
-- Conseil de vente : une phrase, en couleur (vert : vends, rouge : attends, or : PNJ).
--------------------------------------------------------------------------------
function UI.AdviceText(a)
  if not a then return nil end
  if a.kind == "sell" then return GREEN .. (L"Bon moment pour vendre : %d %% au-dessus de son prix habituel."):format(a.pct) .. "|r" end
  if a.kind == "hold" then return T.RED .. (L"Mieux vaut attendre : %d %% sous son prix habituel."):format(a.pct) .. "|r" end
  if a.kind == "vendor" then return T.GOLD .. L"Vends-le au PNJ : il paie plus que l'HV, taxe déduite." .. "|r" end
  if a.kind == "dear" then return T.GOLD .. L"Annonces du moment trop chères : compté à son prix habituel." .. "|r" end
  return MUTED .. L"Prix habituel : vends quand tu veux." .. "|r"
end

--------------------------------------------------------------------------------
-- Survol d'un objet : deux fiches à nous, côte à côte. À gauche l'objet, avec les seules lignes du jeu : ni ajout
-- des autres addons, ni comparaison avec l'objet équipé. À droite : désenchantement, conseil de vente.
--------------------------------------------------------------------------------
local PAD, CARD_MIN, CARD_MAX = 12, 190, 310
local WHITE = { 1, 1, 1 }
local itemCard, sideCard
local shown -- { row, data } : l'objet survolé

local function newCard()
  local f = _G.CreateFrame("Frame", nil, _G.UIParent)
  f:SetFrameStrata("TOOLTIP")
  f.bg = T.Plate(f, "BACKGROUND", "card", T.dark, 0.97)
  f.bg:SetAllPoints(f)
  f.box = T.Box(f, "BORDER", 1)
  f.lines = {}
  f:Hide()
  return f
end

local function cardLine(f, i)
  local l = f.lines[i]
  if not l then
    l = { icon = f:CreateTexture(nil, "ARTWORK"), left = T.Text(f, "Small"), right = T.Text(f, "Small"), sub = T.Text(f, "Tiny"),
      rule = T.Fill(f, "ARTWORK", T.line, 0.15) }
    l.right:SetJustifyH("RIGHT")
    l.rule:SetHeight(1)
    f.lines[i] = l
  end
  return l
end

-- Lignes d'une fiche : { left, right, sub, icon, font, color, rcolor, wrap, gap, rule }.
-- gap : espace au-dessus ; rule : trait au-dessus. La largeur suit le texte, sauf celui des lignes wrap, qui passe à la ligne.
local function fillCard(f, list)
  local function put(fs, text, font, color)
    fs:SetFontObject("GPHFont" .. font)
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetWordWrap(false)
    fs:SetWidth(0) -- largeur libre, pour la mesurer
    fs:SetText(text or "")
    if text then fs:Show() else fs:Hide() end
    return text and fs:GetStringWidth() or 0
  end
  local width = CARD_MIN
  for i, d in ipairs(list) do
    local l = cardLine(f, i)
    local a = put(l.left, d.left, d.font or "Small", d.color or WHITE)
    local b = put(l.right, d.right, d.font or "Small", d.rcolor or WHITE)
    local c = put(l.sub, d.sub, "Tiny", T.muted)
    d.x = d.icon and 32 or 0
    d.r = b > 0 and b + 14 or 0
    if not d.wrap then width = math.max(width, d.x + math.max(a, c) + d.r) end
  end
  width = math.ceil(math.min(width, CARD_MAX))
  local y = PAD - 2
  for i, d in ipairs(list) do
    local l = f.lines[i]
    y = y + (d.gap or 3)
    if d.rule then
      l.rule:SetPoint("TOPLEFT", PAD, -y)
      l.rule:SetPoint("TOPRIGHT", -PAD, -y)
      l.rule:Show()
      y = y + 8
    else l.rule:Hide() end
    for _, k in ipairs({ "left", "right", "sub", "icon" }) do l[k]:ClearAllPoints() end
    l.left:SetWordWrap(true)
    l.left:SetWidth(width - d.x - d.r)
    l.left:SetPoint("TOPLEFT", PAD + d.x, -y)
    local h = l.left:GetStringHeight()
    if d.sub then
      l.sub:SetPoint("TOPLEFT", PAD + d.x, -(y + h + 2))
      h = h + 2 + l.sub:GetStringHeight()
    end
    if d.icon then
      l.icon:SetTexture(d.icon)
      l.icon:SetSize(24, 24)
      l.icon:SetPoint("TOPLEFT", PAD, -y)
      l.icon:Show()
      h = math.max(h, 24)
    else l.icon:Hide() end
    if d.right then l.right:SetPoint("TOPRIGHT", -PAD, -y) end
    y = y + h
  end
  for i = #list + 1, #f.lines do for _, w in pairs(f.lines[i]) do w:Hide() end end
  f:SetSize(width + 2 * PAD, y + PAD)
end

-- Couleur donnée par le jeu : { r, g, b }, illisible (secret) ou absente : blanc.
local function rgb(c)
  if type(c) ~= "table" or ns.IsSecret(c.r) or type(c.r) ~= "number" then return WHITE end
  return { c.r, c.g, c.b }
end

-- La fiche du jeu, sans son prix PNJ (déjà dans la liste).
local function itemLines(d)
  local out = {}
  local api, util, types = _G.C_TooltipInfo, _G.TooltipUtil, (_G.Enum or {}).TooltipDataLineType or {}
  local tip = type(api) == "table" and ns.Call(api.GetHyperlink, type(d.link) == "string" and d.link or "item:" .. d.id)
  local lines = type(tip) == "table" and type(tip.lines) == "table" and tip.lines or {}
  for _, line in ipairs(lines) do
    if line.leftText == nil and type(util) == "table" then ns.Call(util.SurfaceArgs, line) end -- ancien format du jeu
    local left, right = line.leftText, line.rightText
    if ns.IsSecret(left) or type(left) ~= "string" then left = "" end
    if ns.IsSecret(right) or right == "" then right = nil end
    if (left:find("%S") or right) and (line.type == nil or line.type ~= types.SellPrice) then
      out[#out + 1] = { left = left, right = right, color = rgb(line.leftColor), rcolor = rgb(line.rightColor), wrap = not right and #out > 0,
        font = #out == 0 and "Tab" or "Small" }
    end
  end
  if #out == 0 then -- rien reçu du jeu : le nom seul
    local name, link, quality = ns.Prices.ItemInfo(d.id)
    out[1] = { left = T.ItemName({ id = d.id, link = d.link or link, quality = quality }, name), font = "Tab" }
  end
  return out
end

-- Désenchantement : la valeur moyenne en grand, chaque matériau avec sa chance, puis ce qui rapporte le plus.
local function disenchantLines(out, d)
  local De = ns.Disenchant
  local r = De.Of(d.id, d.link)
  if not r then return end
  out[1] = { left = L"Désenchantement", font = "Tab", color = T.gold }
  if r.value > 0 then
    out[2] = { left = M(r.value), font = "Big", gap = 6, sub = r.missing and L"au moins, en moyenne" or L"en moyenne" }
  else out[2] = { left = L"prix inconnu", color = T.muted, gap = 6 } end
  for i, m in ipairs(r.mats) do
    local name, link, quality = ns.Prices.ItemInfo(m.id)
    local count = m.lo == m.hi and tostring(m.lo) or m.lo .. "-" .. m.hi
    out[#out + 1] = { icon = T.ItemIcon(m.id), rule = i == 1, gap = i == 1 and 8 or 7, right = De.Percent(m.pct), rcolor = T.gold,
      left = count .. "× " .. T.ItemName({ id = m.id, link = link, quality = quality }, name),
      sub = m.price and (L"%s pièce"):format(M(m.price)) or L"prix inconnu" }
  end
  if r.value > r.sale then
    out[#out + 1] = { left = (L"Désenchanter rapporte plus que le vendre (%s)."):format(M(r.sale)), color = T.green, wrap = true, gap = 9 }
  elseif r.value > 0 and not r.missing then
    out[#out + 1] = { left = (L"Le vendre rapporte plus (%s)."):format(M(r.sale)), color = T.muted, wrap = true, gap = 9 }
  end
end

local function sideLines(d)
  local out = {}
  if not d.trend then return out end
  disenchantLines(out, d)
  local advice = UI.AdviceText(ns.Prices.Advice({ id = d.id, link = d.link }))
  local rule = #out > 0
  if advice then out[#out + 1] = { left = advice, wrap = true, rule = rule, gap = rule and 9 or 3 }; rule = false end
  out[#out + 1] = { left = (L"Clic : tendance du prix HV sur %d jours"):format(ns.Prices.TREND_DAYS), font = "Tiny", color = T.muted, wrap = true,
    rule = rule, gap = rule and 9 or 5 }
  return out
end

-- Les deux fiches à droite de la ligne, ou à gauche s'il n'y a pas la place ; jamais hors de l'écran.
local function placeCards(row, two)
  local scale = ns.db.scale or 1
  itemCard:SetScale(scale)
  sideCard:SetScale(scale)
  local k = (row:GetEffectiveScale() or 1) / (itemCard:GetEffectiveScale() or 1)
  local ui = (_G.UIParent:GetEffectiveScale() or 1) / (itemCard:GetEffectiveScale() or 1)
  local sw, sh = (_G.UIParent:GetWidth() or 1920) * ui, (_G.UIParent:GetHeight() or 1080) * ui
  local left, top = (row:GetLeft() or 0) * k, (row:GetTop() or 0) * k
  local right = left + (row:GetWidth() or 0) * k
  local w = itemCard:GetWidth() + (two and sideCard:GetWidth() + 6 or 0)
  local h = math.max(itemCard:GetHeight(), two and sideCard:GetHeight() or 0)
  local x = right + 10
  if x + w > sw then x = left - 10 - w end
  x = math.max(4, math.min(x, sw - w - 4))
  local y = math.min(sh - 4, math.max(top, h + 4))
  itemCard:ClearAllPoints()
  itemCard:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", x, y)
  sideCard:ClearAllPoints()
  sideCard:SetPoint("TOPLEFT", itemCard, "TOPRIGHT", 6, 0)
end

function T.HideItem()
  shown = nil
  if itemCard then itemCard:Hide(); sideCard:Hide() end
end

function T.ShowItem(row, d)
  if not itemCard then
    itemCard, sideCard = newCard(), newCard()
    UI.itemCard, UI.sideCard = itemCard, sideCard
    -- Fenêtre fermée sous la souris : les fiches partent avec elle.
    itemCard:SetScript("OnUpdate", function() if shown and not shown.row:IsVisible() then T.HideItem() end end)
  end
  if _G.GameTooltip then _G.GameTooltip:Hide() end
  shown = { row = row, data = d }
  fillCard(itemCard, itemLines(d))
  local colors = _G.ITEM_QUALITY_COLORS
  local q = type(colors) == "table" and colors[select(3, ns.Prices.ItemInfo(d.id)) or 1]
  T.PaintBox(itemCard.box, q and q.r and { q.r, q.g, q.b } or T.line, 0.8)
  local side = sideLines(d)
  if #side > 0 then fillCard(sideCard, side) end
  T.PaintBox(sideCard.box, T.gold, 0.8)
  placeCards(row, #side > 0)
  itemCard:Show()
  if #side > 0 then sideCard:Show() else sideCard:Hide() end
end

-- Objet ou matériau pas encore connu du jeu au survol : fiche complétée dès qu'il répond.
local waiting
local function complete()
  if waiting or not shown or not _G.C_Timer then return end
  waiting = true
  _G.C_Timer.After(0.2, function()
    waiting = nil
    if shown then T.ShowItem(shown.row, shown.data) end
  end)
end

--------------------------------------------------------------------------------
-- Clic sur un objet : Maj / Ctrl gardent leur effet (lien dans le chat, essayage), sinon la tendance.
--------------------------------------------------------------------------------
function UI.ItemClick(r)
  if r.link and ns.Call("IsModifiedClick") then ns.Call("HandleModifiedItemClick", r.link); return end
  UI.ToggleTrend(r)
end

-- Ligne d'objet : quantité, nom, total HV et total PNJ. Le prix compté dans l'or total est en couleur.
local function itemRow(r, indent)
  local e = { id = r.id, link = r.link, quality = r.q }
  local ah = r.ah and r.ah * r.n
  local vendor = (r.v or 0) > 0 and r.v * r.n or nil
  local function col(x, src)
    if not x then return MUTED .. "-|r" end
    return (r.s == nil or r.s == src) and M(x) or grey(M(x))
  end
  return { icon = T.ItemIcon(r.id), h = 22, indent = indent, id = r.id, link = r.link, quality = r.q, trend = true,
    left = MUTED .. r.n .. "×|r " .. T.ItemName(e), middle = col(ah, "ah"), right = col(vendor, "vendor"),
    click = function() UI.ItemClick(r) end }
end

local function header()
  return { left = L"Objet", middle = L"HV", right = L"PNJ", font = "GPHFontTiny", muted = true, h = 16 }
end

local function addItems(rows, loot, indent)
  for _, r in ipairs(loot or {}) do rows[#rows + 1] = itemRow(r, indent) end
end

-- Consommables utilisés, sous le butin.
local function addUsed(rows, used, cost)
  if not used then return end
  rows[#rows + 1] = { left = L"Consommables utilisés", right = T.RED .. M(-(cost or 0)) .. "|r", fill = true, font = "GPHFontBold", h = 22 }
  for _, r in ipairs(used) do
    rows[#rows + 1] = { icon = T.ItemIcon(r.id), h = 22, id = r.id, link = r.link, quality = r.q, right = r.u > 0 and M(r.u * r.n) or MUTED .. L"sans prix|r",
      left = MUTED .. r.n .. "×|r " .. T.ItemName({ id = r.id, link = r.link, quality = r.q }) }
  end
end

-- Reçu ou donné en échange : le titre et sa valeur, l'or, puis les objets.
local function addSide(rows, title, loot, money)
  if #loot == 0 and money == 0 then return end
  local total = money
  for _, r in ipairs(loot) do total = total + r.u * r.n end
  rows[#rows + 1] = { left = title, right = M(total), fill = true, font = "GPHFontBold", h = 22 }
  if money > 0 then rows[#rows + 1] = { icon = COIN, h = 22, left = L"Or", right = M(money) } end
  addItems(rows, loot)
end

-- Échanges et partage d'une session archivée.
local function addTrades(rows, trades, share)
  if not trades then return end
  for _, x in ipairs(trades) do
    addSide(rows, (L"Reçu de %s"):format(x.who), x.got, x.gotMoney)
    addSide(rows, (L"Donné à %s"):format(x.who), x.gave, x.gaveMoney)
  end
  if not share then return end -- pourboires seulement
  rows[#rows + 1] = { left = (L"Part de chacun (÷ %d)"):format(share.parts), right = M(share.part), fill = true, font = "GPHFontBold", h = 22 }
  for _, x in ipairs(trades) do
    if (x.due or 0) > 0 then rows[#rows + 1] = { left = (L"Reste à donner à %s"):format(x.who), right = M(x.due), h = 18 } end
  end
end

-- Ce qu'un run a rapporté, consommables déduits.
local function runNet(r) return (r.value or 0) - (r.cost or 0) end
UI.RunNet = runNet

-- Lignes du détail d'une session archivée.
function UI.SessionRows(e)
  local rows = {}
  if e.craft then return UI.CraftRows(e) end
  if not e.loot then return rows end
  UI.AddBalance(rows, (e.total or 0) + (e.cost or 0), e.cost)
  if (e.money or 0) > 0 then rows[#rows + 1] = { icon = COIN, h = 22, left = L"Or ramassé", right = M(e.money) } end
  local runs = e.runs or {}
  local byRun = #runs > 1
  for _, r in ipairs(runs) do byRun = byRun and r.loot ~= nil end
  if byRun then
    for i, r in ipairs(runs) do
      rows[#rows + 1] = { left = ("Run %d  %s%s|r"):format(i, MUTED, ns.ZoneText(r.zone or "?")), font = "GPHFontBold", fill = true, h = 22,
        right = clock(r.time) .. SEP .. M(runNet(r)) }
      if #r.loot == 0 then rows[#rows + 1] = { left = L"Aucun objet.", muted = true, indent = 8, h = 18 } end
      addItems(rows, r.loot, 8)
    end
  else
    if #e.loot > 0 then rows[#rows + 1] = header() end
    addItems(rows, e.loot)
  end
  if #e.loot >= ns.Session.LOOT_MAX then
    rows[#rows + 1] = { left = (L"Les %d objets les plus précieux."):format(ns.Session.LOOT_MAX), muted = true, font = "GPHFontTiny", h = 16 }
  end
  addUsed(rows, e.used, e.cost)
  addTrades(rows, e.trades, e.share)
  return rows
end

--------------------------------------------------------------------------------
-- Partage de la session affichée, en haut du butin (seulement s'il y a eu un échange)
--------------------------------------------------------------------------------
local function tradeText(tr)
  local s = ns.Session.Get()
  local got, gave = ns.Trade.Value(s, tr.got) + tr.gotMoney, ns.Trade.Value(s, tr.gave) + tr.gaveMoney
  local out = {}
  if got > 0 or gave == 0 then out[1] = GREEN .. "+|r" .. M(got) end
  if gave > 0 then out[#out + 1] = T.RED .. "-|r" .. M(gave) end
  return table.concat(out, "  ")
end

-- Ligne qui change le classement d'un joueur : pourboire (PL) ou partage (farm ensemble).
local function dealRow(who, client, view)
  return { left = MUTED .. (client and L"Farm ensemble ?" or (L"PL de %s ?"):format(who)) .. "|r", h = 18,
    right = GREEN .. (client and L"partager" or L"ne pas partager") .. "|r",
    click = function()
      ns.Session.In(view, ns.Trade.SetDeal, who, client and "share" or "tip")
      T.HideTip(); UI.HideDetail(); UI.Refresh()
    end,
    tip = function(G)
      G:SetText(client and L"Compter comme un farm ensemble" or L"Compter comme un PL")
      G:AddLine(client and (L"Le butin est partagé à parts égales avec %s."):format(who)
        or (L"Ce que %s te donne est un pourboire : tout pour toi, rien à partager."):format(who), 1, 1, 1, true)
    end }
end

-- Clic sur un échange : ce qui a été reçu et donné.
function UI.ShowTrade(tr)
  local view = UI.View()
  local S, rows = ns.Session, {}
  local function counts(list) local c = {}; for _, r in ipairs(list) do c[r.id] = (c[r.id] or 0) + r.n end; return c end
  addSide(rows, L"Reçu", (S.LootSnapshot(counts(tr.got))), tr.gotMoney)
  addSide(rows, L"Donné", (S.LootSnapshot(counts(tr.gave))), tr.gaveMoney)
  for _, p in ipairs((select(3, ns.Trade.Share()))) do
    if p.who == tr.who then rows[#rows + 1] = dealRow(p.who, true, view) end
  end
  UI.ShowDetail({ key = tr, title = (L"Échange avec %s"):format(tr.who), sub = dateText(tr.t, "%H:%M") .. (tr.manual and SEP .. L"payé à la main" or ""), rows = rows })
end

local function dueText(due)
  if due > 0 then return T.GOLD .. L"reste " .. "|r" .. M(due) end
  return due < 0 and T.RED .. L"trop donné " .. "|r" .. M(-due) or GREEN .. L"payé" .. "|r"
end

local function shareTip(G)
  G:SetText(L"Partage du butin")
  G:AddLine(L"À partager : tout ce que tu as, plus ce que tu as déjà donné.", 1, 1, 1, true)
  G:AddLine(L"Parts égales entre toi et ceux qui farment avec toi. Chacun paie ses consommables.", 1, 1, 1, true)
  G:AddLine(L"Celui qui te paie en or sans te passer de butin (PL) n'a pas de part.", 1, 1, 1, true)
  G:AddLine(L"Ce que l'autre a gardé sans te le passer n'est pas compté : GFT ne le voit pas.", 1, 0.82, 0, true)
end

local function tipsTip(G)
  G:SetText(L"Pourboires")
  G:AddLine(L"L'or reçu en échange est compté dans ton gain. Rien à partager : c'est un PL.", 1, 1, 1, true)
  G:AddLine(L"Tu farmais avec ce joueur ? Clique sur son échange, puis « partager ».", 0.45, 1, 0.55, true)
end

function UI.WithShare(rows)
  local trades, view = ns.Session.Get().trades or {}, UI.View()
  if #trades == 0 then return rows end
  local out = {}
  local share, partners, clients = ns.Trade.Share()
  local tips = 0
  for _, p in ipairs(clients) do tips = tips + p.gold - p.paid end
  local closed = UI.shareClosed
  local due = 0
  for _, p in ipairs(partners) do due = due + math.max(0, p.due) end
  if #partners == 1 then due = partners[1].due end
  out[1] = { sign = closed and "+" or "–", fill = true, font = "GPHFontBold", h = 22, tip = not share and tips > 0 and tipsTip or shareTip,
    right = share and dueText(due) or tips > 0 and GREEN .. "+|r" .. M(tips) or "",
    left = not share and (tips > 0 and L"Pourboires" or L"Échanges") or #partners == 1 and (L"Partage avec %s"):format(partners[1].who) or (L"Partage à %d"):format(share.parts),
    click = function() UI.shareClosed = not UI.shareClosed; T.HideTip(); UI.Refresh() end }
  if not closed then
    local function add(d) d.indent, d.h = 8, 18; out[#out + 1] = d end
    if share then
      add({ left = L"À partager", right = M(share.pot), tip = shareTip })
      add({ left = (L"Part de chacun (÷ %d)"):format(share.parts), right = M(share.part), tip = shareTip })
      for _, p in ipairs(partners) do
        if p.gave > 0 then add({ left = (L"Déjà donné à %s"):format(p.who), right = M(p.gave) }) end
        if p.due > 0 then
          add({ left = (L"Reste à donner à %s"):format(p.who), right = M(p.due),
            click = function() ns.Session.In(view, ns.Trade.MarkPaid, p.who, p.due); T.HideTip(); UI.Refresh() end,
            tip = function(G)
              G:SetText(ns.FormatMoney(p.due))
              G:AddLine(L"Payé par échange : compté tout seul.", 1, 1, 1, true)
              G:AddLine(L"Clic : payé autrement (courrier...)", 0.45, 1, 0.55, true)
            end })
        end
      end
      for _, p in ipairs(partners) do add(dealRow(p.who, false, view)) end
      add({ left = L"Ton gain, consos déduites", right = (share.net >= 0 and GREEN or T.RED) .. M(share.net) .. "|r" })
    end
    for _, tr in ipairs(trades) do
      add({ left = MUTED .. dateText(tr.t, "%H:%M") .. "|r  " .. tr.who, muted = tr.off, right = tr.off and L"pas compté" or tradeText(tr),
        click = not tr.off and function() ns.Session.In(view, UI.ShowTrade, tr) end or nil,
        del = function() ns.Session.In(view, ns.Trade.Toggle, tr); T.HideTip(); UI.Refresh() end,
        delTip = tr.off and L"Compter de nouveau cet échange" or L"Ne pas compter cet échange" })
    end
  end
  for _, r in ipairs(rows) do out[#out + 1] = r end
  return out
end

--------------------------------------------------------------------------------
-- Fenêtre du détail
--------------------------------------------------------------------------------
function UI.HideDetail()
  if UI.detail then UI.detail:Hide() end
  UI.detailKey = nil
  UI.HideTrend()
end

-- Une autre fenêtre de côté se ferme : la tendance qui lui était accrochée aussi.
local function closeWith(f)
  if f and not f.trendHooked and f.HookScript then
    f.trendHooked = true
    f:HookScript("OnHide", function() UI.HideTrend() end)
  end
end

local function createDetail()
  local f = UI.SidePanel("GPHDetail", DETAIL_W, UI.HideDetail)
  f.scroll.col = 66
  f.sub = T.Text(f, "Tiny", T.muted)
  f.sub:SetPoint("TOPLEFT", 14, -34)
  f.sub:SetWidth(DETAIL_W - 28)
  f.scroll.text:SetWidth(DETAIL_W - 32)
  UI.detail = f
  UI.ApplyStyle()
  return f
end

-- d = { key, title, sub, rows, empty }
function UI.ShowDetail(d)
  local f = UI.detail or createDetail()
  if UI.detailKey == d.key and f:IsShown() then UI.HideDetail(); return end
  UI.detailKey = d.key
  UI.HideDungeons()
  UI.HideBossLoot()
  UI.HideTrend()
  T.HideTip()
  f.title:SetText(d.title)
  f.sub:SetText(d.sub or "")
  local n = 0
  for _, r in ipairs(d.rows) do n = n + (r.h or 20) end
  local h = math.min(DETAIL_MAX, 60 + math.max(n, d.empty and 60 or 20))
  f:SetHeight(h)
  T.PlaceList(f.scroll, 12, 50, DETAIL_W - 24, h - 58)
  f.side = UI.PlaceBeside(f, DETAIL_W)
  f:Show()
  T.SetRows(f.scroll, d.rows, d.empty)
end

-- Session de l'historique (clic sur sa ligne).
function UI.ShowSession(e)
  local sub = { dateText(e.date), minutes(e.duration), M(e.total or 0) }
  if e.gph then sub[#sub + 1] = M(e.gph) .. " / h" end
  UI.ShowDetail({ key = e, title = ns.ZoneText(e.zone or "?"), sub = table.concat(sub, SEP), rows = UI.SessionRows(e),
    empty = e.craft and L"Aucun paiement." or e.loot and L"Aucun objet ramassé." or L"Détail non enregistré : les sessions d'avant la version 1.3.0 ne gardent que leur total." })
end

-- Run fini de la session en cours (clic dans l'Historique du donjon).
function UI.ShowRun(i, r)
  local rows = {}
  UI.AddBalance(rows, r.value or 0, r.cost)
  if (r.money or 0) > 0 then rows[#rows + 1] = { icon = COIN, h = 22, left = L"Or ramassé", right = M(r.money) } end
  if r.loot and #r.loot > 0 then rows[#rows + 1] = header() end
  addItems(rows, r.loot)
  addUsed(rows, r.used, r.cost)
  UI.ShowDetail({ key = r, title = ("Run %d  %s"):format(i, ns.ZoneText(r.zone or "?")), rows = rows,
    sub = table.concat({ clock(r.time), r.bosses .. L" boss", M(runNet(r)) }, SEP),
    empty = r.loot and L"Aucun objet ramassé." or L"Détail non enregistré pour ce run." })
end

--------------------------------------------------------------------------------
-- Tendance du prix HV d'un objet
--------------------------------------------------------------------------------
function UI.HideTrend()
  if UI.trend then UI.trend:Hide() end
  UI.trendItem = nil
end

local function stat(f, i)
  local y = -(GRAPH_Y + GRAPH_H + 30 + (i - 1) * 17)
  local a = T.Text(f, "Small", T.muted)
  a:SetPoint("TOPLEFT", 14, y)
  local b = T.Text(f, "Small")
  b:SetPoint("TOPRIGHT", -14, y)
  b:SetJustifyH("RIGHT")
  return { a, b }
end

local function createTrend()
  local f = UI.SidePanel("GPHTrend", TREND_W, UI.HideTrend)
  f:SetHeight(TREND_H)
  f.scroll:Hide()
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(16, 16)
  f.icon:SetPoint("TOPLEFT", 13, -8)
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.title:ClearAllPoints()
  f.title:SetPoint("TOPLEFT", 34, -10)
  f.title:SetWidth(TREND_W - 70)
  f.price = T.Text(f, "Big")
  f.price:SetPoint("TOPLEFT", 14, -38)
  f.change = T.Text(f, "Tab")
  f.change:SetPoint("LEFT", f.price, "RIGHT", 10, 0)
  f.since = T.Text(f, "Tiny", T.muted)
  f.since:SetPoint("TOPLEFT", 14, -60)
  f.since:SetWidth(TREND_W - 28)
  local g = _G.CreateFrame("Frame", nil, f)
  g:SetSize(GRAPH_W, GRAPH_H)
  g:SetPoint("TOPLEFT", GRAPH_X, -GRAPH_Y)
  g.tex, g.text, g.lines = {}, {}, {}
  f.graph = g
  f.empty = T.Text(f, "Small", T.muted)
  f.empty:SetPoint("CENTER", g, "CENTER", -GRAPH_X / 2 + 8, 0)
  f.empty:SetWidth(TREND_W - 40)
  if f.empty.SetWordWrap then f.empty:SetWordWrap(true) end
  f.empty:SetJustifyH("CENTER")
  f.stats = { stat(f, 1), stat(f, 2), stat(f, 3), stat(f, 4) }
  f.advice = T.Text(f, "Small")
  f.advice:SetPoint("TOPLEFT", 14, -(GRAPH_Y + GRAPH_H + 30 + 4 * 17 + 6))
  f.advice:SetWidth(TREND_W - 28)
  if f.advice.SetWordWrap then f.advice:SetWordWrap(true) end
  f.advice:SetJustifyH("LEFT")
  UI.trend = f
  UI.ApplyStyle()
  return f
end

-- Petites pièces réutilisées à chaque dessin.
local function tex(g)
  g.nt = g.nt + 1
  local t = g.tex[g.nt]
  if not t then t = g:CreateTexture(nil, "ARTWORK"); g.tex[g.nt] = t end
  t:ClearAllPoints()
  t:Show()
  return t
end

local function text(g)
  g.nx = g.nx + 1
  local t = g.text[g.nx]
  if not t then t = T.Text(g, "Tiny", T.muted); g.text[g.nx] = t end
  t:ClearAllPoints()
  t:Show()
  return t
end

local function line(g, x1, y1, x2, y2, c, a)
  local l = g.lines[g.nl + 1]
  if not l then
    if type(g.CreateLine) ~= "function" then return end
    l = g:CreateLine(nil, "ARTWORK")
    if not l then return end
    g.lines[g.nl + 1] = l
  end
  g.nl = g.nl + 1
  l:SetThickness(2)
  l:SetColorTexture(c[1], c[2], c[3], a or 1)
  l:SetStartPoint("BOTTOMLEFT", g, x1, y1)
  l:SetEndPoint("BOTTOMLEFT", g, x2, y2)
  l:Show()
end

local function dot(g, x, y, size, c)
  local t = tex(g)
  t:SetColorTexture(c[1], c[2], c[3], 1)
  t:SetSize(size, size)
  t:SetPoint("CENTER", g, "BOTTOMLEFT", x, y)
  return t
end

-- Graphique : un point par jour (le moins cher vu), une barre pâle jusqu'au pic du jour,
-- trois lignes de prix à gauche, les dates en bas, le pic en or.
function UI.DrawGraph(g, points, t)
  g.nt, g.nx, g.nl = 0, 0, 0
  local days = ns.Prices.TREND_DAYS
  local first = ns.Prices.Day(ns.now()) - days + 1
  local lo, hi = t.low, t.peak
  if hi <= lo then lo, hi = lo * 0.9, hi * 1.1 end
  local pad = (hi - lo) * 0.12
  lo, hi = math.max(0, lo - pad), hi + pad
  local function X(d) return (d - first) * GRAPH_W / (days - 1) end
  local function Y(p) return (p - lo) * GRAPH_H / (hi - lo) end
  for k = 0, 2 do
    local y = k * GRAPH_H / 2
    local r = tex(g)
    r:SetColorTexture(T.line[1], T.line[2], T.line[3], 0.12)
    r:SetHeight(1)
    r:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, y)
    r:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 0, y)
    local s = text(g)
    s:SetPoint("RIGHT", g, "BOTTOMLEFT", -5, k == 0 and y + 5 or y) -- le plus bas : au-dessus des dates
    s:SetText(M(lo + (hi - lo) * k / 2))
  end
  local known = {}
  for _, p in ipairs(points) do known[p.day] = p end
  for i = 0, days - 1, (days > 7 and 2 or 1) do
    local s = text(g)
    s:SetPoint("TOP", g, "BOTTOMLEFT", X(first + i), -4)
    s:SetText((known[first + i] and "" or MUTED) .. dayText(first + i))
  end
  local prev
  for _, p in ipairs(points) do
    local x = X(p.day)
    if p.hi > p.lo then
      local b = tex(g)
      b:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 0.22)
      b:SetWidth(8)
      b:SetPoint("BOTTOM", g, "BOTTOMLEFT", x, Y(p.lo))
      b:SetHeight(math.max(1, Y(p.hi) - Y(p.lo)))
    end
    if prev then line(g, X(prev.day), Y(prev.lo), x, Y(p.lo), T.text, 0.8) end
    dot(g, x, Y(p.lo), 6, T.text)
    prev = p
  end
  dot(g, X(t.peakDay), Y(t.peak), 8, T.gold)
  local s = text(g)
  s:SetPoint("BOTTOM", g, "BOTTOMLEFT", math.max(14, math.min(GRAPH_W - 14, X(t.peakDay))), Y(t.peak) + 5)
  s:SetText(T.GOLD .. L"pic|r")
  for i = g.nt + 1, #g.tex do g.tex[i]:Hide() end
  for i = g.nx + 1, #g.text do g.text[i]:Hide() end
  for i = g.nl + 1, #g.lines do g.lines[i]:Hide() end
end

local function clearGraph(g)
  for _, list in ipairs({ g.tex, g.text, g.lines }) do for _, x in ipairs(list) do x:Hide() end end
end

function UI.DrawTrend()
  local f, r = UI.trend, UI.trendItem
  if not f or not r or not f:IsShown() then return end
  local entry = { id = r.id, link = r.link, quality = r.q }
  ns.Prices.Refresh(entry)
  f.icon:SetTexture(T.ItemIcon(r.id))
  f.title:SetText(T.ItemName(entry))
  local points = ns.Prices.History(r.id)
  local t = ns.Prices.Trend(points)
  local vendor = entry.vendor or r.v
  local s = f.stats
  if not ns.Prices.AHSellable(entry) then
    t = nil
    f.empty:SetText(L"Pas de prix HV : cet objet ne se vend pas à l'hôtel des ventes.")
  elseif not t then
    f.empty:SetText(L"Aucun prix HV relevé pour cet objet. Scanne l'HV (Options > Scanner l'HV) ou laisse Auctionator le faire, chaque jour.")
  end
  if not t then
    f.price:SetText(MUTED .. "-|r")
    f.change:SetText("")
    f.since:SetText((L"Tendance sur %d jours."):format(ns.Prices.TREND_DAYS))
    clearGraph(f.graph)
    f.empty:Show()
    s[1][1]:SetText(L"Prix PNJ"); s[1][2]:SetText((vendor or 0) > 0 and M(vendor) or "-")
    for i = 2, #s do s[i][1]:SetText(""); s[i][2]:SetText("") end
    f.advice:SetText("")
    return
  end
  f.empty:Hide()
  f.price:SetText(M(t.now))
  if t.pct then
    local color = t.pct > 0.5 and GREEN or t.pct < -0.5 and T.RED or MUTED
    f.change:SetText(color .. ("%+.0f %%"):format(t.pct) .. "|r")
    f.since:SetText((L"Il y a %d jours : %s (%s)  →  %s (%s)"):format(t.nowDay - t.ref.day, M(t.ref.lo), dayText(t.ref.day),
      M(t.now), dayText(t.nowDay)))
  else
    f.change:SetText("")
    f.since:SetText((L"Un seul jour relevé (%s) : la tendance viendra avec les prochains scans."):format(dayText(t.nowDay)))
  end
  UI.DrawGraph(f.graph, points, t)
  s[1][1]:SetText(L"Pic"); s[1][2]:SetText(T.GOLD .. M(t.peak):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r" .. MUTED .. "  " .. dayText(t.peakDay) .. "|r")
  s[2][1]:SetText(L"Plus bas"); s[2][2]:SetText(M(t.low) .. MUTED .. "  " .. dayText(t.lowDay) .. "|r")
  s[3][1]:SetText(L"Prix PNJ"); s[3][2]:SetText((vendor or 0) > 0 and M(vendor) or "-")
  s[4][1]:SetText(L"Jours relevés"); s[4][2]:SetText(t.days .. " / " .. ns.Prices.TREND_DAYS)
  f.advice:SetText(UI.AdviceText(ns.Prices.Advice(entry, points)) or
    MUTED .. (L"Conseil de vente à partir de %d jours relevés."):format(ns.Prices.ADVICE_DAYS) .. "|r")
end

-- Ouvre la tendance à côté du détail (ou de la fenêtre principale) ; recliquer le même objet la ferme.
function UI.ToggleTrend(r)
  local f = UI.trend or createTrend()
  if UI.trendItem and UI.trendItem.id == r.id and f:IsShown() then UI.HideTrend(); return end
  UI.trendItem = r
  closeWith(UI.lootFrame); closeWith(UI.dungeons)
  -- À côté de la fenêtre d'où vient le clic (détail, loots d'un boss, liste des donjons), sinon de GFT.
  local d
  for _, p in ipairs({ UI.detail or false, UI.lootFrame or false, UI.dungeons or false }) do
    if p and p:IsShown() then d = p; break end
  end
  f:ClearAllPoints()
  if d then
    if d.side == "left" then f:SetPoint("TOPRIGHT", d, "TOPLEFT", -4, 0) else f:SetPoint("TOPLEFT", d, "TOPRIGHT", 4, 0) end
  else
    UI.PlaceBeside(f, TREND_W)
  end
  T.HideTip()
  f:Show()
  UI.DrawTrend()
end

function Det.Init()
  ns.On("TOOLTIP_DATA_UPDATE", complete)
  ns.On("GET_ITEM_INFO_RECEIVED", complete)
  -- Les prix arrivent : la tendance ouverte suit.
  ns.On("GPH_UPDATE", function() if UI.trend and UI.trend:IsShown() then UI.DrawTrend() end end)
end
