-- Theme.lua : l'apparence de GFT. Trois thèmes, polices, couleurs, et les briques de l'interface
-- (boutons plats, onglets soulignés, curseurs, listes en colonnes avec barre de défilement fine).
local _, ns = ...
local L = ns.L
local T = ns.Module("Theme")

local ROCK, BORDER = "Interface\\FrameGeneral\\UI-Background-Rock", "Interface\\DialogFrame\\UI-DialogBox-Border"
local BUTTON, GLOW = "Interface\\Buttons\\UI-Panel-Button-Up", "Interface\\Buttons\\UI-Panel-Button-Highlight"

-- Thèmes. Couleurs : rouge, vert, bleu de 0 à 1. gold = accent Farming, violet = accent Donjon, label = texte des boutons,
-- line = traits et survols, dark = fond des boutons, bg = fond de la fenêtre, panel = fond des options.
T.KEYS = { "modern", "classic", "holo" }
T.THEMES = {
  modern = { gold = { 1, 0.79, 0.30 }, violet = { 0.72, 0.60, 1 }, green = { 0.36, 0.89, 0.56 }, red = { 1, 0.42, 0.42 },
    text = { 0.95, 0.95, 0.97 }, muted = { 0.76, 0.79, 0.85 }, label = { 0.95, 0.95, 0.97 }, line = { 1, 1, 1 },
    dark = { 0.09, 0.10, 0.13 }, bg = { 0, 0, 0 }, panel = { 0.04, 0.045, 0.06 } },
  -- L'interface d'origine de WoW : pierre, bordure de métal, boutons rouges, texte doré
  classic = { gold = { 1, 0.82, 0 }, violet = { 0.80, 0.56, 1 }, green = { 0.25, 1, 0.25 }, red = { 1, 0.30, 0.25 },
    text = { 1, 1, 1 }, muted = { 0.86, 0.78, 0.62 }, label = { 1, 0.82, 0 }, line = { 1, 0.90, 0.70 },
    dark = { 0.10, 0.07, 0.05 }, bg = { 0.5, 0.46, 0.42 }, panel = { 0.5, 0.46, 0.42 }, game = true },
  -- Hologramme gnome : verre bleu nuit, cyan et magenta, coins lumineux, ligne qui balaie la fenêtre
  holo = { gold = { 0.25, 0.93, 1 }, violet = { 1, 0.45, 0.88 }, green = { 0.35, 1, 0.72 }, red = { 1, 0.38, 0.48 },
    text = { 0.88, 0.98, 1 }, muted = { 0.56, 0.80, 0.90 }, label = { 0.70, 0.96, 1 }, line = { 0.35, 0.90, 1 },
    dark = { 0.01, 0.10, 0.16 }, bg = { 0.005, 0.045, 0.09 }, panel = { 0.01, 0.06, 0.11 } },
}
T.key = "modern"
for k in pairs(T.THEMES.modern) do T[k] = {} end -- mêmes tables pour tous les thèmes : seules les valeurs changent

local function hex(c)
  local function b(v) return math.floor(v * 255 + 0.5) end
  return ("|cff%02x%02x%02x"):format(b(c[1]), b(c[2]), b(c[3]))
end

local function setColors(key)
  T.key = T.THEMES[key] and key or "modern"
  for k, c in pairs(T.THEMES[T.key]) do if type(c) == "table" then for i = 1, 3 do T[k][i] = c[i] end end end
  T.MUTED, T.TEXT, T.GREEN, T.RED, T.GOLD = hex(T.muted), hex(T.text), hex(T.green), hex(T.red), hex(T.gold)
  T.SEP = T.MUTED .. " · |r"
end
setColors("modern")

-- Tout ce qui est peint ou écrit, pour changer de thème ou de langue en direct.
local painted, filled, buttons, said, listeners = {}, {}, {}, {}, {}

