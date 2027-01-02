-- UI.lua : la fenêtre (déplaçable, redimensionnable par ses bords), l'onglet Farming, l'historique, les options.
local _, ns = ...
local L, K = ns.L, ns.K
local UI = ns.Module("UI")
local T = ns.Theme

local HEADER_H = 58     -- onglets du haut, chrono + boutons, trait de progression
local EDGE = 6          -- épaisseur des bords « attrapables »
local PAD = 12          -- marge à gauche et à droite
local GOAL_H = 24       -- ligne de l'objectif d'or, sous les totaux
UI.MIN_W, UI.MIN_H, UI.MAX_W, UI.MAX_H = 300, 80, 900, 1100
UI.PRESETS = { mini = { 340, 80 }, normal = { 340, 560 }, grand = { 470, 820 } }

local TABS = { { key = "mobs", label = "Monstres" }, { key = "sources", label = "Récolte" },
               { key = "used", label = "Conso" }, { key = "history", label = "Historique" } }
local MUTED, GREEN, SEP
T.OnTheme(function() MUTED, GREEN, SEP = T.MUTED, T.GREEN, T.SEP end)

-- Date du jeu (« 12/12 18:40 » par défaut) ; « ? » si illisible.
local function dateText(t, fmt)
  local ok, s = pcall(_G.date or os.date, fmt or L"%d/%m %H:%M", t)
  return ok and s or "?"
end
UI.DateText = dateText

-- Prix en gris, sans les couleurs des pièces (prix HV vieux de plusieurs jours, prix non compté).
function UI.Grey(text) return MUTED .. text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r" end

-- Onglet du haut affiché : « farm », « dungeon » ou « craft ».
function UI.View()
  local v = ns.char.view
  return (v == "dungeon" or v == "craft") and v or "farm"
end

-- Bouton du chrono : agit sur l'onglet affiché. Un seul chrono tourne à la fois.
function UI.ToggleTimer()
  local S, view = ns.Session, UI.View()
  if not S.In(view, S.Get).running then
    if view ~= "dungeon" and ns.char.inDungeon then
      ns.Print(L"tu es en donjon : c'est l'onglet Donjon qui compte.")
      return
    elseif view == "dungeon" and not ns.char.inDungeon and S.In(view, S.State) == "stopped" then
      S.In(view, S.Get).hold = nil -- après un Annuler : le premier combat relance bien le chrono
      local how = ns.db.dungeonStart
      ns.Print(how == "enter" and L"entre dans un donjon : le chrono démarrera dès l'entrée."
        or how == "manual" and L"entre dans un donjon, puis clique sur Démarrer."
        or L"entre dans un donjon : le chrono démarrera au premier combat.")
      return
    end
    S.StartOnly(view)
    return
  end
  S.In(view, S.Pause)
end

local function savePoint(f)
  local point, _, relPoint, x, y = f:GetPoint()
  if point then ns.db.point = { point, relPoint, x, y } end
end

--------------------------------------------------------------------------------
-- Bords de redimensionnement : cliquer-glisser sur un bord ou un coin.
--------------------------------------------------------------------------------
local function frameSize(f)
  local w, h = f:GetWidth(), f:GetHeight()
  return type(w) == "number" and w or UI.PRESETS.normal[1], type(h) == "number" and h or UI.PRESETS.normal[2]
end

function UI.SaveSize()
  local w, h = frameSize(UI.frame)
  ns.db.width, ns.db.height = math.floor(w + 0.5), math.floor(h + 0.5)
end

