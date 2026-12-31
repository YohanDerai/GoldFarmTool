-- Theme.lua : l'apparence de GFT. Dix thèmes, une police, les couleurs, et les briques de l'interface
-- (fenêtres et boutons aux coins ronds ou coupés, onglets, curseurs, menus, courbe, listes en colonnes). Décors : Skins.lua.
local _, ns = ...
local L = ns.L
local T = ns.Module("Theme")
local Sk = ns.Skins

local ROCK, BORDER = "Interface\\FrameGeneral\\UI-Background-Rock", "Interface\\DialogFrame\\UI-DialogBox-Border"
local BUTTON, GLOW = "Interface\\Buttons\\UI-Panel-Button-Up", "Interface\\Buttons\\UI-Panel-Button-Highlight"
local FOLDER = "Interface\\AddOns\\" .. ns.NAME .. "\\"
local MEDIA = FOLDER .. "Media\\"

-- Thèmes. Couleurs : rouge, vert, bleu de 0 à 1. gold = accent Farming, violet = accent Donjon, label = texte des boutons,
-- line = traits et survols, dark = fond des boutons, bg = fond de la fenêtre, panel = fond des options.
T.KEYS = { "modern", "aurora", "zone", "holo", "classic", "class", "faction", "murloc", "goblin", "scourge" }
T.NAMES = { modern = ns.K"Moderne", aurora = ns.K"Heure dynamique", zone = ns.K"Région dynamique", holo = ns.K"Obsidienne", classic = ns.K"Classique", class = ns.K"Classe",
  faction = "Faction", murloc = "Murloc", goblin = ns.K"Gobelin", scourge = ns.K"Fléau" }
local COLORS = { "gold", "violet", "green", "red", "text", "muted", "label", "line", "dark", "bg", "panel" }
T.THEMES = {
  -- Le plus simple : pas de décor, un fond ardoise
  modern = { gold = { 1, 0.79, 0.30 }, violet = { 0.72, 0.60, 1 }, green = { 0.36, 0.89, 0.56 }, red = { 1, 0.42, 0.42 },
    text = { 0.95, 0.95, 0.97 }, muted = { 0.70, 0.73, 0.80 }, label = { 0.95, 0.95, 0.97 }, line = { 1, 1, 1 },
    dark = { 0.13, 0.14, 0.18 }, bg = { 0.08, 0.09, 0.13 }, panel = { 0.08, 0.09, 0.13 } },
  aurora = {}, zone = {}, -- remplis par Sk.Paint : heure du jeu, lieu
  -- Obsidienne : facettes de verre volcanique, angles coupés, cyan
  holo = { gold = { 0.37, 0.88, 0.90 }, violet = { 0.37, 0.88, 0.90 }, green = { 0.44, 0.94, 0.69 }, red = { 1, 0.49, 0.53 },
    text = { 0.92, 0.96, 0.97 }, muted = { 0.62, 0.73, 0.78 }, label = { 0.92, 0.96, 0.97 }, line = { 0.37, 0.88, 0.90 },
    dark = { 0.05, 0.10, 0.13 }, bg = { 0.045, 0.085, 0.115 }, panel = { 0.045, 0.085, 0.115 } },
  -- L'interface d'origine de WoW : pierre, bordure de métal, boutons rouges, texte doré
  classic = { gold = { 1, 0.82, 0 }, violet = { 0.80, 0.56, 1 }, green = { 0.25, 1, 0.25 }, red = { 1, 0.30, 0.25 },
    text = { 1, 1, 1 }, muted = { 0.86, 0.78, 0.62 }, label = { 1, 0.82, 0 }, line = { 1, 0.80, 0.48 },
    dark = { 0.10, 0.07, 0.05 }, bg = { 0.5, 0.46, 0.42 }, panel = { 0.5, 0.46, 0.42 } },
  class = {}, -- rempli par classTheme() avec la couleur de la classe du personnage joué
  faction = {}, -- rempli par factionTheme() : rouge et noir pour la Horde, bleu et or pour l'Alliance, avec le blason
  -- Murloc : fonds marins, vert murloc, nageoires orange, algues et un petit murloc sur la fenêtre. Mrglglgl !
  murloc = { gold = { 0.62, 0.98, 0.48 }, violet = { 1, 0.68, 0.38 }, green = { 0.42, 1, 0.78 }, red = { 1, 0.50, 0.44 },
    text = { 0.92, 1, 0.96 }, muted = { 0.66, 0.88, 0.84 }, label = { 0.90, 1, 0.94 }, line = { 0.36, 0.95, 0.86 },
    dark = { 0.01, 0.14, 0.15 }, bg = { 0.01, 0.10, 0.12 }, panel = { 0.01, 0.10, 0.12 } },
  -- Gobelin : un tas d'or, vert billet et un gobelin qui compte ses sous. Le temps, c'est de l'argent !
  goblin = { gold = { 1, 0.82, 0.22 }, violet = { 0.55, 0.93, 0.44 }, green = { 0.52, 0.96, 0.44 }, red = { 1, 0.48, 0.38 },
    text = { 1, 0.97, 0.88 }, muted = { 0.88, 0.79, 0.56 }, label = { 1, 0.90, 0.56 }, line = { 1, 0.78, 0.20 },
    dark = { 0.15, 0.10, 0.02 }, bg = { 0.09, 0.06, 0.012 }, panel = { 0.09, 0.06, 0.012 } },
  -- Fléau : nécropole dans la brume verte, cercle runique, une goule sur la fenêtre
  scourge = { gold = { 0.80, 0.90, 0.40 }, violet = { 0.93, 0.56, 0.48 }, green = { 0.60, 0.93, 0.42 }, red = { 1, 0.42, 0.40 },
    text = { 0.93, 0.95, 0.86 }, muted = { 0.74, 0.76, 0.60 }, label = { 0.90, 0.93, 0.70 }, line = { 0.62, 0.80, 0.26 },
    dark = { 0.06, 0.08, 0.03 }, bg = { 0.04, 0.055, 0.02 }, panel = { 0.04, 0.055, 0.02 } },
}