--------------------------------------------------------------------------------
-- Polices : Inter (licence libre OFL, dossier Fonts). Thème classique : celle du jeu. Secours : Arial Narrow du jeu.
--------------------------------------------------------------------------------
local MEDIUM, BOLD = "Interface\\AddOns\\" .. ns.NAME .. "\\Fonts\\Inter-Medium.ttf", "Interface\\AddOns\\" .. ns.NAME .. "\\Fonts\\Inter-SemiBold.ttf"
local FONTS = { GPHFontTiny = { MEDIUM, 10 }, GPHFontSmall = { MEDIUM, 11 }, GPHFontBody = { MEDIUM, 12 }, GPHFontBold = { BOLD, 11 },
  GPHFontTab = { BOLD, 12 }, GPHFontBig = { BOLD, 17 }, GPHFontTimer = { BOLD, 20 }, GPHFontClose = { MEDIUM, 18 } }

function T.FontFile(key, file)
  return T.THEMES[key].game and (_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF") or file or BOLD
end

-- outline : contour noir autour des lettres, quand il n'y a pas (ou peu) de fond derrière.
T.fonts = {}
function T.ApplyFonts(outline)
  local flags = outline and "OUTLINE" or ""
  if T.flags == flags and T.fontKey == T.key then return end
  T.flags, T.fontKey = flags, T.key
  for name, d in pairs(FONTS) do
    local f = T.fonts[name]
    if not f then
      f = _G.CreateFont(name)
      T.fonts[name] = f
      f:SetShadowColor(0, 0, 0, 0.9)
      f:SetShadowOffset(1, -1)
    end
    f:SetTextColor(T.text[1], T.text[2], T.text[3])
    pcall(f.SetFont, f, "Fonts\\ARIALN.TTF", d[2] + 1, flags)
    pcall(f.SetFont, f, T.FontFile(T.key, d[1]), d[2], flags)
  end
end
T.ApplyFonts(false)

function T.Color(fs, c)
  painted[fs] = c
  fs:SetTextColor(c[1], c[2], c[3])
end

function T.Text(parent, font, color)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GPHFont" .. font)
  if color then T.Color(fs, color) end
  fs:SetJustifyH("LEFT")
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  return fs
end

-- Texte fixe, donné en français (voir ns.K) : réécrit si la langue change.
function T.Say(w, text)
  said[w] = text
  w:SetText(L(text))
end

function T.SayAll() for w, text in pairs(said) do w:SetText(L(text)) end end

function T.Fill(parent, layer, c, a)
  local t = parent:CreateTexture(nil, layer)
  t:SetColorTexture(c[1], c[2], c[3], a)
  filled[t] = { c, a }
  return t
end

--------------------------------------------------------------------------------
-- Boutons et onglets
--------------------------------------------------------------------------------
-- Cadre fait de 4 traits.
function T.Box(parent, layer, size)
  local box = {}
  for i, p in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local t = parent:CreateTexture(nil, layer)
    t:SetPoint(i < 3 and p .. "LEFT" or "TOP" .. p, 0, 0)
    t:SetPoint(i < 3 and p .. "RIGHT" or "BOTTOM" .. p, 0, 0)
    if i < 3 then t:SetHeight(size) else t:SetWidth(size) end
    box[i] = t
  end
  return box
end

function T.PaintBox(box, c, a)
  for _, t in ipairs(box) do
    if a > 0 then t:SetColorTexture(c[1], c[2], c[3], a); t:Show() else t:Hide() end
  end
end

local function skinButton(b)
  local key = b.lock or T.key
  local th = T.THEMES[key]
  if th.game then
    b.back:SetTexture(BUTTON)
    b.glow:SetTexture(GLOW)
  else
    b.back:SetColorTexture(th.dark[1], th.dark[2], th.dark[3], 0.85) -- visible même sur fond transparent
    b.glow:SetColorTexture(th.line[1], th.line[2], th.line[3], 0.12)
  end
  b.glow:SetBlendMode(th.game and "ADD" or "BLEND")
  for _, t in ipairs({ b.back, b.glow }) do t:SetTexCoord(0, th.game and 0.625 or 1, 0, th.game and 0.6875 or 1) end
  b:SetTint(b.tinted)
end

-- SetTint(couleur) met le bouton en avant, SetTint(nil) le rend neutre. lock : toujours ce thème (aperçus).
function T.Button(parent, text, w, h, lock)
  local b = _G.CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.lock = lock
  b.back, b.tint, b.glow = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BORDER"), b:CreateTexture(nil, "HIGHLIGHT")
  for _, t in ipairs({ b.back, b.tint, b.glow }) do t:SetAllPoints(b) end
  b.box = T.Box(b, "ARTWORK", 1)
  b.label = T.Text(b, "Bold")
  b.label:SetJustifyH("CENTER")
  b.label:SetPoint("CENTER", 0, 0)
  b:SetFontString(b.label)
  T.Say(b, text)
  b.SetTint = function(self, c)
    self.tinted = c
    local key = self.lock or T.key
    local th = T.THEMES[key]
    local k = c or th.line
    self.tint:SetColorTexture(k[1], k[2], k[3], th.game and (c and 0.22 or 0) or c and 0.28 or 0.07)
    T.PaintBox(self.box, c or th.line, key == "holo" and (c and 1 or 0.55) or 0)
    T.Color(self.label, c or self.lock and th.label or T.label)
  end
  buttons[b] = true
  skinButton(b)
  return b
end

-- Croix de fermeture.
function T.Close(parent, onClick)
  local b = _G.CreateFrame("Button", nil, parent)
  b:SetSize(20, 20)
  b.label = T.Text(b, "Close", T.muted)
  b.label:SetPoint("CENTER", 0, 1)
  b.label:SetText("×")
  b:SetScript("OnEnter", function() T.Color(b.label, T.red) end)
  b:SetScript("OnLeave", function() T.Color(b.label, T.muted) end)
  b:SetScript("OnClick", onClick)
  return b
end

-- Onglet : texte gris ; actif : couleur + trait dessous.
function T.Tab(parent, label, color)
  local b = _G.CreateFrame("Button", nil, parent)
  b:SetHeight(22)
  b.color = color
  b.label = T.Text(b, "Tab")
  b.label:SetJustifyH("CENTER")
  b.label:SetPoint("LEFT", 2, 1)
  b.label:SetPoint("RIGHT", -2, 1)
  T.Say(b.label, label)
  T.Fill(b, "HIGHLIGHT", T.line, 0.10):SetAllPoints(b)
  b.base = T.Fill(b, "BACKGROUND", T.line, 0.12)
  b.line = T.Fill(b, "ARTWORK", color, 1)
  for t, h in pairs({ [b.base] = 1, [b.line] = 2 }) do
    t:SetHeight(h)
    t:SetPoint("BOTTOMLEFT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", 0, 0)
  end
  b:SetScript("OnEnter", function(self) if not self.active then T.Color(self.label, T.text) end end)
  b:SetScript("OnLeave", function(self) if not self.active then T.Color(self.label, T.muted) end end)
  return b
end

function T.SetTab(b, active)
  if b.active == active then return end -- redessiné chaque seconde : ne pas effacer le survol
  b.active = active
  T.Color(b.label, active and b.color or T.muted)
  if active then b.line:Show() else b.line:Hide() end
end

--------------------------------------------------------------------------------
-- Décor d'une fenêtre (f.bg = son fond). Tout est à l'extérieur : la disposition ne change pas.
--------------------------------------------------------------------------------
local function holoDecor(f, c)
  local h = _G.CreateFrame("Frame", nil, f)
  h:SetAllPoints(f)
  h.corners = {}
  for _, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    for _, size in ipairs({ { 16, 2 }, { 2, 16 } }) do
      local t = h:CreateTexture(nil, "OVERLAY")
      t:SetColorTexture(c[1], c[2], c[3], 1)
      t:SetSize(size[1], size[2])
      t:SetPoint(p, p:find("LEFT") and -3 or 3, p:find("TOP") and 3 or -3)
      table.insert(h.corners, t)
    end
  end
  h.box = T.Box(h, "BORDER", 1)
  h.scan = h:CreateTexture(nil, "BACKGROUND")
  h.scan:SetColorTexture(c[1], c[2], c[3], 0.22)
  h.scan:SetHeight(2)
  h.scan:SetPoint("TOPLEFT", 0, 0)
  h.scan:SetPoint("TOPRIGHT", 0, 0)
  h.anim = h.scan:CreateAnimationGroup()
  h.anim:SetLooping("REPEAT")
  h.move = h.anim:CreateAnimation("Translation")
  h.move:SetDuration(6)
  return h
end

-- La ligne balaie toute la hauteur de la fenêtre.
function T.FitScan(f)
  local h, height = f.holo, f:GetHeight()
  if not h or type(height) ~= "number" or h.height == height then return end
  h.height = height
  h.anim:Stop()
  h.move:SetOffset(0, 2 - height)
  h.anim:Play()
end

-- a : opacité du fond. panel : fond des petites fenêtres.
function T.Decorate(f, a, key, panel)
  key = key or T.key
  local th = T.THEMES[key]
  local c = panel and th.panel or th.bg
  f.bg:SetHorizTile(th.game or false)
  f.bg:SetVertTile(th.game or false)
  if th.game then
    f.bg:SetTexture(ROCK, "REPEAT", "REPEAT")
    f.bg:SetVertexColor(c[1], c[2], c[3], a)
    if not f.metal then
      f.metal = _G.CreateFrame("Frame", nil, f, "BackdropTemplate")
      f.metal:SetPoint("TOPLEFT", -8, 8)
      f.metal:SetPoint("BOTTOMRIGHT", 8, -8)
      f.metal:SetBackdrop({ edgeFile = BORDER, edgeSize = 24 })
    end
    f.metal:SetAlpha(math.min(1, a * 2)) -- fond transparent : plus de bordure
    f.metal:Show()
  else
    f.bg:SetVertexColor(1, 1, 1, 1)
    f.bg:SetColorTexture(c[1], c[2], c[3], a)
    if f.metal then f.metal:Hide() end
  end
  if key == "holo" then
    f.holo = f.holo or holoDecor(f, th.gold)
    T.PaintBox(f.holo.box, th.gold, a > 0 and 0.3 or 0)
    if a >= 0.2 then f.holo.scan:Show() else f.holo.scan:Hide() end
    f.holo:Show()
    T.FitScan(f)
    f.holo.anim:Play()
  elseif f.holo then
    f.holo.anim:Stop()
    f.holo:Hide()
  end
end

-- fn est rappelé à chaque changement de thème (textes de couleur gardés par les autres fichiers).
function T.OnTheme(fn) listeners[#listeners + 1] = fn; fn() end

function T.SetTheme(key)
  setColors(key)
  T.ApplyFonts(T.flags == "OUTLINE")
  for fs, c in pairs(painted) do fs:SetTextColor(c[1], c[2], c[3]) end
  for t, d in pairs(filled) do t:SetColorTexture(d[1][1], d[1][2], d[1][3], d[2]) end
  for b in pairs(buttons) do skinButton(b) end
  for _, fn in ipairs(listeners) do fn() end
end

function T.Init() T.SetTheme(ns.db.theme) end

--------------------------------------------------------------------------------
-- Curseur : titre à gauche, valeur à droite, trait et poignée plate dessous.
--------------------------------------------------------------------------------
function T.Slider(parent, name, text, y, min, max, step)
  local label = T.Text(parent, "Small", T.muted)
  label:SetPoint("TOPLEFT", 14, -y)
  T.Say(label, text)
  local value = T.Text(parent, "Bold")
  value:SetPoint("TOPRIGHT", -14, -y)
  local s = _G.CreateFrame("Slider", name, parent)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(202, 16)
  s:SetPoint("TOPLEFT", 14, -(y + 15))
  s:SetMinMaxValues(min, max)
  s:SetValueStep(step)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s:EnableMouse(true)
  local track = T.Fill(s, "BACKGROUND", T.line, 0.2)
  track:SetHeight(3)
  track:SetPoint("LEFT", 0, 0)
  track:SetPoint("RIGHT", 0, 0)
  local thumb = T.Fill(s, "OVERLAY", T.gold, 1)
  thumb:SetSize(8, 14)
  s:SetThumbTexture(thumb)
  return s, value
end

--------------------------------------------------------------------------------
-- Liste : lignes { left, middle, right, icon, sign, indent, h, font, fill, tip, id, link, click, del, delTip }.
-- Colonnes de droite alignées ; s.col = largeur de la dernière.
--------------------------------------------------------------------------------
function T.HideTip() if _G.GameTooltip then _G.GameTooltip:Hide() end end

-- Image ronde.
function T.Circle(frame, layer, size)
  local t = frame:CreateTexture(nil, layer)
  t:SetSize(size, size)
  if frame.CreateMaskTexture then
    local mask = frame:CreateMaskTexture()
    if mask and mask.SetTexture then
      mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      mask:SetAllPoints(t)
      t:AddMaskTexture(mask)
    end
  end
  return t
end

local function rowEnter(row)
  local G, d = _G.GameTooltip, row.data
  if not G or not d or not (d.tip or d.id) then return end
  G:SetOwner(row, "ANCHOR_RIGHT")
  if d.tip then d.tip(G) else ns.Call(G.SetHyperlink, G, "item:" .. d.id) end
  G:Show()
end

local function rowClick(row)
  local d = row.data
  if not d then return end
  if d.click then d.click()
  elseif d.link then ns.Call("HandleModifiedItemClick", d.link) end -- Maj : lien dans le chat, Ctrl : essayage
end

local function getRow(s, i)
  local row = s.rows[i]
  if row then return row end
  row = _G.CreateFrame("Button", nil, s.child)
  row.fill = T.Fill(row, "BACKGROUND", T.line, 0.06)
  row.fill:SetPoint("TOPLEFT", 0, -1)
  row.fill:SetPoint("BOTTOMRIGHT", 0, 1)
  local hl = T.Fill(row, "HIGHLIGHT", T.line, 0.08)
  hl:SetAllPoints(row)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.sign = T.Text(row, "Tab", T.muted)
  row.sign:SetPoint("CENTER", row, "LEFT", 9, 0)
  row.right = T.Text(row, "Small")
  row.right:SetJustifyH("RIGHT")
  row.middle = T.Text(row, "Small")
  row.middle:SetJustifyH("RIGHT")
  row.left = T.Text(row, "Small")
  row.del = _G.CreateFrame("Button", nil, row)
  row.del:SetSize(16, 16)
  row.del:SetPoint("RIGHT", 0, 0)
  row.del.text = T.Text(row.del, "Tab", T.red)
  row.del.text:SetPoint("CENTER", 0, 0)
  row.del.text:SetText("×")
  row.del:SetAlpha(0.6)
  row.del:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    if not _G.GameTooltip then return end
    _G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    _G.GameTooltip:SetText(row.data.delTip)
    _G.GameTooltip:Show()
  end)
  row.del:SetScript("OnLeave", function(self) self:SetAlpha(0.6); T.HideTip() end)
  row.del:SetScript("OnClick", function() row.data.del() end)
  row:SetScript("OnEnter", rowEnter)
  row:SetScript("OnLeave", T.HideTip)
  row:SetScript("OnClick", rowClick)
  s.rows[i] = row
  return row
end

function T.List(parent, name, col)
  local s = _G.CreateFrame("ScrollFrame", name, parent)
  s.col, s.rows = col, {}
  s.child = _G.CreateFrame("Frame", nil, s)
  s.child:SetSize(100, 10)
  s:SetScrollChild(s.child)
  s.text = T.Text(s.child, "Small", T.muted) -- message quand la liste est vide
  s.text:SetPoint("TOPLEFT", 2, -4)
  if s.text.SetWordWrap then s.text:SetWordWrap(true) end
  -- Barre fine : poignée à glisser, ou molette
  local bar = _G.CreateFrame("Slider", nil, s)
  s.bar = bar
  bar:SetOrientation("VERTICAL")
  bar:SetWidth(8)
  bar:SetPoint("TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", 0, 0)
  bar:SetMinMaxValues(0, 0)
  bar:SetValueStep(1)
  bar:EnableMouse(true)
  bar.thumb = T.Fill(bar, "OVERLAY", T.muted, 0.7)
  bar.thumb:SetSize(4, 30)
  bar:SetThumbTexture(bar.thumb)
  bar:SetScript("OnValueChanged", function(_, v) s:SetVerticalScroll(v) end)
  bar:SetValue(0)
  bar:Hide()
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, delta)
    if s.range and s.range > 0 then
      bar:SetValue(math.max(0, math.min(s.range, (bar:GetValue() or 0) - delta * 40)))
    end
  end)
  return s
