-- Skins.lua : le décor de chaque thème. Des images blanches (dossier Media) posées en couches et teintées : ciel, montagnes,
-- arbres, tours... Rien ne bouge, sauf un fondu de trois secondes en changeant de région. Deux thèmes se recalculent : « Heure dynamique » (aurora) et « Région dynamique » (zone).
local _, ns = ...
local Sk = ns.Module("Skins")

local function C(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end

--------------------------------------------------------------------------------
-- Style des boutons, cartes et onglets.
-- shape : coins « round » (ronds), « cut » (coupés), « game » (pierre et métal du jeu). tabs : « pill » (pastille) ou « line » (trait).
-- slot : forme des cases de resets et des boss tués (pips). card : fond des cartes, sombre (« dark ») ou clair (« light »).
--------------------------------------------------------------------------------
Sk.STYLE = {
  modern = { shape = "round", tabs = "pill", slot = "round", card = "light" },
  aurora = { shape = "round", tabs = "pill", slot = "round", card = "light" },
  zone = { shape = "round", tabs = "line", slot = "slant", card = "dark", pips = true },
  holo = { shape = "cut", tabs = "line", slot = "slant", card = "dark", side = true },
  classic = { shape = "game", tabs = "line", slot = "round", card = "dark" },
  class = { shape = "round", tabs = "pill", slot = "round", card = "dark" },
  faction = { shape = "cut", tabs = "line", slot = "slant", card = "dark" },
  murloc = { shape = "round", tabs = "pill", slot = "round", card = "dark" },
  goblin = { shape = "round", tabs = "pill", slot = "round", card = "dark" },
  scourge = { shape = "cut", tabs = "line", slot = "slant", card = "dark" },
}

--------------------------------------------------------------------------------
-- Couches, du fond vers l'avant : { image, couleur, opacité, place, ... }
-- place : « cover » remplit la fenêtre ; « top » / « bottom » collé en haut / en bas sur toute la largeur (k : agrandissement) ;
-- « spot » au point x, y (parts de la fenêtre), taille w × h ; « veil » : voile sombre en dégradé, pour lire les listes.
--------------------------------------------------------------------------------
local function cover(file, c, a) return { file = file, c = c, a = a, at = "cover" } end
local function bottom(file, c, k, a) return { file = file, c = c, a = a or 1, at = "bottom", k = k or 1 } end
local function top(file, c, a, k) return { file = file, c = c, a = a, at = "top", k = k or 1 } end
local function spot(file, c, a, x, y, w, h) return { file = file, c = c, a = a, at = "spot", x = x, y = y, w = w, h = h or w } end
local function veil(c, a) return { c = c, a = a, at = "veil" } end

--------------------------------------------------------------------------------
-- Heure dynamique : le ciel à l'heure du jeu. Entre deux repères, tout fond doucement de l'un vers l'autre.
--------------------------------------------------------------------------------
-- top, low : haut et bas du ciel ; a1, a2 : aurore (couleur, opacité) ; glow : lueur à l'horizon ; stars, clouds : opacités ;
-- cloud : couleur des nuages ; far, near : montagnes ; veil : voile derrière les listes ; gold, violet : accents Farming et Donjon.
local function sky(h, t, low, a1, a1a, a2, a2a, glow, glowa, stars, cloud, clouds, far, near, v, gold, violet, muted)
  return { h = h, top = C(t), low = C(low), a1 = C(a1), a1a = a1a, a2 = C(a2), a2a = a2a, glow = C(glow), glowa = glowa, stars = stars,
    cloud = C(cloud), clouds = clouds, far = C(far), near = C(near), veil = v, gold = C(gold), violet = C(violet), muted = C(muted) }
end
local NIGHT = { "1b1747", "0c1030", "7b5cff", 0.62, "35e0b4", 0.50, "3a2a78", 0.30, 0.95, "8a90c8", 0, "10143a", "080a20", 0.35, "ffd166", "b7a2ff", "a9b0d2" }
local unpack = table.unpack or _G.unpack
local function night(h) return sky(h, unpack(NIGHT)) end
Sk.SKY = {
  night(0), night(4.5),
  sky(5.75, "2a2560", "8a4a78", "a06cff", 0.25, "ff8fb0", 0.18, "ff9a78", 0.55, 0.45, "d88aa8", 0.30, "3a2450", "160f2c", 0.40, "ffcf85", "f0a8d8", "c8b4d4"),
  sky(6.75, "3f4a8c", "d8825e", "ffb07a", 0.10, "ff9a8a", 0.10, "ffc27a", 0.75, 0.08, "ffc0a0", 0.40, "5a3a55", "231a34", 0.60, "ffd98a", "ffb4a8", "d8c4cc"),
  sky(8.5, "2f6aa8", "7fb2cc", "ffffff", 0, "ffffff", 0, "ffe6b0", 0.50, 0, "ffffff", 0.45, "2f5a6c", "14303c", 0.60, "ffe08a", "a8dcff", "c0d4e2"),
  sky(12, "1c5fa8", "5aa6d8", "ffffff", 0, "ffffff", 0, "e8f8ff", 0.35, 0, "ffffff", 0.60, "26607a", "10343e", 0.58, "ffe27a", "9fdcff", "c2dcec"),
  sky(16, "2a5c9c", "86a8b8", "ffffff", 0, "ffffff", 0, "ffe0a0", 0.50, 0, "fff0d8", 0.50, "3a5a62", "18302f", 0.60, "ffdc7a", "a8d4ff", "c6d2dc"),
  sky(18.5, "46407e", "e07a3c", "ff9a5c", 0.10, "ff7a6a", 0.10, "ffb050", 0.85, 0.05, "ffa880", 0.55, "5e2e44", "24142a", 0.60, "ffcf70", "ffb08a", "dcc0bc"),
  sky(20, "2c2360", "8c3a68", "9a62ff", 0.28, "ff7aa0", 0.18, "e0608a", 0.45, 0.45, "b070a0", 0.30, "331c4a", "140c28", 0.40, "ffcc78", "dca0f0", "c4b0d4"),
  night(21.75), night(24),
}

local function lerp(a, b, t)
  if type(a) == "table" then return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
  return a + (b - a) * t
end

-- Heure du jeu (celle de la minicarte), en heures : 18.5 = 18 h 30.
function Sk.Hour()
  local h, m = ns.Call("GetGameTime")
  if type(h) ~= "number" or type(m) ~= "number" then return 0 end
  return (h + m / 60) % 24
end

function Sk.Sky(hour)
  for i = 2, #Sk.SKY do
    local a, b = Sk.SKY[i - 1], Sk.SKY[i]
    if hour <= b.h then
      local t, out = (hour - a.h) / (b.h - a.h), {}
      for k, v in pairs(a) do out[k] = lerp(v, b[k], t) end
      return out
    end
  end
  return Sk.SKY[1]
end

local WARM, WHITE = C("ffd890"), C("fffaf0")
local function skyScene(hour)
  local s = Sk.Sky(hour)
  local layers = { cover("stars", WHITE, s.stars) }
  -- Le soleil monte de 5 h 30 à 12 h 30 puis redescend jusqu'à 19 h 30 ; la lune prend le relais.
  local day = (hour - 5.5) / 14
  if day > 0 and day < 1 then
    local up = math.sin(day * math.pi)
    local c, x, y = lerp(C("ff9a50"), WHITE, up), 0.08 + 0.84 * day, 0.50 - 0.40 * up
    layers[#layers + 1] = spot("glow", lerp(C("ff8a48"), WARM, up), 0.55, x, y, 230)
    layers[#layers + 1] = spot("disc", c, 0.38, x, y, 40 - 10 * up)
  else
    local n = ((hour - 19.5) % 24) / 10
    local fade = math.min(1, n * 6, (1 - n) * 6)
    local up = math.sin(n * math.pi)
    layers[#layers + 1] = spot("glow", C("a9b8ff"), 0.30 * fade, 0.08 + 0.84 * n, 0.46 - 0.38 * up, 120)
    layers[#layers + 1] = spot("moon", C("dfe4ff"), 0.36 * fade, 0.08 + 0.84 * n, 0.46 - 0.38 * up, 28)
  end
  layers[#layers + 1] = spot("glow", s.a1, s.a1a * 0.75, 0.10, 0.32, 380, 300)
  layers[#layers + 1] = spot("glow", s.a2, s.a2a * 0.70, 0.92, 0.10, 340, 260)
  layers[#layers + 1] = top("aurora", s.a2, s.a2a * 0.42, 1.25)
  layers[#layers + 1] = top("clouds", s.cloud, s.clouds, 1.2)
  layers[#layers + 1] = spot("glow", s.glow, s.glowa * 0.8, 0.5, 0.60, 620, 280)
  layers[#layers + 1] = bottom("far", s.far, 1.9)
  layers[#layers + 1] = bottom("near", s.near, 1.35)
  layers[#layers + 1] = veil({ 0.02, 0.03, 0.08 }, s.veil)
  return { sky = { s.top, s.low }, layers = layers }, s
end

--------------------------------------------------------------------------------
-- Région dynamique : un décor par type de lieu.
--------------------------------------------------------------------------------
-- gold, violet : accents Farming et Donjon ; top, low : ciel ; far, near : silhouettes ; glow : lueur.
local function biome(d, layers)
  local b = {}
  for k, v in pairs(d) do b[k] = type(v) == "string" and C(v) or v end
  b.layers = layers(b)
  return b
end
local function haze(b, a, y) return spot("glow", b.glow, a or 0.6, 0.5, y or 0.45, 560, 300) end

Sk.BIOMES = {
  -- Rochenoire, Steppes ardentes, Gorge des Vents brûlants, Ragefeu, Onyxia
  lava = biome({ gold = "ffb25a", violet = "ff9d4d", muted = "e0c0ac", line = "ff9a50", dark = "240a08", top = "4a130c", low = "b23c12", far = "3c0f10", near = "1c0709", glow = "ff8a2a" },
    function(b) return { haze(b, 0.75, 0.42), bottom("peaks", b.far, 1.25), cover("motes", C("ffa03a"), 0.75), bottom("near", b.near, 1.5), veil({ 0.07, 0.02, 0.02 }, 0.62) } end),
  -- Strangleronce, Un'Goro, îles Sombrelance
  jungle = biome({ gold = "ffd86a", violet = "7fe6a0", muted = "b4d4c0", line = "7fe6a0", dark = "08201a", top = "134a42", low = "4f9a5a", far = "14503c", near = "0a2a20", glow = "c8f08a" },
    function(b) return { haze(b, 0.5, 0.35), cover("rays", C("e8ffb0"), 0.22), bottom("far", C("1c6248"), 1.9), bottom("palms", b.near, 1.7), cover("motes", C("d8ff9a"), 0.35), veil({ 0.02, 0.08, 0.06 }, 0.55) } end),
  -- Tanaris, Silithus, Zul'Farrak, Terres ingrates
  desert = biome({ gold = "ffd06a", violet = "ffc27a", muted = "e4d0ac", line = "ffcf8a", dark = "2a1a0c", top = "3a5a88", low = "e0a860", far = "9a6432", near = "5a3418", glow = "ffe6a0" },
    function(b) return { spot("disc", C("fff0c8"), 0.5, 0.72, 0.13, 30), spot("glow", b.glow, 0.7, 0.72, 0.13, 260), bottom("dunes", b.far, 1.75), bottom("near", C("7a4a24"), 1.15), bottom("dunes", b.near, 0.95), veil({ 0.12, 0.06, 0.02 }, 0.62) } end),
  -- Uldaman, terrasse du Façonneur, fouilles
  ruins = biome({ gold = "ffd27a", violet = "f0c080", muted = "dcc8a4", line = "e8b868", dark = "20140a", top = "4a3214", low = "a8742e", far = "3c2814", near = "20140c", glow = "ffd890" },
    function(b) return { haze(b, 0.55, 0.40), cover("rays", C("ffe0a0"), 0.28), bottom("columns", b.far, 1.8), bottom("near", b.near, 0.8), cover("motes", C("ffe0a0"), 0.40), veil({ 0.07, 0.04, 0.02 }, 0.62) } end),
  -- Elwynn, Marche de l'Ouest, Hautebrande, Arathi
  forest = biome({ gold = "ffdc7a", violet = "b4e888", muted = "c4d8c0", line = "a8dc88", dark = "0c2016", top = "2c6a94", low = "8cc09a", far = "2c6448", near = "12342a", glow = "fff0b0" },
    function(b) return { top("clouds", WHITE, 0.45, 1.2), haze(b, 0.5, 0.35), bottom("far", b.far, 1.9), bottom("oaks", b.near, 1.5), veil({ 0.02, 0.08, 0.06 }, 0.50) } end),
  -- Loch Modan, Pins-Argentés, Hinterlands, Alterac
  pines = biome({ gold = "ffd884", violet = "9fd8e0", muted = "b8ccd4", line = "8cc4d0", dark = "0a1a22", top = "20405e", low = "6a94a0", far = "264c5a", near = "0c222c", glow = "c8e4e8" },
    function(b) return { top("clouds", C("d0e0e8"), 0.35, 1.2), haze(b, 0.4, 0.38), bottom("far", b.far, 2.1), bottom("pines", b.near, 1.6), veil({ 0.02, 0.05, 0.08 }, 0.52) } end),
  -- Berceau-de-l'Hiver, Dun Morogh, vallée d'Alterac
  snow = biome({ gold = "ffe29a", violet = "a8dcff", muted = "bcd0e8", line = "a8d4ff", dark = "0c1a34", top = "15305e", low = "5a8cc0", far = "6a94c0", near = "16305a", glow = "cfe8ff" },
    function(b) return { spot("moon", WHITE, 0.55, 0.58, 0.09, 26), spot("glow", b.glow, 0.45, 0.58, 0.09, 170), top("aurora", C("7ae0ff"), 0.22, 1.2), bottom("far", C("4a78ac"), 2.0), bottom("pines", b.near, 1.45), cover("motes", WHITE, 0.60), veil({ 0.02, 0.05, 0.14 }, 0.52) } end),
  -- Teldrassil, Orneval, Sombrivage, Reflet-de-Lune, Hyjal
  moonwood = biome({ gold = "ffd8a0", violet = "c8a8ff", muted = "c0b8e0", line = "b498f0", dark = "150e30", top = "241c5a", low = "6a4a9c", far = "3a2c70", near = "150f34", glow = "b8a0ff" },
    function(b) return { cover("stars", WHITE, 0.7), spot("moon", C("e8e0ff"), 0.6, 0.60, 0.09, 30), spot("glow", b.glow, 0.5, 0.60, 0.09, 200), bottom("pines", b.far, 2.0), bottom("oaks", b.near, 1.5), cover("motes", C("a8f0ff"), 0.45), veil({ 0.04, 0.02, 0.10 }, 0.50) } end),
  -- Maleterres, Tirisfal, Stratholme, Scholomance, Ombrecroc, Naxxramas
  undead = biome({ gold = "dfe07a", violet = "a8e070", muted = "c4ccb0", line = "98c860", dark = "121a0e", top = "1c2a1c", low = "6a7a34", far = "2a3820", near = "10180e", glow = "c0e060" },
    function(b) return { haze(b, 0.45, 0.40), top("clouds", C("a8b878"), 0.25, 1.3), bottom("spires", b.far, 1.75), bottom("deadwood", b.near, 1.25), veil({ 0.03, 0.05, 0.02 }, 0.55) } end),
  -- Bois de la Pénombre, défilé de Deuillevent, Gilneas, Gangrebois
  haunted = biome({ gold = "ffd08a", violet = "b0b8e8", muted = "b8bcd0", line = "98a0d0", dark = "10121e", top = "12142c", low = "4a4a70", far = "26284a", near = "0c0d1c", glow = "9aa0d8" },
    function(b) return { cover("stars", WHITE, 0.35), spot("moon", C("e8ecff"), 0.65, 0.60, 0.10, 34), spot("glow", b.glow, 0.6, 0.60, 0.10, 210), bottom("far", b.far, 1.8), bottom("deadwood", b.near, 1.7), veil({ 0.03, 0.03, 0.08 }, 0.48) } end),
  -- Cavernes, Maraudon, Gnomeregan, barrow
  cave = biome({ gold = "ffd68a", violet = "8ce8e0", muted = "b4ccd0", line = "70c8c8", dark = "0a1a1e", top = "0c2028", low = "2a6a70", far = "123a42", near = "081a20", glow = "60e0d8" },
    function(b) return { haze(b, 0.5, 0.50), bottom("stones", b.far, 1.9), top("cave", C("0a1c24"), 1, 1.0), bottom("stones", b.near, 1.1), cover("motes", C("80fff0"), 0.40), veil({ 0.02, 0.06, 0.08 }, 0.52) } end),
  -- Brassenoire, cité Submergée, Alcaz, côtes
  sea = biome({ gold = "ffdc8a", violet = "7fdcff", muted = "b0d0e0", line = "70ccf0", dark = "06182a", top = "1c6a94", low = "083050", far = "125070", near = "061c30", glow = "a0f0ff" },
    function(b) return { cover("rays", C("c8f8ff"), 0.45), bottom("far", C("0f4664"), 1.7), bottom("kelp", b.near, 1.5), cover("bubbles", C("c0f0ff"), 0.45), veil({ 0.01, 0.05, 0.10 }, 0.45) } end),
  -- Hurlevent, Orgrimmar, Dalaran, la Prison
  city = biome({ gold = "ffd27a", violet = "a8c0ff", muted = "c0c8dc", line = "98b0f0", dark = "101428", top = "2a3668", low = "c08a70", far = "444a78", near = "181c38", glow = "ffc890" },
    function(b) return { haze(b, 0.55, 0.42), top("clouds", C("ffd8c0"), 0.30, 1.2), bottom("far", b.far, 1.9), bottom("city", b.near, 1.55), veil({ 0.04, 0.04, 0.10 }, 0.52) } end),
  -- Forgefer, salle des Thanes
  forge = biome({ gold = "ffc870", violet = "ffb47a", muted = "dcc4b0", line = "f0a060", dark = "1e1210", top = "241a1c", low = "8a4a24", far = "3c2620", near = "1a1012", glow = "ff9a4a" },
    function(b) return { haze(b, 0.65, 0.50), top("cave", C("1a1214"), 1, 0.8), bottom("columns", b.far, 1.7), bottom("near", b.near, 0.8), cover("motes", C("ffb060"), 0.55), veil({ 0.06, 0.03, 0.03 }, 0.58) } end),
  -- Tarides, Mulgore, Durotar, Mille pointes, Tranchebauge
  savanna = biome({ gold = "ffd070", violet = "ffb884", muted = "e0ccb0", line = "f0b070", dark = "28160e", top = "4a4a80", low = "e89a50", far = "7a4634", near = "341a18", glow = "ffd080" },
    function(b) return { spot("disc", C("ffe8b0"), 0.35, 0.40, 0.36, 60), haze(b, 0.75, 0.38), bottom("far", b.far, 1.6), bottom("savanna", b.near, 1.5), veil({ 0.10, 0.05, 0.03 }, 0.58) } end),
  -- Chagrins, Âprefange, Paluns, Temple englouti
  swamp = biome({ gold = "f4dc80", violet = "9ce0b0", muted = "b8d0bc", line = "84c89c", dark = "0c1c16", top = "1c3a34", low = "6a8a58", far = "24483a", near = "0c201a", glow = "c0e0a0" },
    function(b) return { haze(b, 0.45, 0.42), top("clouds", C("c0d8b0"), 0.25, 1.4), bottom("oaks", b.far, 2.0), bottom("deadwood", b.near, 1.4), cover("motes", C("e0ff90"), 0.40), veil({ 0.02, 0.06, 0.04 }, 0.52) } end),
  -- Monastère écarlate
  scarlet = biome({ gold = "ffd078", violet = "ff9a8a", muted = "e0c0b8", line = "e87a68", dark = "240c10", top = "3a1428", low = "c0583c", far = "5a1c28", near = "200a12", glow = "ffb070" },
    function(b) return { haze(b, 0.65, 0.42), top("clouds", C("ffb0a0"), 0.30, 1.2), bottom("spires", b.far, 1.8), bottom("oaks", b.near, 1.1), veil({ 0.08, 0.02, 0.04 }, 0.56) } end),
}

-- Donjons, raids et champs de bataille (numéro de carte du jeu).
local MAPS = {
  lava = { 229, 230, 249, 389, 409, 469 }, jungle = { 309 }, desert = { 209, 509, 531 }, ruins = { 70, 2998, 3001 }, forest = { 489, 529 },
  snow = { 30 }, moonwood = { 429, 2974 }, undead = { 33, 289, 329, 533, 2999 }, cave = { 36, 43, 90, 349 }, sea = { 48, 2970, 2994 },
  city = { 34, 2959 }, forge = { 3065 }, savanna = { 47, 129, 3039 }, swamp = { 109 }, scarlet = { 189 },
}
-- Zones (numéros du jeu : le client donne leur nom dans sa langue).
local AREAS = {
  lava = { 25, 46, 51, 16870 }, jungle = { 33, 490, 16606 }, desert = { 3, 440, 1377, 4, 16115 }, ruins = { 1337, 16667, 16732 },
  forest = { 12, 40, 44, 45, 267, 357, 16593 }, pines = { 36, 38, 47, 130, 406 }, snow = { 1, 618, 2597 },
  moonwood = { 141, 148, 331, 493, 1657, 16, 16554, 16597, 16651 }, undead = { 28, 85, 139, 1497, 16394, 16611 }, haunted = { 10, 41, 361, 16756 },
  cave = { 718, 2100, 16871 }, sea = { 719, 16550, 16620 }, city = { 1519, 1637, 717, 16544, 16560 }, forge = { 1537, 16919 },
  savanna = { 14, 17, 215, 400, 405, 1638, 16017, 16842 }, swamp = { 8, 11, 15, 1477, 16591 },
}
local byMap, byName = {}, nil
for name, ids in pairs(MAPS) do for _, id in ipairs(ids) do byMap[id] = name end end

-- Décor du lieu où l'on est : le donjon d'abord, sinon la zone. Lieu inconnu : la forêt dehors, la grotte dedans.
function Sk.Biome()
  local isIn = ns.Call("IsInInstance")
  if isIn then
    local map = select(8, ns.Call("GetInstanceInfo"))
    if byMap[tonumber(map) or 0] then return byMap[tonumber(map)] end
  end
  local M = _G.C_Map
  if not byName and M and type(M.GetAreaInfo) == "function" then
    byName = {}
    for name, ids in pairs(AREAS) do
      for _, id in ipairs(ids) do
        local text = ns.Call(M.GetAreaInfo, id)
        if type(text) == "string" and not ns.IsSecret(text) then byName[text] = name end
      end
    end
  end
  local zone = ns.Call("GetRealZoneText")
  if type(zone) ~= "string" or ns.IsSecret(zone) then zone = "" end
  return byName and byName[zone] or isIn and "cave" or "forest"
end

--------------------------------------------------------------------------------
-- Décors fixes des autres thèmes.
--------------------------------------------------------------------------------
local FIXED = {
  -- Moderne : aucun dessin, juste un fond ardoise et deux lueurs douces
  modern = { sky = { C("2b3044"), C("141724") }, layers = { spot("glow", C("8c7bff"), 0.36, 0.08, 0.02, 520, 380), spot("glow", C("3fa9ff"), 0.22, 0.98, 0.10, 460, 360),
    veil({ 0.02, 0.025, 0.04 }, 0.35) } },
  holo = { layers = { spot("glow", C("3fb0c8"), 0.35, 0.95, 0.05, 460, 360), cover("facets", C("6fc4d8"), 0.42), veil({ 0.02, 0.05, 0.08 }, 0.66) } },
  classic = { layers = { spot("glow", C("ffb860"), 0.22, 0.5, 0.02, 620, 260), veil({ 0.04, 0.02, 0.01 }, 0.55) } },
  murloc = { sky = { C("14808a"), C("04222e") }, layers = { cover("rays", C("c8fff0"), 0.50), bottom("far", C("0c5a60"), 1.7), bottom("kelp", C("0a4a3e"), 2.0),
    bottom("kelp", C("052a28"), 1.1), cover("bubbles", C("c0fff0"), 0.55), veil({ 0.0, 0.07, 0.09 }, 0.50) } },
  goblin = { sky = { C("3c2a0a"), C("1c1204") }, layers = { spot("glow", C("ffc83c"), 0.45, 0.80, 0.86, 520, 420), spot("glow", C("7ac840"), 0.22, 0.10, 0.10, 360, 280),
    cover("motes", C("ffe08a"), 0.40), bottom("coins", C("ffc846"), 1.25), veil({ 0.05, 0.03, 0.0 }, 0.62) } },
  scourge = { sky = { C("10160c"), C("3a4614") }, layers = { spot("glow", C("a8d83c"), 0.42, 0.5, 0.48, 560, 340), { file = 195094, c = C("9ed940"), a = 0.20, at = "center" },
    bottom("spires", C("1e2a10"), 1.85), bottom("deadwood", C("0c1208"), 1.2), veil({ 0.02, 0.03, 0.01 }, 0.60) } },
}

-- Couleur de classe : rayons et lueur à la couleur du personnage.
function Sk.Tinted(c, dark)
  local d = function(k) return { c[1] * k, c[2] * k, c[3] * k } end
  return { sky = { d(dark or 0.30), d(0.06) }, layers = { spot("glow", c, 0.42, 0.12, 0.04, 480, 380), cover("rays", c, 0.34), spot("glow", c, 0.16, 0.9, 0.95, 420, 320),
    veil({ 0.01, 0.01, 0.02 }, 0.45) } }
end

-- Faction : bannière, blason géant au centre, braises (Horde) ou étoiles (Alliance).
local LOGOS = { Horde = "Interface\\Timer\\Horde-Logo", Alliance = "Interface\\Timer\\Alliance-Logo" }
function Sk.Faction(faction)
  if not faction then return FIXED.modern end
  local horde = faction == "Horde"
  local c = horde and C("c8281c") or C("3a78e8")
  return { sky = horde and { C("4a0f0c"), C("140404") } or { C("142e6a"), C("040a1e") }, layers = { spot("glow", horde and C("ff6a2a") or C("ffd070"), 0.30, 0.5, 0.02, 560, 300),
    cover("rays", c, 0.35), { file = LOGOS[faction], a = 0.22, at = "center", emblem = true }, bottom(horde and "peaks" or "city", horde and C("1c0605") or C("081230"), horde and 0.7 or 1.1),
    cover(horde and "motes" or "stars", horde and C("ff9a4a") or C("ffe6a0"), 0.5), veil({ 0.02, 0.01, 0.02 }, 0.45) } }
end

--------------------------------------------------------------------------------
-- Remplit les couleurs d'un thème qui change (heure, région) et rend son décor.
--------------------------------------------------------------------------------
local function dye(th, s, dark)
  th.gold, th.violet, th.muted, th.line = s.gold, s.violet, s.muted, s.line or s.violet
  th.green, th.red, th.text, th.label = C("7af0b4"), C("ff9a94"), C("f8f8fc"), C("f8f8fc")
  th.dark, th.bg, th.panel = dark, s.near, s.near
end

-- Fondu d'un décor de région à l'autre : ciel et couleurs glissent, l'ancien décor s'efface pendant que le nouveau apparaît.
local fade
function Sk.StartFade(from, to)
  local a, b = Sk.BIOMES[from], Sk.BIOMES[to]
  fade = { a = a, b = b, mix = {}, scene = { sky = {}, layers = {}, name = to } }
  for i, src in ipairs({ a, b }) do
    for _, l in ipairs(src.layers) do
      fade.scene.layers[#fade.scene.layers + 1] = setmetatable({ a = 0, full = l.a, new = i == 2 }, { __index = l })
    end
  end
  Sk.SetFade(0)
end

-- k : 0 = ancien décor, 1 = nouveau.
function Sk.SetFade(k)
  local a, b, m = fade.a, fade.b, fade.mix
  for _, c in ipairs({ "gold", "violet", "muted", "dark", "near" }) do m[c] = lerp(a[c], b[c], k) end
  m.line = lerp(a.line or a.violet, b.line or b.violet, k)
  fade.scene.sky[1], fade.scene.sky[2] = lerp(a.top, b.top, k), lerp(a.low, b.low, k)
  for _, l in ipairs(fade.scene.layers) do l.a = l.full * (l.new and k or 1 - k) end
end

function Sk.StopFade() fade = nil end

local biomeScenes = {}
-- th : table de couleurs du thème, remplie sur place. what : heure ou décor imposé (aperçus, tests).
function Sk.Paint(key, th, what)
  if key == "aurora" then
    local scene, s = skyScene(what or Sk.Hour())
    dye(th, s, { s.near[1] * 0.8, s.near[2] * 0.8, s.near[3] * 0.8 + 0.02 })
    th.line = C("dfe4ff")
    return scene
  elseif key == "zone" and fade and not what then
    dye(th, fade.mix, fade.mix.dark)
    return fade.scene
  elseif key == "zone" then
    local name = what or Sk.Biome()
    local b = Sk.BIOMES[name]
    dye(th, b, b.dark)
    biomeScenes[name] = biomeScenes[name] or { sky = { b.top, b.low }, layers = b.layers, name = name }
    return biomeScenes[name]
  end
  return FIXED[key]
end

-- Ce qui fait changer le décor : au plus une fois toutes les deux minutes pour l'heure, à chaque lieu pour la zone.
function Sk.Signature(key)
  if key == "aurora" then return math.floor(Sk.Hour() * 30) end
  if key == "zone" then return Sk.Biome() end
end