-- Couleurs de faction : accent, accent Donjon, texte des boutons, traits, fonds.
T.FACTIONS = {
  Horde = { gold = { 1, 0.62, 0.40 }, violet = { 1, 0.70, 0.36 }, label = { 1, 0.90, 0.84 }, line = { 0.62, 0.13, 0.10 },
    dark = { 0.14, 0.03, 0.025 }, bg = { 0.08, 0.015, 0.015 }, panel = { 0.08, 0.015, 0.015 } },
  Alliance = { gold = { 1, 0.82, 0.25 }, violet = { 0.56, 0.76, 1 }, label = { 0.88, 0.93, 1 }, line = { 0.25, 0.50, 1 },
    dark = { 0.03, 0.06, 0.16 }, bg = { 0.015, 0.035, 0.11 }, panel = { 0.015, 0.035, 0.11 } },
}

-- Couleurs de classe de WoW Forever (table ChrClasses du jeu), si le jeu ne donne pas RAID_CLASS_COLORS.
T.CLASS_COLORS = {
  WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 }, ROGUE = { 1, 0.96, 0.41 },
  PRIEST = { 1, 1, 1 }, SHAMAN = { 0, 0.44, 0.87 }, MAGE = { 0.25, 0.78, 0.92 }, WARLOCK = { 0.53, 0.53, 0.93 },
  DRUID = { 1, 0.49, 0.04 },
}

-- Classe du personnage joué (WARRIOR, MAGE...) et sa couleur.
function T.PlayerClass()
  if not _G.UnitClass then return nil end
  local ok, _, file = pcall(_G.UnitClass, "player")
  return ok and type(file) == "string" and file or nil
end

function T.ClassColor(file)
  file = file or T.PlayerClass()
  local c = file and (_G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS or {})[file]
  if type(c) == "table" and type(c.r) == "number" then return { c.r, c.g, c.b } end
  return T.CLASS_COLORS[file] or T.THEMES.modern.gold
end

local function mix(c, d, t) return { c[1] + (d[1] - c[1]) * t, c[2] + (d[2] - c[2]) * t, c[3] + (d[3] - c[3]) * t } end
local function light(c) return 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3] end
-- Éclaircie jusqu'à être lisible sur fond sombre (bleu chaman, violet démoniste).
local function readable(c, min)
  local t = 0
  while light(mix(c, { 1, 1, 1 }, t)) < min and t < 1 do t = t + 0.05 end
  return mix(c, { 1, 1, 1 }, t)
end

-- Décor en cours de chaque thème (voir Skins.lua). what : heure ou lieu imposé.
local scenes = {}
function T.Scene(key, what)
  if key == "aurora" or key == "zone" then return Sk.Paint(key, T.THEMES[key], what) end
  return scenes[key] or Sk.Paint(key)
end

-- Remplit le thème « classe » sur place (les aperçus gardent la même table).
local function classTheme(c)
  local th, base = T.THEMES.class, T.THEMES.modern
  for k, v in pairs(base) do th[k] = v end
  th.gold = readable(c, 0.56)
  th.violet = th.gold -- Farming et Donjon : la même couleur, celle de la classe
  th.label, th.line = readable(mix(c, { 1, 1, 1 }, 0.55), 0.75), c
  th.dark = mix({ 0.07, 0.075, 0.09 }, c, 0.16)
  th.bg = mix({ 0.03, 0.03, 0.04 }, c, 0.08)
  th.panel = th.bg
  th.classFile = T.PlayerClass()
  scenes.class = Sk.Tinted(c, 0.5 - 0.22 * light(c)) -- couleurs claires : ciel plus sombre, pour garder un texte lisible
end
classTheme(T.ClassColor())

-- Faction du personnage joué : Horde, Alliance, ou nil (pas encore choisie).
function T.PlayerFaction()
  if not _G.UnitFactionGroup then return nil end
  local ok, f = pcall(_G.UnitFactionGroup, "player")
  return ok and T.FACTIONS[f] and f or nil
end

-- Remplit le thème « faction » sur place ; sans faction connue, il reprend le thème moderne.
local function factionTheme(faction)
  local th = T.THEMES.faction
  for k, v in pairs(T.THEMES.modern) do th[k] = v end
  for k, v in pairs(T.FACTIONS[faction] or {}) do th[k] = v end
  th.faction = T.FACTIONS[faction] and faction or nil
  scenes.faction = Sk.Faction(th.faction)
end
factionTheme(T.PlayerFaction())
T.Scene("aurora"); T.Scene("zone")
T.key = "modern"
for _, k in ipairs(COLORS) do T[k] = {} end -- mêmes tables pour tous les thèmes : seules les valeurs changent

local function hex(c)
  local function b(v) return math.floor(v * 255 + 0.5) end
  return ("|cff%02x%02x%02x"):format(b(c[1]), b(c[2]), b(c[3]))
end

local function setColors(key)
  T.key = T.THEMES[key] and key or "modern"
  T.style = Sk.STYLE[T.key]
  -- Le personnage a pu changer depuis le chargement ; l'heure et le lieu aussi
  if T.key == "class" then classTheme(T.ClassColor()) end
  if T.key == "faction" then factionTheme(T.PlayerFaction()) end
  T.Scene(T.key)
  T.sceneSig = Sk.Signature(T.key)
  for _, k in ipairs(COLORS) do for i = 1, 3 do T[k][i] = T.THEMES[T.key][k][i] end end
  T.MUTED, T.TEXT, T.GREEN, T.RED, T.GOLD = hex(T.muted), hex(T.text), hex(T.green), hex(T.red), hex(T.gold)
  T.SEP = T.MUTED .. " · |r"
end
setColors("modern")

-- Heure et Région dynamiques : vrai si l'heure ou le lieu demande un autre décor.
function T.Stale() return Sk.Signature(T.key) ~= T.sceneSig end

-- Tout ce qui est peint ou écrit, pour changer de thème ou de langue en direct.
local painted, filled, shaped, buttons, tabs, said, listeners = {}, {}, {}, {}, {}, {}, {}