end

function T.PlaceList(s, x, y, w, h)
  s:ClearAllPoints()
  s:SetPoint("TOPLEFT", x, -y)
  s:SetSize(w, h)
  s.child:SetWidth(w - 10)
  s.text:SetWidth(w - 14)
end

local function fit(s, h)
  s.child:SetHeight(h)
  local visible = s:GetHeight() or 0
  local range = math.max(0, math.floor(h - visible + 0.5))
  if range ~= s.range then
    s.range = range
    s.bar:SetMinMaxValues(0, range)
  end
  if (s.bar:GetValue() or 0) > range then s.bar:SetValue(range) end
  if range > 0 then
    s.bar.thumb:SetSize(4, math.max(16, visible * visible / h))
    s.bar:Show()
  else
    s.bar:Hide()
  end
end

function T.SetRows(s, list, empty)
  s.text:SetText(#list == 0 and empty or "")
  local y = 0
  for i, d in ipairs(list) do
    local row = getRow(s, i)
    row.data = d
    local h = d.h or 20
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row:SetPoint("TOPRIGHT", 0, -y)
    row:SetHeight(h)
    if d.fill then row.fill:Show() else row.fill:Hide() end
    row.sign:SetText(d.sign or "")
    local x = (d.indent or 0) + (d.sign and 18 or 4)
    if row.disc then row.disc:Hide() end
    if d.disc then x = d.disc(row, x) end -- portrait rond : dessiné par DungeonUI
    if d.icon then
      local c = d.coord
      row.icon:SetTexture(d.icon)
      if c then row.icon:SetTexCoord(c[2], c[3], c[4], c[5]) else row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end -- sans le bord des icônes
      row.icon:SetSize(h - 4, h - 4)
      row.icon:ClearAllPoints()
      row.icon:SetPoint("LEFT", x - 2, 0)
      row.icon:Show()
      x = x + h + 2
    else
      row.icon:Hide()
    end
    local edge = d.del and 20 or 4
    if d.del then row.del:Show() else row.del:Hide() end
    local font = d.font or "GPHFontSmall"
    for _, k in ipairs({ "left", "middle", "right" }) do
      if row.font ~= font then row[k]:SetFontObject(font) end
      T.Color(row[k], d.muted and T.muted or k == "left" and d.color or T.text)
      row[k]:SetText(d[k] or "")
      row[k]:ClearAllPoints()
    end
    row.font = font
    row.right:SetPoint("RIGHT", -edge, 0)
    row.middle:SetPoint("RIGHT", -(edge + s.col), 0)
    row.left:SetPoint("LEFT", x, 0)
    row.left:SetPoint("RIGHT", d.middle and row.middle or row.right, "LEFT", -6, 0) -- trop long : coupé
    row:Show()
    y = y + h
  end
  for i = #list + 1, #s.rows do s.rows[i]:Hide() end
  fit(s, math.max(y, 20))
end

-- Objet : icône, couleur de qualité, nom sans crochets.
function T.ItemIcon(id)
  local C = _G.C_Item
  return C and ns.Call(C.GetItemIconByID, id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function T.ItemName(e, name)
  local colors = _G.ITEM_QUALITY_COLORS
  local c = type(colors) == "table" and colors[e.quality or 1]
  name = type(e.link) == "string" and e.link:match("|h%[(.-)%]|h") or e.name or name or (L"objet " .. tostring(e.id))
  return (c and c.hex or T.TEXT) .. name .. "|r"
end