-- Redimensionnement maison : la fenêtre suit exactement la souris.
-- (StartSizing de WoW fait « sauter » la fenêtre quand elle est ancrée au centre de l'écran.)
local function cursor(f)
  local x, y = _G.GetCursorPosition()
  local scale = f:GetEffectiveScale() or 1
  return x / scale, y / scale
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function UI.ResizeUpdate()
  local r = UI.resizing
  if not r then return end
  local f = UI.frame
  local x, y = cursor(f)
  local dx, dy = x - r.x, y - r.y
  local l, t, rt, b = r.left, r.top, r.right, r.bottom
  local p = r.point
  if p:find("LEFT") then l = l + dx end
  if p:find("RIGHT") then rt = rt + dx end
  if p:find("TOP") then t = t + dy end
  if p:find("BOTTOM") then b = b + dy end
  local w = clamp(rt - l, UI.MIN_W, UI.MAX_W)
  local h = clamp(t - b, UI.MIN_H, UI.MAX_H)
  if p:find("LEFT") then l = rt - w end   -- le bord opposé ne bouge pas
  if p:find("BOTTOM") then t = r.top elseif p:find("TOP") then t = b + h end
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", l, t)
  f:SetSize(w, h)
end

function UI.StartResize(point)
  local f = UI.frame
  if ns.db.locked or UI.resizing or UI.Frozen() then return end
  local x, y = cursor(f)
  local left, top = f:GetLeft(), f:GetTop()
  if not left or not top then return end
  local w, h = frameSize(f)
  UI.resizing = { point = point, x = x, y = y, left = left, top = top, right = left + w, bottom = top - h }
  f:SetScript("OnUpdate", UI.ResizeUpdate)
end

function UI.StopResize()
  if not UI.resizing then return end
  UI.ResizeUpdate()
  UI.resizing = nil
  local f = UI.frame
  f:SetScript("OnUpdate", nil)
  savePoint(f)
  UI.SaveSize()
  UI.Layout()
  UI.Refresh()
end

local function makeEdge(f, point)
  local e = _G.CreateFrame("Frame", nil, f)
  e:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
  e:EnableMouse(true)
  local corner = point:find("LEFT") and point:find("TOP") or point:find("LEFT") and point:find("BOTTOM")
    or point:find("RIGHT") and point:find("TOP") or point:find("RIGHT") and point:find("BOTTOM")
  if corner then
    e:SetSize(EDGE * 2, EDGE * 2)
    e:SetPoint(point, f, point, 0, 0)
  elseif point == "TOP" or point == "BOTTOM" then
    e:SetHeight(EDGE)
    e:SetPoint(point .. "LEFT", f, point .. "LEFT", EDGE * 2, 0)
    e:SetPoint(point .. "RIGHT", f, point .. "RIGHT", -EDGE * 2, 0)
  else
    e:SetWidth(EDGE)
    e:SetPoint("TOP" .. point, f, "TOP" .. point, 0, -EDGE * 2)
    e:SetPoint("BOTTOM" .. point, f, "BOTTOM" .. point, 0, EDGE * 2)
  end
  -- Liseré clair au survol : on voit qu'on peut tirer.
  local hl = e:CreateTexture(nil, "OVERLAY")
  hl:SetAllPoints(e)
  hl:SetColorTexture(1, 1, 1, 0.25)
  hl:Hide()
  e:SetScript("OnEnter", function() if not ns.db.locked then hl:Show() end end)
  e:SetScript("OnLeave", function() hl:Hide() end)
  e:SetScript("OnMouseDown", function(_, btn)
    if btn == "LeftButton" then UI.StartResize(point) end
  end)
  e:SetScript("OnMouseUp", function() UI.StopResize() end)
  return e
end

--------------------------------------------------------------------------------
-- Fond : couleur ou pierre selon le thème, opacité réglable (0 = transparent, 1 = plein).
--------------------------------------------------------------------------------
function UI.BgAlpha()
  local a = tonumber(ns.db.bgAlpha) or 0.75
  return math.max(0, math.min(1, a))
end

function UI.ApplyStyle()
  local a = UI.BgAlpha()
  T.ApplyFonts(a < 0.4) -- peu de fond : contour noir autour des lettres
  if UI.frame then T.Decorate(UI.frame, a) end
  for _, f in ipairs({ UI.lootFrame or false, UI.dungeons or false, UI.detail or false, UI.trend or false }) do if f then T.Decorate(f, a) end end
  for _, f in ipairs({ UI.options or false, UI.options2 or false, UI.welcome or false }) do if f then T.Decorate(f, 0.96, nil, true) end end
  for _, c in ipairs(UI.cards or {}) do T.PaintCard(c, a) end
end

-- a : 0..1
function UI.SetBgAlpha(a)
  a = math.max(0, math.min(1, tonumber(a) or 0.75))
  ns.db.bgAlpha = a
  UI.ApplyStyle()
  if UI.slider and not UI.syncing then
    UI.syncing = true
    UI.slider:SetValue(math.floor(a * 100 + 0.5))
    UI.syncing = false
  end
  if UI.sliderValue then UI.sliderValue:SetText((L"%d %%"):format(math.floor(a * 100 + 0.5))) end
end

-- Taille générale. Le coin en haut à gauche reste à sa place. En combat avec des portraits : après le combat.
function UI.SetScale(n)
  ns.db.scale = n
  local f = UI.frame
  if not f then return end
  if UI.Frozen() then UI.layoutLate = true; return end
  local old, left, top = f:GetScale() or 1, f:GetLeft(), f:GetTop()
  if old == n then return end
  f:SetScale(n)
  for _, p in ipairs({ UI.lootFrame or false, UI.dungeons or false, UI.detail or false, UI.trend or false }) do if p then p:SetScale(n) end end
  if left and top then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", left * old / n, top * old / n)
    savePoint(f)
  end
  UI.PlaceTargets()
end

--------------------------------------------------------------------------------
-- Panneau d'options (clic droit sur la fenêtre, bouton engrenage ou /gft options)
--------------------------------------------------------------------------------
function UI.CreateOptions()
  if UI.options then return UI.options end
  local o = _G.CreateFrame("Frame", "GPHOptions", _G.UIParent)
  UI.options = o
  o:SetSize(230, 494)
  o:SetFrameStrata("DIALOG")
  o:SetClampedToScreen(true)
  o:EnableMouse(true)
  o.bg = o:CreateTexture(nil, "BACKGROUND")
  o.bg:SetAllPoints(o)
  local title = T.Text(o, "Tab", T.gold)
  title:SetPoint("TOPLEFT", 14, -12)
  title:SetText("Options")
  T.Close(o, function() o:Hide() end):SetPoint("TOPRIGHT", -6, -6)

  UI.slider, UI.sliderValue = T.Slider(o, "GPHAlphaSlider", K"Fond", 40, 0, 100, 5)
  UI.slider:SetScript("OnValueChanged", function(_, v)
    if UI.syncing then return end
    UI.syncing = true
    UI.SetBgAlpha((tonumber(v) or 0) / 100)
    UI.syncing = false
  end)
  local clear = T.Button(o, "Transparent", 98, 20)
  clear:SetPoint("TOPLEFT", 14, -76)
  clear:SetScript("OnClick", function() UI.SetBgAlpha(0) end)
  local black = T.Button(o, "Opaque", 98, 20)
  black:SetPoint("TOPRIGHT", -14, -76)
  black:SetScript("OnClick", function() UI.SetBgAlpha(1) end)
  UI.optClear, UI.optBlack = clear, black

  local s, value = T.Slider(o, "GPHPortraitSlider", K"Portraits des boss", 112, UI.PORTRAIT_MIN, UI.PORTRAIT_MAX, 1)
  UI.portraitSlider = s
  s:SetValue(UI.PortraitSize())
  value:SetText(UI.PortraitSize())
  s:SetScript("OnValueChanged", function(_, v)
    UI.SetPortraitSize(v)
    value:SetText(UI.PortraitSize())
  end)

  -- Appliquée au relâchement : la fenêtre (et ce panneau à côté) ne bouge pas sous la souris.
  local sc, scValue = T.Slider(o, "GPHScaleSlider", K"Taille générale", 156, 60, 160, 5)
  UI.scaleSlider = sc
  local percent = math.floor((ns.db.scale or 1) * 100 + 0.5)
  sc:SetValue(percent)
  function UI.scaleText() scValue:SetText((L"%d %%"):format(percent)) end
  scValue:SetText((L"%d %%"):format(percent))
  sc:SetScript("OnValueChanged", function(_, v)
    percent = math.floor(v + 0.5)
    scValue:SetText((L"%d %%"):format(percent))
  end)
  sc:SetScript("OnMouseUp", function() UI.SetScale(percent / 100) end)

  local lang = T.Text(o, "Small", T.muted)
  lang:SetPoint("TOPLEFT", 14, -204)
  T.Say(lang, K"Langue")
  UI.langBtns = {}
  for i, k in ipairs({ "en", "fr" }) do
    local b = T.Button(o, k == "en" and "English" or "Français", 70, 20)
    b:SetPoint("TOPRIGHT", i == 1 and -88 or -14, -201)
    b:SetScript("OnClick", function() UI.SetLang(k) end)
    UI.langBtns[k] = b
  end

  local theme = T.Text(o, "Small", T.muted)
  theme:SetPoint("TOPLEFT", 14, -232)
  T.Say(theme, K"Thème")
  local names = {}
  for i, k in ipairs(T.KEYS) do names[i] = { k, T.NAMES[k] } end
  UI.themeMenu = T.Dropdown(o, 144, names, UI.SetTheme)
  UI.themeMenu:SetPoint("TOPRIGHT", -14, -228)
  UI.themeBtns = UI.themeMenu.items
  local goal = T.Text(o, "Small", T.muted)
  goal:SetPoint("TOPLEFT", 14, -258)
  T.Say(goal, K"Objectif d'or (po)")
  local eb = _G.CreateFrame("EditBox", "GPHGoalBox", o)
  UI.goalBox = eb
  eb:SetSize(70, 20)
  eb:SetPoint("TOPRIGHT", -14, -254)
  eb:SetAutoFocus(false)
  eb:SetNumeric(true)
  eb:SetMaxLetters(7)
  eb:SetFontObject("GPHFontBold")
  eb:SetJustifyH("CENTER")
  T.Plate(eb, "BACKGROUND", "card", T.dark, 0.85):SetAllPoints(eb)
  eb.box = T.Box(eb, "BORDER", 1)
  local function apply(self) UI.SetGoldGoal(tonumber(self:GetText()) or 0); self:ClearFocus() end
  eb:SetScript("OnEnterPressed", apply)
  eb:SetScript("OnEditFocusLost", function(self) UI.SetGoldGoal(tonumber(self:GetText()) or 0) end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  UI.Tooltip(eb, K"Or à gagner pendant la session (chaque onglet a la sienne). Vide ou 0 : pas d'objectif.")

  local junk = T.Text(o, "Small", T.muted)
  junk:SetPoint("TOPLEFT", 14, -286)
  T.Say(junk, K"Vendre les gris")
  UI.junkBtn = T.Button(o, "On", 70, 20)
  UI.junkBtn:SetPoint("TOPRIGHT", -14, -282)
  UI.junkBtn:SetScript("OnClick", function() UI.SetSellJunk(not ns.db.sellJunk) end)
  UI.Tooltip(UI.junkBtn, function() return L"Vend les objets gris en ouvrant un marchand (Maj : pas cette fois)." .. ns.Junk.OwnerText() end)

  -- Scan de l'HV par GFT lui-même : aucun autre addon nécessaire.
  local ah = T.Text(o, "Small", T.muted)
  ah:SetPoint("TOPLEFT", 14, -342)
  T.Say(ah, K"Scanner l'HV")
  UI.scanBtn = T.Button(o, K"Maintenant", 80, 20)
  UI.scanBtn:SetPoint("TOPRIGHT", -62, -338)
  UI.scanBtn:SetScript("OnClick", function()
    local why = ns.Prices.Scan()
    if why then ns.Print(why) end
  end)
  UI.Tooltip(UI.scanBtn, function() return ns.Prices.ScanText() end)
  UI.autoScanBtn = T.Button(o, "Auto", 44, 20)
  UI.autoScanBtn:SetPoint("TOPRIGHT", -14, -338)
  UI.autoScanBtn:SetScript("OnClick", function() ns.db.autoScan = not ns.db.autoScan; UI.MarkChoices() end)
  UI.Tooltip(UI.autoScanBtn, K"Scanne tout l'HV à chaque ouverture (au plus toutes les 15 min). Coupé si Auctionator le fait déjà.")

  -- D'où viennent ces prix : Auctionator (pris tout seuls s'il est installé) ou GFT.
  local from = T.Text(o, "Small", T.muted)
  from:SetPoint("TOPLEFT", 14, -314)
  T.Say(from, K"Prix de l'HV")
  UI.sourceBtns = {}
  for i, k in ipairs({ "auctionator", "gft" }) do
    local b = T.Button(o, i == 1 and "Auctionator" or "GFT", i == 1 and 80 or 44, 20)
    b:SetPoint("TOPRIGHT", i == 1 and -62 or -14, -310)
    b:SetScript("OnClick", function()
      if k == "auctionator" and not ns.Prices.HasAuctionator() then
        ns.Print(L"Auctionator n'est pas installé : les prix viennent de GFT.")
        return
      end
      ns.Prices.SetSource(k)
      UI.MarkChoices()
    end)
    UI.sourceBtns[k] = b
  end
  UI.Tooltip(UI.sourceBtns.auctionator, function()
    if not ns.Prices.HasAuctionator() then return L"Auctionator n'est pas installé : les prix viennent de GFT." end
    return L"Prend tout seul les prix d'Auctionator." .. "\n" .. (ns.Prices.AuctionatorScans()
      and L"Auctionator scanne l'HV lui-même." or L"Son scan automatique est coupé : GFT scanne à sa place (bouton Auto).")
  end)
  UI.Tooltip(UI.sourceBtns.gft, K"Seulement les prix relevés par GFT, même si Auctionator est installé.")

  -- Rares : le son qui prévient (clic : suivant, joué pour l'essayer) et la tête de mort au-dessus d'eux.
  local rs = T.Text(o, "Small", T.muted)
  rs:SetPoint("TOPLEFT", 14, -370)
  T.Say(rs, K"Son des rares")
  UI.rareSoundBtn = T.Button(o, "", 120, 20)
  UI.rareSoundBtn:SetPoint("TOPRIGHT", -14, -366)
  UI.rareSoundBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  UI.rareSoundBtn:SetScript("OnClick", function(_, btn) ns.Rares.Cycle(btn == "RightButton" and -1 or 1); UI.MarkChoices() end)
  UI.Tooltip(UI.rareSoundBtn, K"Joué quand un rare apparaît. Clic : son suivant (il est joué pour l'essayer). Clic droit : précédent.")
  local sk = T.Text(o, "Small", T.muted)
  sk:SetPoint("TOPLEFT", 14, -398)
  T.Say(sk, K"Tête de mort sur les rares")
  UI.rareSkullBtn = T.Button(o, "On", 50, 20)
  UI.rareSkullBtn:SetPoint("TOPRIGHT", -14, -394)
  UI.rareSkullBtn:SetScript("OnClick", function() ns.Rares.SetSkull(ns.db.rareSkull == false); UI.MarkChoices() end)
  local ds = T.Text(o, "Small", T.muted)
  ds:SetPoint("TOPLEFT", 14, -426)
  T.Say(ds, K"Chrono de donjon")
  UI.dungeonStartBtn = T.Button(o, "", 88, 20)
  UI.dungeonStartBtn:SetPoint("TOPRIGHT", -14, -422)
  UI.dungeonStartBtn:SetScript("OnClick", function()
    ns.db.dungeonStart = ({ combat = "enter", enter = "manual" })[ns.db.dungeonStart or "combat"] or "combat"
    UI.MarkChoices()
  end)
  UI.Tooltip(UI.dungeonStartBtn, K"Quand le chrono Donjon démarre : au premier combat (l'attente du groupe ne compte pas), dès l'entrée, ou à la main avec Démarrer. Il s'arrête en sortant du donjon.")
  UI.Tooltip(UI.rareSkullBtn, K"Une tête de mort au-dessus du rare, sans le cibler. Visible par toi seul : la vraie marque du jeu demande un clic.")

  -- Second volet, collé au premier : prix, affichages à l'écran, minicarte.
  local p = _G.CreateFrame("Frame", "GPHOptions2", o)
  UI.options2 = p
  p:SetSize(230, 494)
  p:EnableMouse(true)
  p.bg = p:CreateTexture(nil, "BACKGROUND")
  p.bg:SetAllPoints(p)
  local title2 = T.Text(p, "Tab", T.gold)
  title2:SetPoint("TOPLEFT", 14, -12)
  T.Say(title2, K"Prix et affichages")

  -- Source des prix, puis une règle par qualité (Défaut = suit la source)
  local src = T.Text(p, "Small", T.muted)
  src:SetPoint("TOPLEFT", 14, -44)
  T.Say(src, K"Source")
  UI.modeBtns = {}
  for i, m in ipairs({ { "auto", "Auto" }, { "ah", K"HV" }, { "vendor", K"PNJ" } }) do
    local b = T.Button(p, m[2], i == 3 and 52 or 40, 20) -- « Vendor » est plus long
    b:SetPoint("TOPRIGHT", i == 3 and -14 or -70 - (2 - i) * 44, -40)
    b:SetScript("OnClick", function() ns.Prices.SetMode(m[1]); UI.MarkChoices() end)
    UI.modeBtns[m[1]] = b
  end
  UI.Tooltip(UI.modeBtns.auto, K"Auto : le plus élevé entre le prix HV et le prix PNJ")
  local per = T.Text(p, "Tiny", T.muted)
  per:SetPoint("TOPLEFT", 14, -68)
  T.Say(per, K"Par qualité (Défaut : suit la source)")
  UI.ruleBtns = {}
  for i, g in ipairs(ns.Prices.GROUPS) do
    local y = -82 - (i - 1) * 24
    local label = T.Text(p, "Small", g.color)
    label:SetPoint("TOPLEFT", 14, y - 4)
    T.Say(label, g.label)
    local b = T.Button(p, K"Défaut", 70, 20)
    b:SetPoint("TOPRIGHT", -14, y)
    b:SetScript("OnClick", function()
      local cur = (ns.db.priceRules or {})[g.key]
      ns.Prices.SetRule(g.key, ({ [""] = "ah", ah = "vendor", vendor = nil })[cur or ""])
      UI.MarkChoices()
    end)
    UI.Tooltip(b, K"Clic : Défaut, puis HV, puis PNJ")
    UI.ruleBtns[g.key] = b
  end

  -- Affichages à l'écran : un interrupteur par ligne
  local hud = T.Text(p, "Small", T.gold)
  hud:SetPoint("TOPLEFT", 14, -212)
  T.Say(hud, K"À l'écran")
  UI.hudBtns = {}
  local H = ns.Hud
  local rows = {
    { "feed", K"Fil de butin", K"Chaque objet ou pièce ramassé s'affiche puis s'efface.", function(on) ns.db.feed = on end },
    { "hideToasts", K"Masquer le butin du jeu", K"Avec le fil de butin : plus d'annonces d'objets obtenus du jeu, seulement le fil de GFT.", function(on) ns.db.hideToasts = on end },
    { "combatTimer", K"Chrono de combat", K"Temps passé en combat, au millième.", function(on) ns.db.combatTimer = on end },
    { "gatherTimer", K"Chrono de récolte", K"Durée de chaque dépeçage, minage ou cueillette.", function(on) ns.db.gatherTimer = on end },
    { "minimap", K"Bouton de la minicarte", K"Clic : fenêtre, clic droit : options. Glisser pour le déplacer.", function(on) H.SetMinimap(on) end },
  }
  for i, r in ipairs(rows) do
    local y = -230 - (i - 1) * 24
    local label = T.Text(p, "Small", T.muted)
    label:SetPoint("TOPLEFT", 14, y - 4)
    T.Say(label, r[2])
    local b = T.Button(p, "On", 50, 20)
    b:SetPoint("TOPRIGHT", -14, y)
    b:SetScript("OnClick", function() r[4](not (ns.db[r[1]] ~= false and ns.db[r[1]])); UI.MarkChoices() end)
    UI.Tooltip(b, r[3])
    UI.hudBtns[r[1]] = b
  end
  local life = T.Text(p, "Small", T.muted)
  life:SetPoint("TOPLEFT", 14, -354)
  T.Say(life, K"Durée du fil")
  UI.feedTimeBtn = T.Button(p, "5 s", 50, 20)
  UI.feedTimeBtn:SetPoint("TOPRIGHT", -14, -350)
  UI.feedTimeBtn:SetScript("OnClick", function()
    ns.db.feedTime = ({ [3] = 5, [5] = 8, [8] = 12 })[ns.db.feedTime or 5] or 3
    UI.MarkChoices()
  end)
  UI.Tooltip(UI.feedTimeBtn, K"Clic : 3, 5, 8 ou 12 secondes")
  UI.placeBtn = T.Button(p, K"Placer les affichages", 202, 22)
  UI.placeBtn:SetPoint("TOPLEFT", 14, -382)
  UI.placeBtn:SetScript("OnClick", function() H.SetEditing(not H.editing); UI.MarkChoices() end)
  UI.Tooltip(UI.placeBtn, K"Montre le fil et les chronos : glisse-les où tu veux, puis re-clique.")
  local reset = T.Button(p, K"Position par défaut", 202, 20)
  reset:SetPoint("TOPLEFT", 14, -410)
  reset:SetScript("OnClick", function() H.ResetPositions() end)

  UI.tutoBtn = T.Button(o, K"Revoir le tutoriel", 202, 22)
  UI.tutoBtn:SetPoint("TOPLEFT", 14, -458)
  UI.tutoBtn:SetScript("OnClick", function() o:Hide(); UI.StartTour() end)

  o:Hide()
  UI.MarkChoices()
  UI.SetBgAlpha(UI.BgAlpha())
  return o
end

-- Bouton du thème et de la langue en cours mis en avant (options et fenêtre de bienvenue).
function UI.MarkChoices()
  for _, d in ipairs({ { UI.langBtns, ns.Lang() }, { UI.themeBtns, T.key } }) do
    for k, b in pairs(d[1] or {}) do b:SetTint(k == d[2] and T.gold or nil) end
  end
  if UI.junkBtn then
    local other = ns.Junk.Owner()
    T.Say(UI.junkBtn, other and "Off" or ns.db.sellJunk and "On" or "Off")
    UI.junkBtn:SetTint(ns.db.sellJunk and not other and T.gold or nil)
    local g = ns.db.goldGoal or 0
    if UI.goalBox and not (UI.goalBox.HasFocus and UI.goalBox:HasFocus()) then UI.goalBox:SetText(g > 0 and tostring(g) or "") end
    if UI.goalBox then T.PaintBox(UI.goalBox.box, T.line, 0.3) end
  end
  if UI.autoScanBtn then UI.autoScanBtn:SetTint(ns.db.autoScan and T.gold or nil) end
  for k, b in pairs(UI.sourceBtns or {}) do
    b:SetTint(k == ns.Prices.Source() and T.gold or nil)
    b:SetAlpha((k == "gft" or ns.Prices.HasAuctionator()) and 1 or 0.45)
  end
  local mode = ns.db.priceMode or "auto"
  for k, b in pairs(UI.modeBtns or {}) do b:SetTint(k == mode and T.gold or nil) end
  for k, b in pairs(UI.ruleBtns or {}) do
    local r = (ns.db.priceRules or {})[k]
    T.Say(b, r == "ah" and K"HV" or r == "vendor" and K"PNJ" or K"Défaut")
    b:SetTint(r and T.gold or nil)
  end
  if UI.MarkPriceHeader then UI.MarkPriceHeader() end
  for k, b in pairs(UI.hudBtns or {}) do
    local on = ns.db[k] and true or false
    T.Say(b, on and "On" or "Off")
    b:SetTint(on and T.gold or nil)
  end
  if UI.feedTimeBtn then UI.feedTimeBtn:SetText((ns.db.feedTime or 5) .. " s") end
  if UI.rareSoundBtn then
    local snd = ns.Rares.Current()
    T.Say(UI.rareSoundBtn, snd and snd.name or "Aucun")
    UI.rareSoundBtn:SetTint(ns.Rares.Current() and T.gold or nil)
  end
  if UI.dungeonStartBtn then
    local how = ns.db.dungeonStart
    T.Say(UI.dungeonStartBtn, how == "enter" and "À l'entrée" or how == "manual" and "Manuel" or "Au 1er combat")
    UI.dungeonStartBtn:SetTint(T.gold)
  end
  if UI.rareSkullBtn then
    local on = ns.db.rareSkull ~= false
    T.Say(UI.rareSkullBtn, on and "On" or "Off")
    UI.rareSkullBtn:SetTint(on and T.gold or nil)
  end
  if UI.placeBtn then UI.placeBtn:SetTint(ns.Hud.editing and T.gold or nil) end
  if UI.scanBtn then UI.scanBtn:SetTint(ns.Prices.atAH and not ns.Prices.scan and T.gold or nil) end
  if UI.MarkWelcome then UI.MarkWelcome() end
end

-- Objectif d'or de la session (pièces d'or, 0 = off) : barre de progression sous les totaux, en Farming et en Donjon.
function UI.SetGoldGoal(n)
  n = math.max(0, math.floor(tonumber(n) or 0))
  if n == ns.db.goldGoal then return end
  ns.db.goldGoal = n
  for _, v in ipairs(ns.Session.MODES) do ns.Session.In(v, function() ns.Session.Get().targetAlerted = false end) end
  UI.MarkChoices()
  UI.Layout()
  UI.Refresh()
end

function UI.SetSellJunk(v)
  ns.db.sellJunk = v and true or false
  UI.MarkChoices()
end

-- Thème et langue changent en direct, sans recharger l'interface.
function UI.SetTheme(key)
  ns.db.theme = T.THEMES[key] and key or "modern"
  T.SetTheme(ns.db.theme)
  UI.ApplyStyle()
  UI.MarkChoices()
  UI.Refresh()
end

function UI.SetLang(k)
  ns.db.lang = k
  T.SayAll()
  UI.MarkChoices()
  if UI.slider then UI.SetBgAlpha(UI.BgAlpha()); UI.scaleText() end
  UI.HideDetail() -- écrite dans l'ancienne langue : elle se rouvre dans la nouvelle
  UI.tileCount = nil
  UI.Refresh()
  if UI.lootFrame then UI.DrawBossLoot() end
end

-- À droite de GFT, ou à gauche s'il n'y a pas la place.
function UI.PlaceBeside(f, width)
  local right, screen = UI.frame:GetRight(), _G.UIParent:GetWidth()
  local gap = T.key == "classic" and 18 or 6 -- place pour la bordure de métal
  f:ClearAllPoints()
  if type(right) == "number" and type(screen) == "number" and right * (ns.db.scale or 1) + width > screen then
    f:SetPoint("TOPRIGHT", UI.frame, "TOPLEFT", -gap, 0)
    return "left"
  else
    f:SetPoint("TOPLEFT", UI.frame, "TOPRIGHT", gap, 0)
    return "right"
  end
end

function UI.ToggleOptions()
  local o = UI.CreateOptions()
  if o:IsShown() then o:Hide(); return end
  UI.HideDungeons()
  local side = UI.PlaceBeside(o, 236 + 234)
  local p = UI.options2
  p:ClearAllPoints()
  local gap = T.key == "classic" and 14 or 4
  if side == "left" then p:SetPoint("TOPRIGHT", o, "TOPLEFT", -gap, 0) else p:SetPoint("TOPLEFT", o, "TOPRIGHT", gap, 0) end
  o:Show()
end

--------------------------------------------------------------------------------
-- Création
--------------------------------------------------------------------------------
-- Carte : petit titre gris, grande valeur.
local function makeCard(parent, label, color)
  local c = _G.CreateFrame("Frame", nil, parent)
  c.bg, c.ring = T.Plate(c, "BACKGROUND", "card"), T.Plate(c, "BORDER", "card", nil, nil, true)
  c.bg:SetAllPoints(c)
  c.ring:SetAllPoints(c)
  c.side = T.Fill(c, "BORDER", T.line, 1) -- filet à gauche (Obsidienne)
  c.side:SetPoint("TOPLEFT", 0, -6)
  c.side:SetPoint("BOTTOMLEFT", 0, 0)
  c.side:SetWidth(3)
  c.label = T.Text(c, "Tiny", T.muted)
  c.label:SetPoint("TOPLEFT", 9, -5)
  T.Say(c.label, label)
  c.value = T.Text(c, "Big", color)
  c.value:SetPoint("TOPLEFT", 9, -18)
  c.note = T.Text(c, "Tiny", T.muted) -- à droite du titre
  c.note:SetPoint("TOPRIGHT", -9, -5)
  return c
end

function UI.Tooltip(b, text)
  b:SetScript("OnEnter", function(self)
    if not _G.GameTooltip then return end
    _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
    _G.GameTooltip:SetText(type(text) == "function" and text() or L(text))
    _G.GameTooltip:Show()
  end)
  b:SetScript("OnLeave", T.HideTip)
end

function UI.Create()
  if UI.frame then return UI.frame end
  local f = _G.CreateFrame("Frame", "GPHFrame", _G.UIParent)
  UI.frame = f
  f.isMain = true -- décor en plus (blason de classe, petit murloc)
  f:SetSize(ns.db.width or UI.PRESETS.normal[1], ns.db.height or UI.PRESETS.normal[2])
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:SetResizable(true)
  if f.SetResizeBounds then
    f:SetResizeBounds(UI.MIN_W, UI.MIN_H, UI.MAX_W, UI.MAX_H)
  else
    if f.SetMinResize then f:SetMinResize(UI.MIN_W, UI.MIN_H) end
    if f.SetMaxResize then f:SetMaxResize(UI.MAX_W, UI.MAX_H) end
  end
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not ns.db.locked and not UI.Frozen() then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePoint(self); UI.PlaceTargets() end)
  UI.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg = UI.bg
  UI.bg:SetAllPoints(f)
  f:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then UI.ToggleOptions() end end)
  local p = ns.db.point
  if type(p) == "table" and p[1] then
    f:SetPoint(p[1], _G.UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else
    f:SetPoint("CENTER", _G.UIParent, "CENTER", 300, 0)
  end
  f:SetScale(ns.db.scale or 1)

  -- Tout en haut : Farming | Donjon | Métiers, puis l'engrenage et la croix
  UI.views = { farm = T.Tab(f, "Farming", T.gold, true), dungeon = T.Tab(f, K"Donjon", T.violet, true), craft = T.Tab(f, K"Métiers", T.green, true) }
  UI.viewBar = T.TabBar(f)
  UI.viewBar:SetPoint("TOPLEFT", UI.views.farm, "TOPLEFT", 0, 0)
  UI.viewBar:SetPoint("BOTTOMRIGHT", UI.views.craft, "BOTTOMRIGHT", 0, 0)
  UI.views.farm:SetPoint("TOPLEFT", PAD, -6)
  UI.views.dungeon:SetPoint("LEFT", UI.views.farm, "RIGHT", 0, 0)
  UI.views.craft:SetPoint("LEFT", UI.views.dungeon, "RIGHT", 0, 0)
  for _, v in ipairs(ns.Session.MODES) do UI.views[v]:SetScript("OnClick", function() UI.SetView(v) end) end
  UI.state = T.Text(f, "Small")
  UI.state:SetPoint("LEFT", UI.views.craft, "RIGHT", 7, 0)
  local close = T.Close(f, function() UI.Hide() end)
  close:SetPoint("TOPRIGHT", -8, -7)
  UI.closeBtn = close
  local gear = _G.CreateFrame("Button", nil, f)
  gear:SetSize(16, 16)
  gear:SetPoint("RIGHT", close, "LEFT", -8, 0) -- espace net avec la croix
  local cog = gear:CreateTexture(nil, "ARTWORK")
  cog:SetAllPoints(gear)
  cog:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  cog:SetDesaturated(true)
  gear:SetAlpha(0.75)
  gear:SetScript("OnEnter", function(self) self:SetAlpha(1) end)
  gear:SetScript("OnLeave", function(self) self:SetAlpha(0.75) end)
  gear:SetScript("OnClick", function() UI.ToggleOptions() end)
  UI.gear = gear
  -- Flèche : tous les donjons, dans un panneau à côté
  local arrow = _G.CreateFrame("Button", nil, f)
  UI.arrow = arrow
  arrow:SetSize(18, 18)
  arrow:SetPoint("RIGHT", gear, "LEFT", -4, 0)
  arrow.tex = arrow:CreateTexture(nil, "ARTWORK")
  arrow.tex:SetAllPoints(arrow)
  arrow.tex:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  T.Fill(arrow, "HIGHLIGHT", T.line, 0.15):SetAllPoints(arrow)
  arrow:SetScript("OnClick", function() UI.ToggleDungeons() end)
  UI.Tooltip(arrow, K"Tous les donjons")

  -- Chrono + boutons
  UI.timer = T.Text(f, "Timer")
  UI.timer:SetPoint("LEFT", f, "TOPLEFT", PAD, -42)
  UI.resetBtn = T.Button(f, "Reset", 44, 20)
  UI.resetBtn:SetPoint("TOPRIGHT", -PAD, -32)
  UI.resetBtn:SetScript("OnClick", function() UI.ConfirmReset(UI.View(), UI.View() == "dungeon") end)
  UI.Tooltip(UI.resetBtn, function()
    return UI.View() == "dungeon" and L"Enregistre la session et réinitialise le donjon dans le jeu" or L"Termine et enregistre dans l'historique"
  end)
  -- Onglet Donjon : le même, sans toucher au donjon du jeu
  UI.resetOnlyBtn = T.Button(f, "Reset GFT", 68, 17)
  UI.resetOnlyBtn:SetPoint("RIGHT", arrow, "LEFT", -5, 0)
  UI.resetOnlyBtn:SetScript("OnClick", function() UI.ConfirmReset("dungeon") end)
  UI.Tooltip(UI.resetOnlyBtn, K"Enregistre la session, sans réinitialiser le donjon dans le jeu")
  UI.cancelBtn = T.Button(f, K"Annuler", 54, 20)
  UI.cancelBtn:SetPoint("RIGHT", UI.resetBtn, "LEFT", -4, 0)
  UI.cancelBtn:SetScript("OnClick", function() UI.ConfirmCancel(UI.View()) end)
  UI.Tooltip(UI.cancelBtn, K"Remet à zéro sans enregistrer")
  UI.startBtn = T.Button(f, K"Démarrer", 66, 20)
  UI.startBtn:SetPoint("RIGHT", UI.cancelBtn, "LEFT", -4, 0)
  UI.startBtn:SetScript("OnClick", function() UI.ToggleTimer() end)

  -- Trait de progression : objectif de temps (Farming) ou boss tués (Donjon)
  UI.track, UI.progress = T.Bar(f, 4)
  UI.track:SetPoint("TOPLEFT", PAD, -56)
  UI.track:SetPoint("TOPRIGHT", -PAD, -56)
  UI.pips = {} -- à la place du trait en Donjon, selon le thème : une case par boss

  -- Totaux : nom du donjon, deux cartes, puis les petites valeurs en colonnes
  local st = _G.CreateFrame("Frame", nil, f)
  UI.stats, UI.tiles, UI.tileData = st, {}, {}
  st:SetPoint("TOPLEFT", PAD, -(HEADER_H + 4))
  st.count = T.Text(st, "Bold", T.muted)
  st.count:SetPoint("TOPRIGHT", -1, -1)
  st.place = T.Text(st, "Tab", T.violet)
  st.place:SetPoint("TOPLEFT", 1, 0)
  if st.place.SetWordWrap then st.place:SetWordWrap(false) end
  UI.gphCard, UI.totalCard = makeCard(st, K"Or / heure", T.green), makeCard(st, "Total")
  UI.cards = { UI.gphCard, UI.totalCard }
  UI.spark = T.Spark(UI.gphCard) -- courbe de l'or par heure
  UI.spark:SetPoint("TOPRIGHT", -8, -4)
  UI.spark:SetHeight(14)
  -- Objectif d'or : texte, temps estimé, barre
  local g = _G.CreateFrame("Frame", nil, st)
  UI.goalRow = g
  g:SetHeight(GOAL_H)
  g.text = T.Text(g, "Tiny", T.muted)
  g.text:SetPoint("TOPLEFT", 8, -1)
  g.eta = T.Text(g, "Tiny", T.muted)
  g.eta:SetPoint("TOPRIGHT", -8, -1)
  g.track, g.fill = T.Bar(g, 4)
  g.track:SetPoint("BOTTOMLEFT", 8, 3)
  g.track:SetPoint("BOTTOMRIGHT", -8, 3)
  g:Hide()
  -- Résumé d'une ligne (fenêtre compacte)
  UI.mini = T.Text(f, "Bold")
  UI.mini:SetPoint("TOPLEFT", PAD, -(HEADER_H + 3))

  -- « Objets ramassés » : un clic sur la ligne replie / déplie la liste
  local lc = _G.CreateFrame("Button", nil, f)
  UI.lootCheck = lc
  lc:SetHeight(20)
  T.Plate(lc, "HIGHLIGHT", "small", T.line, 0.10):SetAllPoints(lc)
  lc.sign = T.Text(lc, "Tab", T.gold)
  lc.sign:SetPoint("CENTER", lc, "LEFT", 9, 0)
  lc.label = T.Text(lc, "Tab")
  lc.label:SetPoint("LEFT", 18, 0)
  T.Say(lc.label, K"Objets ramassés")
  -- En-têtes HV / PNJ cliquables : choisit la source des prix (re-clic : Auto).
  local function head(mode, label, x)
    local b = _G.CreateFrame("Button", nil, lc)
    b:SetSize(34, 18)
    b:SetPoint("RIGHT", x + 10, 0)
    b.text = T.Text(b, "Tiny", T.muted)
    b.text:SetPoint("RIGHT", -10, 0)
    T.Say(b.text, label)
    b:SetScript("OnClick", function()
      ns.Prices.SetMode((ns.db.priceMode or "auto") == mode and "auto" or mode)
      UI.MarkChoices()
      ns.Print(L"prix : " .. ns.Prices.ModeText() .. ".")
    end)
    UI.Tooltip(b, function() return L"Prix : " .. ns.Prices.ModeText() .. "\n" .. L"HV : prix net, les 5 % gardés par l'HV déduits." .. "\n" .. L"Clic : n'utiliser que cette colonne (re-clic : Auto)" end)
    return b
  end
  lc.pnjBtn, lc.hvBtn = head("vendor", K"PNJ", -14), head("ah", K"HV", -86)
  lc.pnj, lc.hv = lc.pnjBtn.text, lc.hvBtn.text
  function UI.MarkPriceHeader()
    local mode = ns.db.priceMode or "auto"
    T.Color(lc.hv, mode == "ah" and T.gold or T.muted)
    T.Color(lc.pnj, mode == "vendor" and T.gold or T.muted)
  end
  UI.MarkPriceHeader()
  lc:SetScript("OnClick", function() UI.SetShowLoot(ns.db.showLoot == false) end)
  UI.lootScroll = T.List(f, "GPHLootScroll", 72)

  -- Onglets du bas + liste
  UI.tabs, UI.tabBar = {}, T.TabBar(f)
  for i, t in ipairs(TABS) do
    local b = T.Tab(f, t.label, T.gold)
    b:SetScript("OnClick", function() ns.db.tab = t.key; UI.Layout(); UI.Refresh() end)
    UI.tabs[t.key] = b
    UI.tabs[i] = b
  end
  UI.histScroll = T.List(f, "GPHHistoryScroll", 92)
  UI.histRows = UI.histScroll.rows
  UI.bottomScroll = T.List(f, "GPHScrollFrame", 72)

  UI.CreateDungeon(f)
  UI.CreateCraft(f)

  -- Bords et coins redimensionnables + poignée visible en bas à droite
  UI.edges = {}
  for _, pt in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    UI.edges[pt] = makeEdge(f, pt)
  end
  local grip = UI.edges.BOTTOMRIGHT:CreateTexture(nil, "ARTWORK")
  grip:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetSize(12, 12)
  grip:SetPoint("BOTTOMRIGHT", -1, 1)
  grip:SetDesaturated(true)
  grip:SetAlpha(0.6)

  UI.ApplyStyle()
  f:SetScript("OnSizeChanged", function() UI.Layout() end)
  f:SetScript("OnShow", function() UI.Refresh() end)
  UI.Layout()
  return f
end

--------------------------------------------------------------------------------
-- Disposition selon la taille de la fenêtre
--------------------------------------------------------------------------------
local function showAll(list, show)
  for _, x in ipairs(list) do if show then x:Show() else x:Hide() end end
end

local CARD_H, TILE_H, PLACE_H = 43, 29, 20

local function getTile(i)
  local t = UI.tiles[i]
  if t then return t end
  t = _G.CreateFrame("Frame", nil, UI.stats)
  t.label = T.Text(t, "Tiny", T.muted)
  t.label:SetPoint("TOPLEFT", 0, 0)
  t.value = T.Text(t, "Bold")
  t.value:SetPoint("TOPLEFT", 0, -13)
  UI.tiles[i] = t
  return t
end

-- Case « Net » : gagné - consommables, à droite du titre. Fenêtre étroite : sans les pièces d'argent, puis le coût seul, puis rien.
local function gold(c) return ns.FormatMoney(c >= 10000 and math.floor(c / 10000) * 10000 or c, true) end
function UI.FitNet(gained, cost)
  local c = UI.totalCard
  if gained then c.gained, c.cost = gained, cost end
  gained, cost = c.gained, c.cost or 0
  if cost <= 0 then c.note:SetText(""); return end
  local minus = T.RED .. " - "
  local room = (c:GetWidth() or 0) - 26 - (c.label:GetStringWidth() or 0)
  for _, text in ipairs({ ns.FormatMoney(gained, true) .. minus .. ns.FormatMoney(cost, true) .. "|r", gold(gained) .. minus .. gold(cost) .. "|r", T.RED .. "- " .. gold(cost) .. "|r", "" }) do
    c.note:SetText(text)
    if (c.note:GetStringWidth() or 0) <= room then return end
  end
end

-- Place les totaux, renvoie leur hauteur.
local function layoutStats(w)
  local st = UI.stats
  local y = 0
  if UI.View() == "dungeon" then
    st.place:Show(); st.count:Show()
    y = PLACE_H
  else
    st.place:Hide(); st.count:Hide()
  end
  st.place:SetWidth(w - 90)
  local half = math.floor((w - 6) / 2)
  for i, c in ipairs(UI.cards) do
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", (i - 1) * (half + 6), -y)
    c:SetSize(half, CARD_H)
  end
  UI.spark:SetWidth(math.max(40, math.min(160, half - 78)))
  UI.FitNet()
  y = y + CARD_H + 5
  local n = math.max(5, #UI.tileData)
  local cols = math.max(3, math.min(n, math.floor(w / 100)))
  local tw = math.floor((w - 8) / cols)
  for i = 1, n do
    local t = getTile(i)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", 8 + ((i - 1) % cols) * tw, -(y + math.floor((i - 1) / cols) * TILE_H))
    t:SetSize(tw - 4, TILE_H)
    t.value:SetWidth(tw - 4)
  end
  y = y + math.ceil(n / cols) * TILE_H
  local g = UI.goalRow
  g:ClearAllPoints()
  if (ns.db.goldGoal or 0) > 0 then -- Farming et Donjon : chacun sa session, même objectif
    g:SetPoint("TOPLEFT", 0, -(y + 2))
    g:SetWidth(w)
    g:Show()
    y = y + GOAL_H + 2
  else
    g:Hide()
  end
  st:SetSize(w, y)
  return y
end

function UI.IsCompact()
  return UI.mode == "compact"
end

-- Les trois onglets du haut et « Reset GFT » : tout tient sur une ligne, même fenêtre étroite.
local NARROW = { farm = 58, dungeon = 61, craft = 59 } -- le mot le plus long fait 57 pixels (« Dungeon »)
function UI.FitViews(w)
  for _, v in ipairs(ns.Session.MODES) do UI.views[v]:SetWidth(w < 320 and NARROW[v] or w < 352 and 61 or 64) end
  local b = UI.resetOnlyBtn
  b:SetText(w < 340 and "GFT" or "Reset GFT")
  b:SetWidth(w < 320 and 30 or w < 340 and 36 or w < 352 and 62 or 68)
  if w < 328 then UI.state:Hide() else UI.state:Show() end -- « en pause » toucherait la flèche
end

-- Place les blocs dans la hauteur disponible ; ce qui ne tient pas est caché (jamais hors de la fenêtre).
-- Ordre de priorité : chrono, totaux, « Objets ramassés » + sa liste, onglets + leur liste.
local SECTION_MIN = 40 -- hauteur minimale utile d'une liste
function UI.Layout()
  local f = UI.frame
  if not f or not UI.edges then return end
  local w, h = frameSize(f)
  local inner = w - 2 * PAD
  local all = { UI.stats, UI.mini, UI.lootCheck, UI.lootScroll, UI.bottomScroll, UI.histScroll, UI.bossPane, UI.resetBar, UI.tabBar }
  for _, b in ipairs(UI.dungeonTabs) do all[#all + 1] = b end
  for _, b in ipairs(UI.craftTabs) do all[#all + 1] = b end
  for _, b in ipairs(UI.tabs) do all[#all + 1] = b end
  showAll(all, false)
  UI.FitViews(w)
  UI.mini:SetWidth(inner)
  T.FitDecor(f)
  local top = HEADER_H + 4 + layoutStats(inner) + 4
  if h < top + 6 then
    UI.mode = "compact"
    UI.mini:Show()
    UI.used = HEADER_H + 16
    UI.PlaceTargets()
    return
  end
  UI.stats:Show()
  if UI.View() == "dungeon" then UI.LayoutDungeon(w, h, top); return end
  if UI.View() == "craft" then UI.LayoutCraft(w, h, top); return end
  local y = top
  local avail = h - y - 10
  local showLoot = ns.db.showLoot ~= false
  local lootNeed = showLoot and SECTION_MIN or 0
  local tabsNeed = 26 + SECTION_MIN
  local lootH, bottomH = 0, 0
  local history = ns.db.tab == "history"
  if history then
    -- L'historique prend toute la place : la liste du butin en cours revient avec les autres onglets.
    UI.mode = avail >= tabsNeed and "tabs" or "stats"
    if UI.mode == "tabs" then bottomH = avail - 26 end
  elseif avail >= 26 + lootNeed + tabsNeed then
    UI.mode = "full"
    local lists = avail - 26 - 26
    if showLoot then lootH = math.floor(lists * 0.5) end
    bottomH = lists - lootH
  elseif showLoot and avail >= 26 + lootNeed then
    UI.mode = "loot"
    lootH = avail - 26
  elseif avail >= tabsNeed then
    UI.mode = "tabs"
    bottomH = avail - 26
  else
    UI.mode = "stats"
  end
  if UI.mode == "full" or UI.mode == "loot" then
    local lc = UI.lootCheck
    lc:ClearAllPoints()
    lc:SetPoint("TOPLEFT", PAD, -(y + 2))
    lc:SetWidth(inner)
    lc.sign:SetText(showLoot and "–" or "+")
    showAll({ lc.hvBtn, lc.pnjBtn }, showLoot)
    lc:Show()
    y = y + 26
    if lootH > 0 then
      T.PlaceList(UI.lootScroll, PAD, y, inner, lootH - 4)
      UI.lootScroll:Show()
      y = y + lootH
    end
  end
  if bottomH > 0 then
    UI.tabsRight = UI.PlaceTabs(UI.tabs, inner, y)
    y = y + 26
    local list = history and UI.histScroll or UI.bottomScroll
    T.PlaceList(list, PAD, y, inner, bottomH)
    list:Show()
    y = y + bottomH
  end
  UI.used = y
  UI.PlaceTargets()
end

-- Onglets du bas : se partagent la largeur de la fenêtre. Renvoie leur bord droit.
function UI.PlaceTabs(tabs, inner, y)
  local tabW = math.floor(inner / #tabs)
  for i, b in ipairs(tabs) do
    b:ClearAllPoints()
    b:SetWidth(tabW)
    b:SetPoint("TOPLEFT", PAD + (i - 1) * tabW, -y)
    b:Show()
  end
  UI.tabBar:ClearAllPoints()
  UI.tabBar:SetPoint("TOPLEFT", PAD, -y)
  UI.tabBar:SetSize(#tabs * tabW, 22)
  UI.tabBar:Show()
  return PAD + #tabs * tabW
end

-- Tailles prédéfinies (commandes /gft mini | normal | grand)
function UI.SetSize(preset)
  local s = UI.PRESETS[preset] or UI.PRESETS.normal
  UI.frame:SetSize(s[1], s[2])
  UI.SaveSize()
  UI.Layout()
  UI.Refresh()
end

function UI.SetShowLoot(show)
  ns.db.showLoot = show
  UI.Layout()
  UI.Refresh()
end

-- Question oui / non du jeu.
local function confirm(name, text, onAccept, arg)
  _G.StaticPopupDialogs[name] = { text = text, button1 = _G.YES or "Oui", button2 = _G.NO or "Non", OnAccept = onAccept,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
  _G.StaticPopup_Show(name, arg)
end

-- game : réinitialise aussi le donjon dans le jeu.
function UI.ConfirmReset(view, game)
  UI.popupView = view or ns.Session.Mode() -- fixé au clic : l'onglet peut changer avant la réponse
  UI.popupGame = game
  if type(_G.StaticPopupDialogs) == "table" and type(_G.StaticPopup_Show) == "function" then
    confirm("GPH_RESET", L"Gold Farm Tool : terminer cette session ?\nElle sera enregistrée dans l'historique.%s", function()
      UI.DoReset(UI.popupView)
      if UI.popupGame then ns.Dungeon.ResetGame() end
    end, game and ns.Dungeon.CanResetGame() and L"\nLe donjon sera réinitialisé dans le jeu." or "")
  else
    UI.DoReset(UI.popupView)
    if game then ns.Dungeon.ResetGame() end
  end
end

-- Clic sur la barre des resets : réinitialise le donjon dans le jeu, le chrono continue (runs à la chaîne).
function UI.ResetGame()
  if ns.Dungeon.RunDone() or not ns.Dungeon.CanResetGame() then ns.Dungeon.ResetGame(); return end
  confirm("GPH_RESETGAME", L"Gold Farm Tool : le dernier boss n'est pas mort.\nRéinitialiser quand même le donjon ?",
    function() ns.Dungeon.ResetGame() end)
end

-- Immédiat sur une session courte ; confirmation à partir de 10 min (un vrai farm serait perdu).
function UI.ConfirmCancel(view)
  local S = ns.Session
  UI.popupView = view or S.Mode()
  if S.In(UI.popupView, S.Elapsed) < S.RELIABLE then S.In(UI.popupView, S.Cancel); return end
  confirm("GPH_CANCEL", L"Gold Farm Tool : annuler cette session ?\nElle sera perdue, rien dans l'historique.",
    function() ns.Session.In(UI.popupView, ns.Session.Cancel) end)
end

function UI.DoReset(view)
  local h = ns.Session.In(view or ns.Session.Mode(), ns.Session.Reset)
  if h then
    ns.Print((L"session enregistrée : %s en %s, %s/h."):format(
      ns.FormatMoney(h.total, true), ns.FormatTime(h.duration), ns.FormatMoney(h.gph or 0, true)))
  end
end

--------------------------------------------------------------------------------
-- Contenu de l'onglet Farming
--------------------------------------------------------------------------------
local function M(c) return ns.FormatMoney(c, true) end
local function rate(x) return x and ("%.0f"):format(x) or "-" end

-- Valeurs communes aux deux onglets.
function UI.SaleTiles(st)
  return { { L"Or ramassé", M(st.money) },
    { L"Net HDV", ns.Prices.HasPrices() and M(st.ahSale) or MUTED .. L"sans prix|r" },
    { L"Vente PNJ", M(st.vendorSale) } }
end

function UI.BagTile()
  local free = ns.Alerts.free or ns.Alerts.FreeSlots()
  return { L"Sacs libres", free and (free <= (ns.db.bagAlert or 0) and T.RED .. free .. "|r" or tostring(free)) or "-" }
end

-- Petites valeurs : { titre, valeur }
function UI.FarmTiles(st)
  local out = UI.SaleTiles(st)
  if st.goal > 0 and st.goal ~= 3600 then -- sur 60 min, ce serait la même valeur que « Or / heure »
    out[#out + 1] = { (L"En %d min"):format(math.floor(st.goal / 60)), st.projection and M(st.projection) or "-" }
  end
  if st.kills > 0 then out[#out + 1] = { "Kills", st.kills .. SEP .. rate(st.kph) .. " / h" } end
  out[#out + 1] = UI.ActivityTile()
  out[#out + 1] = UI.BagTile()
  return out
end

-- « Prises  152 · 76 / h » (activité de récolte principale)
function UI.ActivityTile()
  for _, c in ipairs(ns.Session.CatList()) do
    if c.key ~= "mobs" and c.key ~= "other" and c.key ~= "disenchant" and c.n > 0 then
      return { L(c.def.title), c.n .. SEP .. rate(c.perHour) .. " / h" }
    end
  end
  return nil
end

function UI.MiniText()
  local st = ns.Session.Stats()
  return M(st.total) .. SEP .. GREEN .. (st.gph and M(st.gph) or "-") .. GREEN .. " / h|r"
end

function UI.MobRows()
  local out = {}
  for _, m in ipairs(ns.Session.MobList()) do
    if #out == 0 then out[1] = { left = L"Monstre", middle = "Total", right = L"Par kill", font = "GPHFontTiny", muted = true, h = 16 } end
    out[#out + 1] = { left = MUTED .. m.n .. "×|r " .. L(m.name), middle = M(m.total), right = m.perKill and M(m.perKill) or "-" }
  end
  return out
end

function UI.SourceRows()
  local out = {}
  for _, c in ipairs(ns.Session.CatList()) do
    local mobs = c.key == "mobs"
    local unit = mobs and "kill" or L(c.def.action)
    out[#out + 1] = { left = L(c.def.label), right = M(c.total), fill = true, font = "GPHFontBold", h = 22 }
    out[#out + 1] = { left = ("%d %s · %s / h"):format(c.n, mobs and "kills" or L(c.def.actions), rate(c.perHour)),
      right = (c.per and M(c.per) or "-") .. " / " .. unit, muted = true, h = 17 }
    if c.key == "container" then
      for _, k in ipairs(ns.Session.ContainerList()) do
        out[#out + 1] = { left = MUTED .. k.n .. "×|r " .. L(k.name), right = (k.per and M(k.per) or "-") .. " / " .. unit, indent = 8, h = 18 }
      end
    elseif c.key == "disenchant" then -- objets détruits : plus dans la liste du butin, leur valeur est celle de leurs éclats
      for _, k in ipairs(ns.Session.DestroyedList()) do
        out[#out + 1] = { left = MUTED .. k.n .. "×|r " .. k.name, right = (k.per and M(k.per) or "-") .. " / " .. unit, indent = 8, h = 18 }
      end
    end
    for i = 1, math.min(4, #c.items) do
      local it = c.items[i]
      local e = it.entry
      if e then
        local r
        if it.rate and not mobs then
          r = it.rate < 1 and ("%.1f %%"):format(it.rate * 100) or ("%.1f / %s"):format(it.rate, unit)
        end
        out[#out + 1] = { icon = T.ItemIcon(e.id), left = MUTED .. it.qty .. "×|r " .. T.ItemName(e), right = r, quality = e.quality,
          id = e.id, link = e.link, indent = 8, h = 18 }
      end
    end
  end
  return out
end

-- Objets désenchantés, sous le butin (l'onglet Donjon n'a pas de liste par activité).
function UI.DisenchantRows(out)
  local list = ns.Session.DestroyedList()
  if #list == 0 then return out end
  local total = 0
  for _, k in ipairs(list) do total = total + k.total end
  out[#out + 1] = { left = L"Désenchantement", right = M(total), fill = true, font = "GPHFontBold", h = 22 }
  for _, k in ipairs(list) do
    out[#out + 1] = { left = MUTED .. k.n .. "×|r " .. k.name, right = (k.per and M(k.per) or "-") .. " / " .. L"désenchantement", indent = 8, h = 18 }
  end
  return out
end

-- Onglet Conso : ce qui a été utilisé et son coût, puis de quoi corriger à la main.
-- Gagné, consommables, net : en tête de l'onglet Conso et du détail d'un run ou d'une session.
function UI.AddBalance(rows, gained, cost, tip)
  if (cost or 0) <= 0 then return end
  rows[#rows + 1] = { left = L"Gagné", right = M(gained), h = 18 }
  rows[#rows + 1] = { left = L"Consommables", right = T.RED .. M(-cost) .. "|r", h = 18, tip = tip }
  rows[#rows + 1] = { left = "Net", right = (gained >= cost and GREEN or T.RED) .. M(gained - cost) .. "|r", fill = true, font = "GPHFontBold", h = 22, tip = tip }
end

-- La même chose dans une infobulle.
function UI.BalanceTip(G, gained, cost)
  local function line(a, b) G:AddDoubleLine(a, b, 1, 1, 1, 1, 1, 1) end
  if (cost or 0) <= 0 then line("Total", M(gained)); return end
  line(L"Gagné", M(gained)); line(L"Consommables", M(-cost)); line("Net", M(gained - cost))
end

local function costTip(G)
  G:SetText(L"Consommables")
  G:AddLine(L"Net : le prix entier est retiré tout de suite.", 1, 1, 1, true)
  G:AddLine(L"Or / heure : le prix est réparti sur la durée de l'effet (potion : 10 min).", 1, 1, 1, true)
end

function UI.UsedRows()
  local Su, out, view = ns.Supplies, {}, UI.View()
  local function put(id, n) ns.Session.In(view, Su.Put, id, n); T.HideTip(); UI.Refresh() end -- la session affichée
  local list, total = Su.List()
  if #list > 0 then
    UI.AddBalance(out, ns.Session.Stats().gained, total, costTip)
  else
    out[1] = { left = L"Aucun consommable utilisé.", muted = true, h = 20 }
  end
  for _, it in ipairs(list) do
    local e = it.entry
    local price = it.src and M(it.value) or MUTED .. L"sans prix|r"
    if it.src == "ah" and (e.ahAge or 0) >= ns.Prices.OLD then price = UI.Grey(price) end
    out[#out + 1] = { icon = T.ItemIcon(e.id), left = MUTED .. e.qty .. "×|r " .. T.ItemName(e), right = price, id = e.id, link = e.link, quality = e.quality,
      click = function() UI.ItemClick({ id = e.id, link = e.link, q = e.quality, n = e.qty, ah = ns.Prices.AHUnit(e), v = e.vendor }) end,
      del = function() put(e.id, -1) end, delTip = L"En retirer un" }
  end
  out[#out + 1] = { sign = UI.addUsed and "–" or "+", left = L"Ajouter à la main", fill = true, h = 22,
    click = function() UI.addUsed = not UI.addUsed; UI.Refresh() end }
  if UI.addUsed then
    local known = Su.Known()
    if #known == 0 then out[#out + 1] = { left = L"Aucun consommable dans les sacs.", muted = true, indent = 14, h = 18 } end
    for _, k in ipairs(known) do
      out[#out + 1] = { icon = T.ItemIcon(k.id), left = T.ItemName(k), right = MUTED .. (L"%d en sac"):format(k.n) .. "|r", id = k.id, quality = k.quality, indent = 14, h = 20,
        click = function() put(k.id, 1) end }
    end
  end
  return out
end

-- titles : ligne « HV  PNJ » en haut de la liste (en Farming, elle est à côté de « Objets ramassés »)
function UI.LootRows(titles)
  local out = {}
  for _, it in ipairs(ns.Session.ItemList()) do
    local e = it.entry
    local kept = ns.Session.Kept(e) -- malles déjà ouvertes : plus dans les sacs
    if kept > 0 then
      local ahUnit = ns.Prices.AHUnit(e)
      if titles and #out == 0 then out[1] = { left = L"Objet", middle = L"HV", right = L"PNJ", font = "GPHFontTiny", muted = true, h = 16 } end
      out[#out + 1] = { icon = T.ItemIcon(e.id), left = MUTED .. kept .. "×|r " .. T.ItemName(e),
        middle = ahUnit and ((e.ahAge or 0) >= ns.Prices.OLD and UI.Grey(M(ahUnit * kept)) or M(ahUnit * kept)) or MUTED .. "-|r",
        right = (e.vendor or 0) > 0 and M(e.vendor * kept) or MUTED .. "-|r", id = e.id, link = e.link, quality = e.quality, trend = true,
        click = function() UI.ItemClick({ id = e.id, link = e.link, q = e.quality, n = kept, ah = ahUnit, v = e.vendor }) end }
    end
  end
  return out
end

--------------------------------------------------------------------------------
-- Onglet Historique : une ligne par zone ; cliquer déplie les sessions de la zone.
--------------------------------------------------------------------------------
local function durationText(sec)
  local min = math.floor((sec or 0) / 60)
  if min < 1 then return "< 1 min" end
  if min < 60 then return min .. " min" end
  return ("%d h %02d"):format(math.floor(min / 60), min % 60)
end

-- Zone dépliée : choix du joueur (false = tout replié), sinon la zone où il est, sinon la première.
function UI.OpenZone(zones)
  local choice = ns.char.openZone
  if choice == false then return nil end
  local here = UI.View() == "dungeon" and ns.Dungeon.Name() or ns.Session.ZoneName()
  for _, wanted in ipairs({ choice or false, here }) do
    for _, z in ipairs(zones) do if z.name == wanted then return z.name end end
  end
  return zones[1] and zones[1].name
end

-- Détails au survol, pour garder la liste épurée.
local function pair(G, a, b) G:AddDoubleLine(a, b, 1, 1, 1, 1, 1, 1) end

local function zoneTip(G, z)
  G:SetText(ns.ZoneText(z.name))
  pair(G, "Sessions", tostring(#z.sessions))
  pair(G, L"Temps", durationText(z.duration))
  pair(G, "Total", M(z.total))
  if #z.sessions > 0 and z.sessions[1].dungeon then
    local runs, time = 0, 0
    for _, h in ipairs(z.sessions) do local n, t = ns.Session.Runs(h); runs, time = runs + n, time + t end
    pair(G, "Runs", tostring(runs))
    pair(G, L"Par run", M(z.total / runs))
    pair(G, L"Temps moyen d'un run", ns.FormatTime(time / runs))
    if z.clear then pair(G, L"Meilleur temps", ns.FormatTime(z.clear)) end
  end
  if z.best then pair(G, "Record", M(z.best.gph) .. " / h") end
end

local function sessionTip(G, e)
  G:SetText(dateText(e.date))
  UI.BalanceTip(G, (e.total or 0) + (e.cost or 0), e.cost)
  if e.dungeon then
    if #(e.runs or {}) > 1 then
      for i, r in ipairs(e.runs) do pair(G, (L"Run %d, %d boss"):format(i, r.bosses), ns.FormatTime(r.time)) end
      local n, t = ns.Session.Runs(e)
      pair(G, L"Temps moyen d'un run", ns.FormatTime(t / n))
    else
      pair(G, "Boss", ("%d / %d"):format(e.mainBosses or 0, e.bossTotal or 0))
    end
    if e.clear and #(e.runs or {}) < 2 then pair(G, L"Fini en", ns.FormatTime(e.clear)) end
  end
  if (e.kills or 0) > 0 then pair(G, "Kills", tostring(e.kills)) end
  if e.craft then
    pair(G, L"Commissions", tostring(e.pays.n))
    if e.pays.n > 0 then pair(G, L"Par commission", M(e.pays.trade / e.pays.n)) end
  end
  for _, c in ipairs(ns.Session.CATS) do
    local n = e.counts and e.counts[c.key] or 0
    if n > 0 and c.key ~= "mobs" and c.key ~= "other" then pair(G, L(c.title), tostring(n)) end
  end
  if e.topItem then pair(G, L"Meilleur objet", e.topItem) end
  G:AddLine(e.craft and L"Clic : les clients" or L"Clic : le détail du butin", 0.45, 1, 0.55)
end

-- Croix rouge : supprime une zone entière ou une seule session, après confirmation.
function UI.ConfirmDelete(d)
  local zone = d.kind == "zone"
  local sessions = zone and d.zone.sessions or { d.session }
  local label = zone and ("%s (%d session%s)"):format(ns.ZoneText(d.zone.name), #sessions, #sessions > 1 and "s" or "")
    or ("%s, %s"):format(ns.ZoneText(d.session.zone or "?"), dateText(d.session.date))
  UI.toDelete = sessions -- fixé au clic : la liste peut changer pendant que la question est affichée
  confirm("GPH_DELETE", L"Gold Farm Tool : supprimer de l'historique ?\n%s", function()
    ns.Session.DeleteHistory(UI.toDelete or {})
    UI.toDelete = nil
    UI.Refresh()
  end, label)
end

-- Lignes à afficher, de haut en bas.
function UI.HistoryRows()
  local zones = ns.Session.ZoneList()
  local open = UI.OpenZone(zones)
  local rows = UI.View() == "dungeon" and UI.RunRows() or {}
  for _, z in ipairs(zones) do
    local isOpen, color = z.name == open, z.reliable and GREEN or MUTED
    local row = { kind = "zone", zone = z, open = isOpen, sign = isOpen and "–" or "+", fill = true, h = 23,
      font = "GPHFontBold", left = ns.ZoneText(z.name), right = color .. (z.gph and M(z.gph) or "-") .. color .. " / h|r",
      delTip = L"Supprimer la zone", tip = function(G) zoneTip(G, z) end,
      click = function()
        if isOpen then ns.char.openZone = false else ns.char.openZone = z.name end
        UI.Refresh()
      end }
    row.del = function() UI.ConfirmDelete(row) end
    rows[#rows + 1] = row
    for _, e in ipairs(isOpen and z.sessions or {}) do
      local s = { kind = "session", session = e, left = MUTED .. dateText(e.date) .. "|r", middle = durationText(e.duration),
        right = (e.gph and M(e.gph) or "-") .. " / h", indent = 14, h = 18, delTip = L"Supprimer la session",
        tip = function(G) sessionTip(G, e) end, click = function() UI.ShowSession(e) end }
      s.del = function() UI.ConfirmDelete(s) end
      rows[#rows + 1] = s
    end
  end
  return rows
end

function UI.RenderHistory()
  T.SetRows(UI.histScroll, UI.HistoryRows(), L"Aucune session. « Reset » enregistre la session en cours.")
end

--------------------------------------------------------------------------------
-- Dessin
--------------------------------------------------------------------------------
function UI.Refresh()
  ns.Session.In(UI.View(), UI.Draw)
  UI.DrawDungeons()
end

local function drawStats(dungeon)
  local st = ns.Session.Stats()
  local craft = UI.View() == "craft"
  UI.tileData = dungeon and UI.DungeonTiles(st) or craft and UI.CraftTiles(st) or UI.FarmTiles(st)
  if #UI.tileData ~= UI.tileCount then UI.tileCount = #UI.tileData; UI.Layout() end
  for i = 1, math.max(#UI.tiles, #UI.tileData) do
    local t, d = getTile(i), UI.tileData[i]
    if d then
      t.label:SetText(d[1])
      t.value:SetText(d[2])
      t:Show()
    else
      t:Hide()
    end
  end
  UI.gphCard.value:SetText(st.gph and M(st.gph) or "-")
  T.DrawSpark(UI.spark, ns.Session.Get().curve, T.green)
  UI.totalCard.value:SetText(M(st.total))
  -- Consommables utilisés : « Net   20po - 5po » au-dessus du résultat
  UI.totalCard.label:SetText(st.cost > 0 and "Net" or "Total")
  UI.FitNet(st.gained, st.cost)
  local done, bosses, killed = st.goal > 0 and st.elapsed / st.goal or 0, 0, 0
  if dungeon then
    local name, p = UI.PlaceName(), UI.stats
    local n, m = 0, 0
    if name then n, m = ns.Dungeon.Progress() end
    done, bosses, killed = m > 0 and n / m or 0, m, n
    p.place:SetText(UI.PlaceMessage() or ns.ZoneText(name) or L"Aucun donjon en cours")
    local run = UI.RunText()
    p.count:SetText(run .. (m > 0 and (run ~= "" and T.SEP or "") .. (L"%d / %d boss"):format(n, m) or ""))
    -- Nom trop long : coupé avant le temps du run
    p.place:SetWidth(math.max(40, frameSize(UI.frame) - 2 * PAD - 24 - (p.count:GetStringWidth() or 0)))
  end
  if st.target then UI.DrawGoal(st) end
  local c = (done >= 1 or craft) and T.green or dungeon and T.violet or T.gold
  T.PaintBar(UI.progress, c)
  local full = frameSize(UI.frame) - 2 * PAD
  UI.progress:SetWidth(math.max(0.1, full * math.min(1, done)))
  UI.DrawPips(T.style.pips and bosses <= 16 and bosses or 0, killed, full, c)
end

-- Une case penchée par boss (0 : le trait habituel).
function UI.DrawPips(n, killed, full, c)
  if n > 0 then UI.track:Hide() else UI.track:Show() end
  local w = (full + 4) / math.max(1, n)
  for i = 1, math.max(n, #UI.pips) do
    local t = UI.pips[i]
    if i <= n then
      if not t then t = T.Plate(UI.frame, "BORDER", "slot"); UI.pips[i] = t end
      local k = i <= killed and c or T.line
      t:SetVertexColor(k[1], k[2], k[3], i <= killed and 1 or 0.16)
      t:SetSize(w - 4, 5)
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", PAD + (i - 1) * w, -55)
      t:Show()
    elseif t then t:Hide() end
  end
end

function UI.DrawGoal(st)
  local g = UI.goalRow
  local reached = st.total >= st.target
  g.text:SetText((L"Objectif %s / %s  %s%d %%|r"):format(M(st.total), M(st.target), reached and GREEN or T.GOLD, math.floor(st.targetDone * 100)))
  g.eta:SetText(reached and GREEN .. L"atteint !|r" or st.targetEta and (L"encore %s"):format(durationText(st.targetEta)) or "-")
  local c = reached and T.green or T.gold
  T.PaintBar(g.fill, c)
  g.fill:SetWidth(math.max(0.1, ((g:GetWidth() or 0) - 16) * st.targetDone))
end

-- « en pause », « arrêté », ou rien.
function UI.StateText()
  local state = ns.Session.State()
  return state == "paused" and T.GOLD .. L"en pause|r" or state == "stopped" and ns.Session.Get().hold and T.GOLD .. L"arrêté|r" or ""
end

function UI.Draw()
  local f = UI.frame
  if not f or not f:IsShown() then return end
  local state, dungeon = ns.Session.State(), UI.View() == "dungeon"
  local running = state == "running"
  for _, v in ipairs(ns.Session.MODES) do T.SetTab(UI.views[v], v == UI.View()) end
  if dungeon then UI.resetOnlyBtn:Show() else UI.resetOnlyBtn:Hide() end
  UI.timer:SetText(ns.FormatTime(ns.Session.Elapsed()))
  T.Color(UI.timer, running and T.text or T.muted)
  UI.state:SetText(dungeon and "" or UI.StateText()) -- en donjon : à côté du nombre de boss, « Reset GFT » prend la place
  UI.startBtn:SetText(running and "Pause" or L"Démarrer")
  UI.startBtn:SetTint(not running and T.green or nil)
  drawStats(dungeon)
  if UI.mode == "compact" then UI.mini:SetText(UI.MiniText()); return end
  if dungeon then UI.DrawDungeon(); return end
  if UI.View() == "craft" then UI.DrawCraft(); return end
  if UI.lootScroll:IsShown() then T.SetRows(UI.lootScroll, UI.WithShare(UI.LootRows()), L"Aucun objet.") end
  if not UI.bottomScroll:IsShown() and not UI.histScroll:IsShown() then return end
  local tab = (ns.db.tab == "history" or ns.db.tab == "sources" or ns.db.tab == "used") and ns.db.tab or "mobs"
  for _, t in ipairs(TABS) do T.SetTab(UI.tabs[t.key], t.key == tab) end
  if tab == "history" then UI.RenderHistory()
  elseif tab == "used" then T.SetRows(UI.bottomScroll, UI.UsedRows())
  elseif tab == "sources" then T.SetRows(UI.bottomScroll, UI.SourceRows(), L"Aucune récolte.")
  else T.SetRows(UI.bottomScroll, UI.MobRows(), L"Aucun monstre tué.") end
end

function UI.Show()
  UI.Create():Show()
  ns.db.shown = true
  UI.Layout()
  UI.Refresh()
end

function UI.Hide()
  if UI.frame then UI.frame:Hide() end
  UI.HideDungeons()
  UI.HideBossLoot()
  UI.HideDetail()
  ns.db.shown = false
  UI.PlaceTargets()
end

function UI.Toggle()
  if UI.frame and UI.frame:IsShown() then UI.Hide() else UI.Show() end
end

function UI.Init()
  -- Ancien réglage « taille » (boutons supprimés) : converti en dimensions.
  if ns.db.size and not ns.db.height then
    local s = UI.PRESETS[ns.db.size] or UI.PRESETS.normal
    ns.db.width, ns.db.height = s[1], s[2]
  end
  ns.db.size, ns.db.lastSize = nil, nil
  UI.Create()
  if ns.db.shown then UI.frame:Show() else UI.frame:Hide() end
  -- Rafraîchissement groupé : plusieurs objets ramassés d'un coup = un seul redessin.
  ns.On("GPH_UPDATE", function()
    if UI.pending then return end
    if _G.C_Timer and type(_G.C_Timer.After) == "function" then
      UI.pending = true
      _G.C_Timer.After(0.2, function() UI.pending = false; UI.Refresh() end)
    else
      UI.Refresh()
    end
  end)
  local tick = 0
  local function onTick()
    tick = tick + 1
    ns.Alerts.CheckGoal()
    ns.Alerts.CheckTarget()
    for _, m in ipairs(ns.Session.MODES) do ns.Session.In(m, ns.Session.Sample) end
    if T.Check and tick % 5 == 0 then T.Check() end -- l'heure avance, le lieu change (thèmes dynamiques)
    -- Entrée ratée par les événements du jeu : rattrapée à la seconde suivante.
    if ns.Dungeon.inside then ns.Dungeon.Sync() elseif tick % 3 == 0 then ns.Dungeon.Check() end
    ns.Dungeon.CheckCombat()
    ns.Bosses.LearnStep()
    ns.Dungeon.CheckTimeout()
    ns.Dungeon.CheckResets()
    if tick % 30 == 0 then ns.Session.RefreshPrices() end
    UI.Refresh()
  end
  if _G.C_Timer and type(_G.C_Timer.NewTicker) == "function" then
    UI.ticker = _G.C_Timer.NewTicker(1, onTick)
  end
  UI.onTick = onTick
  UI.InitDungeon()
end