--------------------------------------------------------------------------------
-- Police : Outfit (licence libre OFL, dossier Fonts), la même partout. Alphabets qu'elle n'a pas (russe, chinois, coréen) :
-- la police du jeu.
--------------------------------------------------------------------------------
local OTHER = { ruRU = true, zhCN = true, zhTW = true, koKR = true }
local own = not OTHER[ns.Call("GetLocale") or ""]
local MEDIUM = own and FOLDER .. "Fonts\\Outfit-Medium.ttf" or _G.STANDARD_TEXT_FONT
local BOLD = own and FOLDER .. "Fonts\\Outfit-SemiBold.ttf" or _G.STANDARD_TEXT_FONT
local FONTS = { GPHFontTiny = { MEDIUM, 11 }, GPHFontSmall = { MEDIUM, 12 }, GPHFontBody = { MEDIUM, 13 }, GPHFontBold = { BOLD, 12 },
  GPHFontTab = { BOLD, 13 }, GPHFontBig = { BOLD, 19 }, GPHFontTimer = { BOLD, 24 }, GPHFontClose = { MEDIUM, 20 } }
T.FONT = BOLD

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
      f:SetShadowColor(0, 0, 0, 0.75)
      f:SetShadowOffset(1, -1)
    end
    f:SetTextColor(T.text[1], T.text[2], T.text[3])
    pcall(f.SetFont, f, "Fonts\\ARIALN.TTF", d[2], flags)
    pcall(f.SetFont, f, d[1], d[2], flags)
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
-- Formes : images blanches de Media, étirées sans déformer leurs coins, puis teintées.
--------------------------------------------------------------------------------
-- { image, coin gauche/droite, coin haut/bas } par taille : fenêtre, carte, bouton, icône, barre, case de reset.
local ROUND = { win = { "round12", 12 }, card = { "round8", 8 }, small = { "round6", 6 }, mini = { "round4", 4 }, bar = { "round2", 2 }, slot = { "round6", 6 },
  bold = { "round8bold", 8 }, icon = { "icon" } } -- icon : image entière étirée, la découpe en neuf rate sur les icônes du jeu
local SLANT = { "slant", 6, 0 }
local SHAPES = {
  round = ROUND,
  cut = { win = { "cut12", 12 }, card = { "cut6", 6 }, small = { "cut6", 6 } },
  game = { win = { "round4", 4 }, card = { "round6", 6 }, small = { "round6", 6 } },
}
local function shapeOf(kind, key)
  local st = Sk.STYLE[key]
  if kind == "slot" and st.slot == "slant" then return SLANT end
  return SHAPES[st.shape][kind] or ROUND[kind]
end

-- Donne à une texture (ou un masque) sa forme. Client sans découpe en neuf : rectangle plein, sans contour.
local function applyShape(t, d, key)
  local s = shapeOf(d.kind, key)
  if type(t.SetTextureSliceMargins) ~= "function" then t:SetColorTexture(1, 1, 1, d.ring and 0 or 1); return end
  local file = MEDIA .. s[1] .. (d.ring and "ring" or "") .. ".tga"
  if d.mask then t:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") else t:SetTexture(file) end
  if not s[2] then return end
  t:SetTextureSliceMargins(s[2], s[3] or s[2], s[2], s[3] or s[2])
  t:SetTextureSliceMode(0) -- étiré
end

local function tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a) end

-- Fond ou contour (ring) à la forme du thème, de la couleur c. lock : toujours ce thème (aperçus).
function T.Plate(parent, layer, kind, c, a, ring, lock)
  local t = parent:CreateTexture(nil, layer)
  shaped[t] = { kind = kind, ring = ring, lock = lock }
  applyShape(t, shaped[t], lock or T.key)
  if c then filled[t] = { c, a }; tint(t, c, a) end
  return t
end

-- Découpe region à la forme voulue, aux dimensions de frame.
function T.Mask(frame, region, kind)
  if not frame.CreateMaskTexture then return end
  local m = frame:CreateMaskTexture()
  if not m or not region.AddMaskTexture then return end
  m:SetAllPoints(frame)
  shaped[m] = { kind = kind, mask = true }
  applyShape(m, shaped[m], T.key)
  region:AddMaskTexture(m)
  return m
end

-- Contour. size 2 : épais.
function T.Box(parent, layer, size, lock)
  local t = T.Plate(parent, layer, size == 2 and "bold" or "card", nil, nil, size ~= 2, lock)
  t:SetAllPoints(parent)
  return { t }
end

function T.PaintBox(box, c, a)
  for _, t in ipairs(box) do
    if a > 0 then tint(t, c, a); t:Show() else t:Hide() end
  end
end

-- Dégradé : du bas vers le haut, ou de gauche à droite (across). Sinon couleur moyenne.
local function gradient(t, lo, la, hi, ha, across)
  local C = _G.CreateColor
  if C and pcall(t.SetGradient, t, across and "HORIZONTAL" or "VERTICAL", C(lo[1], lo[2], lo[3], la), C(hi[1], hi[2], hi[3], ha)) then return end
  local m = mix(lo, hi, 0.5)
  t:SetVertexColor(m[1], m[2], m[3], (la + ha) / 2)
end

-- Barre de progression : rail arrondi, remplissage en dégradé (T.PaintBar). Rend le rail et le remplissage.
function T.Bar(parent, h)
  local rail = _G.CreateFrame("Frame", nil, parent)
  rail:SetHeight(h)
  T.Plate(rail, "BACKGROUND", "bar", T.line, 0.14):SetAllPoints(rail)
  local fill = rail:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", 0, 0)
  fill:SetHeight(h)
  T.Mask(rail, fill, "bar")
  return rail, fill
end

local GREY = { 0.62, 0.62, 0.62 }
function T.PaintBar(t, c, a)
  t:SetColorTexture(c[1], c[2], c[3], a or 1)
  gradient(t, GREY, 1, { 1, 1, 1 }, 1, true)
end

--------------------------------------------------------------------------------
-- Boutons et onglets
--------------------------------------------------------------------------------
local function skinButton(b)
  local key = b.lock or T.key
  local th, game = T.THEMES[key], Sk.STYLE[key].shape == "game"
  if game then
    for _, t in ipairs({ b.back, b.glow }) do if t.ClearTextureSlice then t:ClearTextureSlice() end end
    b.back:SetTexture(BUTTON)
    b.glow:SetTexture(GLOW)
    b.back:SetVertexColor(1, 1, 1, 1)
    b.glow:SetVertexColor(1, 1, 1, 1)
  else
    applyShape(b.back, b.plate, key)
    applyShape(b.glow, b.plate, key)
    tint(b.back, th.dark, 0.80) -- visible même sur fond transparent
    tint(b.glow, th.line, 0.14)
  end
  b.glow:SetBlendMode(game and "ADD" or "BLEND")
  for _, t in ipairs({ b.back, b.glow }) do t:SetTexCoord(0, game and 0.625 or 1, 0, game and 0.6875 or 1) end
  b:SetTint(b.tinted)
end

-- SetTint(couleur) met le bouton en avant, SetTint(nil) le rend neutre. lock : toujours ce thème (aperçus).
function T.Button(parent, text, w, h, lock)
  local b = _G.CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.lock = lock
  local kind = h >= 18 and "card" or "small"
  b.plate = { kind = kind }
  b.back, b.glow = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "HIGHLIGHT")
  b.tint, b.ring = T.Plate(b, "BORDER", kind, nil, nil, nil, lock), T.Plate(b, "ARTWORK", kind, nil, nil, true, lock)
  for _, t in ipairs({ b.back, b.tint, b.glow, b.ring }) do t:SetAllPoints(b) end
  b.box = { b.ring }
  b.label = T.Text(b, "Bold")
  b.label:SetJustifyH("CENTER")
  b.label:SetPoint("CENTER", 0, 0)
  b:SetFontString(b.label)
  T.Say(b, text)
  b.SetTint = function(self, c)
    self.tinted = c
    local key = self.lock or T.key
    local th, game = T.THEMES[key], Sk.STYLE[key].shape == "game"
    tint(self.tint, c or th.line, game and (c and 0.22 or 0) or c and 0.26 or 0.07)
    T.PaintBox(self.box, c or th.line, game and 0 or c and 0.75 or 0.16)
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

-- Onglet. Trait : texte gris ; actif : couleur + trait dessous. Pastille : actif sur un fond arrondi, plein de couleur si strong.
local INK = { 0.06, 0.06, 0.10 } -- texte sur une pastille de couleur
local function paintTab(b)
  local on, pill = b.active, T.style.tabs == "pill"
  T.Color(b.label, not on and T.muted or pill and (b.strong and INK or T.text) or b.color)
  -- Texte foncé sur pastille claire : l'ombre noire le salirait.
  b.label:SetShadowColor(0, 0, 0, on and pill and b.strong and 0 or 0.75)
  if on and not pill then b.line:Show() else b.line:Hide() end
  if pill then b.base:Hide() else b.base:Show() end
  if on and pill then b.pill:Show() else b.pill:Hide() end
end

function T.Tab(parent, label, color, strong)
  local b = _G.CreateFrame("Button", nil, parent)
  b:SetHeight(22)
  b.color, b.strong = color, strong
  b.pill = T.Plate(b, "BACKGROUND", "card", strong and color or T.line, strong and 1 or 0.18)
  b.pill:SetPoint("TOPLEFT", 2, -2)
  b.pill:SetPoint("BOTTOMRIGHT", -2, 2)
  b.label = T.Text(b, "Tab")
  b.label:SetJustifyH("CENTER")
  b.label:SetPoint("LEFT", 2, 0)
  b.label:SetPoint("RIGHT", -2, 0)
  T.Say(b.label, label)
  local hl = T.Plate(b, "HIGHLIGHT", "card", T.line, 0.10)
  hl:SetPoint("TOPLEFT", 2, -2)
  hl:SetPoint("BOTTOMRIGHT", -2, 2)
  b.base = T.Fill(b, "BACKGROUND", T.line, 0.14)
  b.line = T.Fill(b, "ARTWORK", color, 1)
  for t, h in pairs({ [b.base] = 1, [b.line] = 2 }) do
    t:SetHeight(h)
    t:SetPoint("BOTTOMLEFT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", 0, 0)
  end
  b:SetScript("OnEnter", function(self) if not self.active then T.Color(self.label, T.text) end end)
  b:SetScript("OnLeave", function(self) if not self.active then T.Color(self.label, T.muted) end end)
  tabs[b] = true
  paintTab(b)
  return b
end

function T.SetTab(b, active)
  if b.active == active then return end -- redessiné chaque seconde : ne pas effacer le survol
  b.active = active
  paintTab(b)
end

-- Bandeau sombre derrière un groupe d'onglets en pastilles (invisible avec les onglets à trait).
local bars = {}
function T.TabBar(parent)
  local t = T.Plate(parent, "BORDER", "card")
  bars[t] = true
  T.PaintTabBar(t)
  return t
end
function T.PaintTabBar(t) tint(t, { 0, 0, 0 }, T.style.tabs == "pill" and 0.32 or 0) end

--------------------------------------------------------------------------------
-- Décor d'une fenêtre (f.bg = son fond) : couches d'images de Skins.lua, découpées à la forme de la fenêtre. Rien n'est animé.
--------------------------------------------------------------------------------
-- Blason (Classe, Faction) dans le coin de la fenêtre.
local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
local FACTION_CRESTS = { Horde = { 0.08, 0.58, 0.045, 0.545 }, Alliance = { 0.07, 0.58, 0.06, 0.57 } }

local function crestDecor(f)
  local d = _G.CreateFrame("Frame", nil, f)
  d:SetAllPoints(f)
  if f.isMain then
    d.ring = T.Circle(d, "ARTWORK", 24)
    d.crest = d:CreateTexture(nil, "OVERLAY")
    d.crest:SetPoint("CENTER", f, "TOPLEFT", 1, -1)
    d.ring:SetPoint("CENTER", d.crest, "CENTER", 0, 0)
  end
  return d
end

local function paintCrest(d, th)
  if not d.crest then return end
  local class = th.classFile and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[th.classFile]
  local tc = class or th.faction and FACTION_CRESTS[th.faction]
  if tc then
    d.crest:SetTexture(class and CLASS_ICONS or "Interface\\TargetingFrame\\UI-PVP-" .. th.faction)
    d.crest:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
    d.crest:SetSize(class and 20 or 30, class and 20 or 30)
    d.ring:SetColorTexture(th.line[1], th.line[2], th.line[3], 1)
    d.crest:Show()
  else
    d.crest:Hide()
  end
  if class then d.ring:Show() else d.ring:Hide() end
end

-- Mascottes : modèles du jeu (CreatureDisplayInfo), posés sur le bord du haut. cam, z, y : cadrage réglé en jeu.
-- anims : jouées à tour de rôle à chaque clic, seulement celles que le modèle a (vu en jeu : le gobelin 1140
-- bricole 62 et tire 49, la goule 137 dévore 61, griffe 16 et incante 54 ; ni l'un ni l'autre n'a 68, 69, 70 ou 74).
T.MASCOTS = {
  murloc = { display = 15394, icon = "Interface\\Icons\\INV_Misc_Head_Murloc_01", cam = 1.15, z = 0, y = -16, size = 110, anims = { 69, 68 } },
  goblin = { display = 1140, icon = "Interface\\Icons\\INV_Misc_Coin_01", cam = 0.75, z = 0.2, y = -19, anims = { 62, 49, 68, 70 } },
  scourge = { display = 137, icon = "Interface\\Icons\\Spell_Shadow_RaiseDead", cam = 1.15, z = 0.1, y = -19, size = 90, anims = { 61, 16, 54, 74 } },
}
local FALLBACK = { 61, 62, 49, 16, 17, 54, 53, 32, 60 } -- si le modèle n'a aucune des animations prévues

local function mascotPlay(m)
  local model, sc = m.model, m.scene
  if not model then return end
  if not m.anims then
    local list = {}
    local function keep(ids)
      for _, a in ipairs(ids) do
        if not model.HasAnimation or model:HasAnimation(a) ~= false then list[#list + 1] = a end
      end
    end
    keep(sc.anims)
    if #list == 0 then keep(FALLBACK) end
    if #list == 0 then list = { sc.anims[1] } end
    m.anims, m.turn = list, 0
  end
  m.turn = m.turn % #m.anims + 1
  pcall(model.SetAnimation, model, m.anims[m.turn])
  if _G.C_Timer then _G.C_Timer.After(4, function() pcall(model.SetAnimation, model, 0) end) end
end

local function mascot(f, sc)
  local m = _G.CreateFrame("Button", nil, f)
  m.scene = sc
  m:SetSize(sc.size or 70, sc.size or 70)
  m:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -80, sc.y) -- les pieds sur le bord du haut
  m:SetHitRectInsets(0, 0, 0, -sc.y) -- le bas du cadre, sur la fenêtre, laisse passer les clics vers les boutons
  local ok, model = pcall(_G.CreateFrame, "PlayerModel", nil, m)
  if ok and model and model.SetDisplayInfo then
    model:SetAllPoints(m)
    -- Refait quand le modèle a fini de charger (sinon le jeu recadre à sa façon).
    local function pose()
      pcall(model.SetPortraitZoom, model, 0)
      pcall(model.SetCamDistanceScale, model, sc.cam)
      pcall(model.SetRotation, model, -0.35)
      pcall(model.SetPosition, model, 0, 0, sc.z)
    end
    model:SetScript("OnModelLoaded", function() m.anims = nil; pose() end) -- ses animations ne sont connues qu'une fois chargé
    pcall(model.SetDisplayInfo, model, sc.display)
    pose()
    model:EnableMouse(false)
    m.model = model
  else
    m.icon = T.Circle(m, "ARTWORK", 30)
    m.icon:SetTexture(sc.icon)
    m.icon:SetPoint("BOTTOM", 0, 4)
  end
  m:SetScript("OnClick", mascotPlay)
  return m
end

-- En plus du décor : f[clé .. "Deco"], sur la fenêtre principale pour les mascottes.
local EXTRA = { class = { make = crestDecor, paint = paintCrest }, faction = { make = crestDecor, paint = paintCrest } }
for key, sc in pairs(T.MASCOTS) do
  EXTRA[key] = { paint = function() end, make = function(f)
    local d = _G.CreateFrame("Frame", nil, f)
    d:SetAllPoints(f)
    if f.isMain then d.mascot = mascot(f, sc) end
    return d
  end }
end

-- Place les couches selon la taille de la fenêtre : rien n'est écrasé, ce qui dépasse est coupé.
function T.FitDecor(f)
  local art = f.art
  local w, h = f:GetWidth(), f:GetHeight()
  if not art or type(w) ~= "number" or type(h) ~= "number" or w < 1 or h < 1 then return end
  if art.w == w and art.h == h and not art.dirty then return end
  art.w, art.h, art.dirty = w, h, nil
  local zoom = math.min(1.5, math.max(w, h * 0.6) / 340)
  for i, l in ipairs(art.scene.layers) do
    local t = art[i]
    t:ClearAllPoints()
    if l.at == "cover" then
      local side = math.max(w, h)
      t:SetTexCoord(0, w / side, 0, h / side)
      t:SetAllPoints(f)
    elseif l.at == "bottom" or l.at == "top" then
      local ratio = l.file == "peaks" and 1 or 0.5 -- hauteur / largeur de l'image
      local high = math.max(1, math.min(w * ratio * l.k, h * 0.9))
      local part = math.min(1, w * ratio / high)
      t:SetTexCoord(0.5 - part / 2, 0.5 + part / 2, 0, 1)
      local side = l.at:upper()
      t:SetPoint(side .. "LEFT", f, side .. "LEFT", 0, 0)
      t:SetPoint(side .. "RIGHT", f, side .. "RIGHT", 0, 0)
      t:SetHeight(high)
    elseif l.at == "spot" then
      t:SetTexCoord(0, 1, 0, 1)
      t:SetSize(l.w * zoom, l.h * zoom)
      t:SetPoint("CENTER", f, "TOPLEFT", w * l.x, -h * l.y)
    elseif l.at == "center" then
      local side = math.floor(math.min(w, h) * 0.8)
      t:SetTexCoord(0, 1, 0, 1)
      t:SetSize(side, side)
      t:SetPoint("CENTER", f, "CENTER", 0, 0)
    else -- voile : les trois quarts du bas
      t:SetTexCoord(0, 1, 0, 1)
      t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
      t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
      t:SetHeight(math.max(1, h * 0.78))
    end
  end
end

local SKY_BODY = { moon = true, disc = true } -- lune, soleil : un seul, sur la fenêtre principale
local function paintLayers(f, a, panel)
  local art = f.art
  local scene = art.scene
  for i, l in ipairs(scene.layers) do
    local t = art[i]
    if not t then
      t = f:CreateTexture(nil, "BACKGROUND", nil, math.min(7, i - 7)) -- entre le fond (-8) et le contenu ; 7 est le maximum du jeu
      art[i] = t
      if art.mask then t:AddMaskTexture(art.mask) end
    end
    local alpha = panel and SKY_BODY[l.file] and 0 or l.a * a
    if l.emblem then art.emblem = t end
    if alpha < 0.01 then t:Hide()
    elseif l.at == "veil" then
      t:SetAlpha(1)
      t:SetColorTexture(1, 1, 1, 1)
      gradient(t, l.c, alpha, l.c, 0)
      t:Show()
    else
      local game = type(l.file) == "number" or l.file:find("\\", 1, true) -- image du jeu
      t:SetTexture(game and l.file or MEDIA .. l.file .. ".png")
      t:SetDesaturated(type(l.file) == "number")
      local c = l.c or { 1, 1, 1 }
      t:SetVertexColor(c[1], c[2], c[3], 1)
      t:SetAlpha(alpha)
      t:Show()
    end
  end
  for i = #scene.layers + 1, #art do art[i]:Hide() end
end

-- a : opacité du fond. panel : fond des petites fenêtres. what : heure ou lieu imposé.
function T.Decorate(f, a, key, panel, what)
  key = key or T.key
  local scene = T.Scene(key, what) -- avant les couleurs : les thèmes dynamiques les remplissent
  local th, game = T.THEMES[key], Sk.STYLE[key].shape == "game"
  local art = f.art
  if not art then
    art = {}
    f.art = art
    f.bg:SetDrawLayer("BACKGROUND", -8)
    if f.CreateMaskTexture then
      art.mask = f:CreateMaskTexture()
      if art.mask then art.mask:SetAllPoints(f); f.bg:AddMaskTexture(art.mask) end
    end
    art.ring = f:CreateTexture(nil, "BORDER")
    art.ring:SetAllPoints(f)
  end
  if art.mask then applyShape(art.mask, { kind = "win", mask = true }, key) end
  local c = panel and th.panel or th.bg
  f.bg:SetHorizTile(game)
  f.bg:SetVertTile(game)
  if game then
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
    art.ring:Hide()
  else
    f.bg:SetVertexColor(1, 1, 1, 1)
    if scene.sky then
      f.bg:SetColorTexture(1, 1, 1, a)
      gradient(f.bg, scene.sky[2], 1, scene.sky[1], 1)
    else
      f.bg:SetColorTexture(c[1], c[2], c[3], a)
    end
    if f.metal then f.metal:Hide() end
    applyShape(art.ring, { kind = "win", ring = true }, key)
    tint(art.ring, th.line, (key == "modern" and 0.18 or key == "aurora" and 0.22 or 0.50) * math.min(1, a * 1.5))
    art.ring:Show()
  end
  if art.scene ~= scene then art.scene, art.dirty = scene, true end
  paintLayers(f, a, panel)
  T.FitDecor(f)
  for k, extra in pairs(EXTRA) do
    local d = f[k .. "Deco"]
    if key == k then
      d = d or extra.make(f)
      f[k .. "Deco"] = d
      d:Show()
      extra.paint(d, th)
      if d.mascot then d.mascot:Show() end
    elseif d then
      d:Hide()
      if d.mascot then d.mascot:Hide() end
    end
  end
end

-- Fond d'une carte (c.bg, c.ring, c.side) : verre clair ou sombre selon le thème, d'autant plus net que la fenêtre est opaque.
function T.PaintCard(c, a)
  local dark = T.style.card == "dark"
  tint(c.bg, dark and { 0, 0, 0 } or T.line, dark and math.min(0.42, a * 0.5) or math.min(0.09, a * 0.12))
  tint(c.ring, T.line, T.style.side and 0 or math.min(0.20, a * 0.25))
  if T.style.side then c.side:Show() else c.side:Hide() end
end

-- fn est rappelé à chaque changement de thème (textes de couleur gardés par les autres fichiers).
function T.OnTheme(fn) listeners[#listeners + 1] = fn; fn() end

function T.SetTheme(key)
  setColors(key)
  T.ApplyFonts(T.flags == "OUTLINE")
  for t, d in pairs(shaped) do applyShape(t, d, d.lock or T.key) end
  for fs, c in pairs(painted) do fs:SetTextColor(c[1], c[2], c[3]) end
  for t, d in pairs(filled) do
    if shaped[t] then tint(t, d[1], d[2]) else t:SetColorTexture(d[1][1], d[1][2], d[1][3], d[2]) end
  end
  for b in pairs(buttons) do skinButton(b) end
  for b in pairs(tabs) do paintTab(b) end
  for t in pairs(bars) do T.PaintTabBar(t) end
  for _, fn in ipairs(listeners) do fn() end
end

function T.Init()
  T.SetTheme(ns.db.theme)
  -- Classe pas encore connue au chargement, ou nouveau lieu (Région dynamique) : repeint aussitôt.
  local fader, FADE = _G.CreateFrame("Frame"), 3 -- durée du fondu, en secondes
  local function stop()
    T.fading = nil
    Sk.StopFade()
    fader:SetScript("OnUpdate", nil)
  end
  local function start(from, to)
    local age, last = 0, 0
    T.fading = to
    Sk.StartFade(from, to)
    fader:SetScript("OnUpdate", function(_, dt)
      if T.key ~= "zone" then return stop() end -- autre thème choisi entre-temps
      age = age + math.min(dt, 0.1)
      if age >= FADE then
        stop()
        local now = Sk.Biome()
        if now ~= to then return start(to, now) end -- encore changé de région pendant le fondu
        return ns.UI.SetTheme("zone")
      end
      local k = age / FADE
      Sk.SetFade(k * k * (3 - 2 * k)) -- départ et arrivée en douceur
      if age - last >= 0.1 then last = age; ns.UI.SetTheme("zone") -- textes et boutons : dix fois par seconde suffisent
      else setColors("zone"); ns.UI.ApplyStyle() end
    end)
  end
  local function check()
    if T.fading then return end
    if T.key == "zone" and T.Stale() and ns.UI and ns.UI.frame and ns.UI.frame:IsShown() then return start(T.sceneSig, Sk.Biome()) end
    local stale = T.key == "class" and T.THEMES.class.classFile ~= T.PlayerClass()
      or T.key == "faction" and T.THEMES.faction.faction ~= T.PlayerFaction() or T.Stale()
    if stale and ns.UI and ns.UI.SetTheme then ns.UI.SetTheme(T.key) end
  end
  T.Check = check
  ns.On("ZONE_CHANGED_NEW_AREA", check)
  -- Écran de chargement : personne ne voit le changement, donc pas de fondu.
  ns.On("PLAYER_ENTERING_WORLD", function()
    if T.fading then stop(); T.sceneSig = nil end
    if T.key == "zone" and T.Stale() then ns.UI.SetTheme("zone") else check() end
  end)
end

--------------------------------------------------------------------------------
-- Menu déroulant : un bouton, la liste s'ouvre dessous. items : { clé, texte }. pick(clé) au clic.
--------------------------------------------------------------------------------
function T.Dropdown(parent, w, items, pick)
  local b = T.Button(parent, "", w, 20)
  local arrow = b:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  arrow:SetSize(11, 11)
  arrow:SetPoint("RIGHT", -6, 0)
  pcall(arrow.SetRotation, arrow, -math.pi / 2) -- vers le bas
  local m = _G.CreateFrame("Frame", nil, b)
  b.menu, b.items = m, {}
  m:SetFrameStrata("FULLSCREEN_DIALOG")
  m:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -3)
  m:SetSize(w, #items * 20 + 8)
  m:EnableMouse(true)
  T.Plate(m, "BACKGROUND", "card", T.dark, 0.98):SetAllPoints(m)
  T.Plate(m, "BORDER", "card", T.line, 0.35, true):SetAllPoints(m)
  for i, it in ipairs(items) do
    local o = _G.CreateFrame("Button", nil, m)
    b.items[it[1]] = o
    o:SetSize(w - 8, 20)
    o:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
    T.Plate(o, "HIGHLIGHT", "small", T.line, 0.14):SetAllPoints(o)
    o.on = T.Plate(o, "BACKGROUND", "small", T.gold, 0.22)
    o.on:SetAllPoints(o)
    o.label = T.Text(o, "Small")
    o.label:SetPoint("LEFT", 8, 0)
    T.Say(o.label, it[2])
    o.SetTint = function(self, c)
      if c then self.on:Show() else self.on:Hide() end
      T.Color(self.label, c or T.text)
      if c then T.Say(b, it[2]) end
    end
    o:SetScript("OnClick", function() m:Hide(); pick(it[1]) end)
  end
  m:Hide()
  b:SetScript("OnClick", function() if m:IsShown() then m:Hide() else m:Show() end end)
  parent:HookScript("OnHide", function() m:Hide() end)
  return b
end

--------------------------------------------------------------------------------
-- Courbe : l'or par heure au fil de la session. Une ligne, et des colonnes pâles dessous.
--------------------------------------------------------------------------------
function T.Spark(parent)
  local s = _G.CreateFrame("Frame", nil, parent)
  s.lines, s.cols = {}, {}
  return s
end

-- points : valeurs de la plus ancienne à la plus récente. Redessinée seulement si quelque chose a changé.
function T.DrawSpark(s, points, c)
  local n, w, h = points and #points or 0, s:GetWidth() or 0, s:GetHeight() or 0
  if n < 2 or w < 10 then s:Hide(); s.sig = nil; return end
  local sig = table.concat({ n, points[1], points[n], points.step or 0, points.at or 0, w, c[1], c[2], c[3] }, "|")
  s:Show()
  if s.sig == sig then return end
  s.sig = sig
  local lo, hi = points[1], points[1]
  for i = 2, n do lo, hi = math.min(lo, points[i]), math.max(hi, points[i]) end
  local function Y(v) return hi > lo and 2 + (v - lo) / (hi - lo) * (h - 4) or h / 2 end
  local cols = math.floor(w / 2)
  for i = 1, cols do
    local t = s.cols[i]
    if not t then
      t = s:CreateTexture(nil, "BACKGROUND")
      s.cols[i] = t
      t:SetPoint("BOTTOMLEFT", (i - 1) * 2, 0)
    end
    local at = 1 + (i - 0.5) / cols * (n - 1)
    local k = math.min(n - 1, math.floor(at))
    t:SetSize(2, math.max(1, Y(points[k]) + (Y(points[k + 1]) - Y(points[k])) * (at - k)))
    t:SetColorTexture(c[1], c[2], c[3], 0.20)
    t:Show()
  end
  for i = cols + 1, #s.cols do s.cols[i]:Hide() end
  for i = 1, n - 1 do
    local l = s.lines[i] or s.CreateLine and s:CreateLine(nil, "ARTWORK")
    if not l then break end
    s.lines[i] = l
    l:SetThickness(1.5)
    l:SetColorTexture(c[1], c[2], c[3], 1)
    l:SetStartPoint("BOTTOMLEFT", s, (i - 1) * w / (n - 1), Y(points[i]))
    l:SetEndPoint("BOTTOMLEFT", s, i * w / (n - 1), Y(points[i + 1]))
    l:Show()
  end
  for i = n, #s.lines do s.lines[i]:Hide() end
end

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
  local track = T.Plate(s, "BACKGROUND", "bar", T.line, 0.22)
  track:SetHeight(4)
  track:SetPoint("LEFT", 0, 0)
  track:SetPoint("RIGHT", 0, 0)
  local thumb = T.Plate(s, "OVERLAY", "mini", T.gold, 1)
  thumb:SetSize(9, 14)
  s:SetThumbTexture(thumb)
  return s, value
end

--------------------------------------------------------------------------------
-- Liste : lignes { left, middle, right, icon, sign, indent, h, font, fill, tip, id, link, click, del, delTip }.
-- Colonnes de droite alignées ; s.col = largeur de la dernière.
--------------------------------------------------------------------------------
function T.HideTip()
  if _G.GameTooltip then _G.GameTooltip:Hide() end
  if T.HideItem then T.HideItem() end
end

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
  if not d.tip then T.ShowItem(row, d); return end -- objet : fiche de GFT (Detail.lua)
  G:SetOwner(row, "ANCHOR_RIGHT")
  d.tip(G)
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
  row.fill = T.Plate(row, "BACKGROUND", "small", T.line, 0.09)
  row.fill:SetPoint("TOPLEFT", 0, -1)
  row.fill:SetPoint("BOTTOMRIGHT", 0, 1)
  T.Plate(row, "HIGHLIGHT", "small", T.line, 0.10):SetAllPoints(row)
  -- Icône aux coins ronds, contour de la couleur de qualité
  local at = _G.CreateFrame("Frame", nil, row)
  row.icon, row.iconAt = at:CreateTexture(nil, "ARTWORK"), at
  row.icon:SetAllPoints(at)
  T.Mask(at, row.icon, "icon")
  row.edge = T.Plate(at, "OVERLAY", "mini", nil, nil, true)
  row.edge:SetAllPoints(at)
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
  bar.thumb = T.Plate(bar, "OVERLAY", "bar", T.muted, 0.7)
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
  local visible = s:GetHeight() or 0
  if s.fitH == h and s.fitV == visible then return end -- redessiné chaque seconde : rien à refaire
  s.fitH, s.fitV = h, visible
  s.child:SetHeight(h)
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

-- Les listes sont redessinées chaque seconde : on ne rappelle le jeu que pour ce qui a changé.
local SLOTS = { "left", "middle", "right" }
local function show(w, on)
  if w.gs ~= on then w.gs = on; if on then w:Show() else w:Hide() end end
end
local function setText(fs, text)
  if fs.gt ~= text then fs.gt = text; fs:SetText(text) end
end

function T.SetRows(s, list, empty)
  setText(s.text, #list == 0 and empty or "")
  local y, col = 0, s.col
  for i, d in ipairs(list) do
    local row = getRow(s, i)
    row.data = d
    local h = d.h or 20
    if row.ly ~= y or row.lh ~= h then
      row.ly, row.lh = y, h
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, -y)
      row:SetPoint("TOPRIGHT", 0, -y)
      row:SetHeight(h)
    end
    show(row.fill, d.fill and true or false)
    setText(row.sign, d.sign or "")
    local x = (d.indent or 0) + (d.sign and 18 or 4)
    if row.disc then row.disc:Hide() end
    if d.disc then x = d.disc(row, x) end -- portrait rond : dessiné par DungeonUI
    local icon = row.icon
    if d.icon then
      local c = d.coord or false
      if icon.gi ~= d.icon then icon.gi = d.icon; icon:SetTexture(d.icon) end
      if icon.gc ~= c then
        icon.gc = c
        if c then icon:SetTexCoord(c[2], c[3], c[4], c[5]) else icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end -- sans le bord des icônes
      end
      if icon.gx ~= x or icon.gh ~= h then
        icon.gx, icon.gh = x, h
        row.iconAt:SetSize(h - 4, h - 4)
        row.iconAt:ClearAllPoints()
        row.iconAt:SetPoint("LEFT", x - 2, 0)
      end
      local q = d.quality or 1
      if icon.gq ~= q then
        icon.gq = q
        local colors = _G.ITEM_QUALITY_COLORS
        local qc = type(colors) == "table" and colors[q]
        if qc and qc.r then row.edge:SetVertexColor(qc.r, qc.g, qc.b, q > 1 and 0.95 or 0.35) else row.edge:SetVertexColor(1, 1, 1, 0.30) end
      end
      show(row.iconAt, true)
      x = x + h + 2
    else
      show(row.iconAt, false)
    end
    local edge = d.del and 20 or 4
    show(row.del, d.del and true or false)
    local font = d.font or "GPHFontSmall"
    local newFont = row.font ~= font
    row.font = font
    for _, k in ipairs(SLOTS) do
      local fs, c = row[k], d.muted and T.muted or k == "left" and d.color or T.text
      if newFont then fs:SetFontObject(font); fs.gc = nil end -- la police remet sa couleur
      if fs.gc ~= c then fs.gc = c; T.Color(fs, c) end
      setText(fs, d[k] or "")
    end
    local mid = d.middle and true or false
    if row.lx ~= x or row.le ~= edge or row.lc ~= col or row.lm ~= mid then
      row.lx, row.le, row.lc, row.lm = x, edge, col, mid
      for _, k in ipairs(SLOTS) do row[k]:ClearAllPoints() end
      row.right:SetPoint("RIGHT", -edge, 0)
      row.middle:SetPoint("RIGHT", -(edge + col), 0)
      row.left:SetPoint("LEFT", x, 0)
      row.left:SetPoint("RIGHT", mid and row.middle or row.right, "LEFT", -6, 0) -- trop long : coupé
    end
    show(row, true)
    y = y + h
  end
  for i = #list + 1, #s.rows do show(s.rows[i], false) end
  fit(s, math.max(y, 20))
end

-- Objet : icône, couleur de qualité, nom sans crochets.
-- L'icône d'un objet ne change jamais : demandée au jeu une fois (les listes sont redessinées chaque seconde).
local icons = {}
function T.ItemIcon(id)
  local icon = id and icons[id]
  if icon then return icon end
  local C = _G.C_Item
  icon = C and ns.Call(C.GetItemIconByID, id)
  if not icon then return "Interface\\Icons\\INV_Misc_QuestionMark" end
  if id then icons[id] = icon end
  return icon
end

-- Gris, bleu et violet du jeu, éclaircis : les vrais se lisent mal sur un ciel ou une forêt.
T.CLEAR = { [0] = "|cffb2b2b8", [3] = "|cff6fb6ff", [4] = "|cffc68aff" }
function T.ItemName(e, name)
  local colors = _G.ITEM_QUALITY_COLORS
  local c = type(colors) == "table" and colors[e.quality or 1]
  name = type(e.link) == "string" and e.link:match("|h%[(.-)%]|h") or e.name or name or (L"objet " .. tostring(e.id))
  return (T.CLEAR[e.quality or 1] or c and c.hex or T.TEXT) .. name .. "|r"
end
