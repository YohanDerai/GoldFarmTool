-- Core.lua : espace de noms, réglages, horloge, appels protégés, événements.
local ADDON_NAME, ns = ...
ns = ns or {}
_G.GoldFarmTool = ns

ns.VERSION = "2.1.0"
ns.NAME = ADDON_NAME or "GoldFarmTool"

-- Réglages communs à tous les personnages (GPHDB).
ns.DEFAULTS = {
  priceMode = "auto",    -- auto = prix HV si connu, sinon vendeur | ah | vendor
  autoScan = true,       -- relève les prix en ouvrant l'HV (sauf si Auctionator le fait déjà)
  ahSource = "auctionator", -- d'où viennent les prix HV : auctionator (s'il est installé, sinon GFT) | gft
  autoStart = true,      -- le chrono démarre tout seul au premier kill / butin
  dungeonStart = "combat", -- chrono Donjon : "combat" = au premier combat | "enter" = dès l'entrée | "manual" = à la main
  goalMinutes = 60,      -- durée d'un run : alerte quand elle est atteinte
  goldGoal = 0,          -- objectif d'or d'une session (chaque onglet a la sienne), en pièces d'or (0 = off)
  sellJunk = true,       -- vend les objets gris chez le marchand (sauf si un autre addon s'en charge)
  bagAlert = 2,          -- alerte quand il reste ce nombre de places libres (0 = off)
  poolMinutes = 70,      -- minuteur des remous élémentaires (0 = off)
  sound = true,
  rareSound = "RAID_WARNING", -- son quand un rare apparaît (nom dans Rares.SOUNDS, "none" = aucun)
  rareSkull = true,      -- tête de mort au-dessus des rares (visible par le joueur seul)
  feed = true,           -- fil de butin à l'écran
  feedTime = 5,          -- secondes d'affichage d'une ligne du fil
  feedAlpha = 0.6,       -- opacité du fond des lignes du fil
  hideToasts = true,     -- avec le fil : masque les annonces de butin du jeu
  combatTimer = false,   -- chrono de combat à l'écran
  gatherTimer = false,   -- chrono de récolte à l'écran
  minimap = true,        -- bouton de la minicarte
  minimapAngle = 200,
  combatLog = "auto",    -- auto = seulement hors Forever (journal de combat bloqué) | on | off
  scale = 1,
  locked = false,
  shown = true,
  tab = "mobs",          -- onglet du bas (Farming) : mobs | sources | history
  dungeonTab = "bosses", -- onglet du bas (Donjon) : bosses | loot | history
  craftTab = "pays",     -- onglet du bas (Métiers) : pays | clients | history
  showLoot = true,       -- case « Afficher les objets ramassés »
  bgAlpha = 0.75,        -- opacité du fond : 0 = transparent, 1 = noir
  portraitSize = 28,     -- portraits des boss (onglet Donjon), en pixels
  lang = nil,            -- fr | en ; nil = celle du jeu
  theme = "modern",      -- modern | aurora | zone | holo | classic | class | faction | murloc | goblin | scourge
  welcomed = false,      -- fenêtre de bienvenue déjà vue
  width = nil,           -- taille de la fenêtre (redimensionnable par les bords)
  height = nil,
  point = nil,           -- position de la fenêtre
  historyMax = 200,
}

ns.db = {}      -- GPHDB
ns.char = {}    -- GPHCharDB (session en cours + historique)

function ns.Print(msg)
  local frame = _G.DEFAULT_CHAT_FRAME
  local text = "|cffffd100Gold Farm Tool|r" .. ns.L" : " .. tostring(msg)
  if frame and frame.AddMessage then frame:AddMessage(text) else print(text) end
end

--------------------------------------------------------------------------------
-- Horloge (secondes epoch, survit au /reload). Les tests la remplacent.
--------------------------------------------------------------------------------
function ns.now()
  local f = _G.GetServerTime or _G.time
  if type(f) == "function" then
    local ok, t = pcall(f)
    if ok and type(t) == "number" then return t end
  end
  return os.time()
end

--------------------------------------------------------------------------------
-- Valeurs « secrètes » (restrictions Blizzard) : on les traite comme absentes.
--------------------------------------------------------------------------------
function ns.IsSecret(v)
  local f = _G.issecretvalue
  if type(f) == "function" then
    local ok, r = pcall(f, v)
    return ok and r == true
  end
  return false
end

local unpack = table.unpack or _G.unpack

-- Appelle une fonction globale sans jamais planter ; renvoie nil pour les valeurs secrètes.
-- Appelé des centaines de fois par seconde en combat : sans valeur secrète (le cas courant), rien n'est créé.
local function anySecret(f, ...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if v ~= nil then
      local ok, r = pcall(f, v)
      if ok and r == true then return true end
    end
  end
  return false
end

local function clean(ok, ...)
  if not ok then return end
  local f = _G.issecretvalue
  if type(f) ~= "function" or not anySecret(f, ...) then return ... end
  local n = select("#", ...)
  local out = {}
  for i = 1, n do
    local v = select(i, ...)
    if not ns.IsSecret(v) then out[i] = v end
  end
  return unpack(out, 1, n)
end

function ns.Call(fn, ...)
  if type(fn) == "string" then fn = _G[fn] end
  if type(fn) ~= "function" then return nil end
  return clean(pcall(fn, ...))
end

-- Fusion des réglages par défaut (sans écraser ceux du joueur).
function ns.ApplyDefaults(target, defaults)
  for k, v in pairs(defaults) do
    if target[k] == nil then
      if type(v) == "table" then
        local copy = {}
        for kk, vv in pairs(v) do copy[kk] = vv end
        target[k] = copy
      else
        target[k] = v
      end
    end
  end
  return target
end

--------------------------------------------------------------------------------
-- Argent : 123456 cuivres -> "12po 34pa 56pc" (avec icônes en jeu)
--------------------------------------------------------------------------------
function ns.FormatMoney(copper, short)
  local GOLD, SILVER, COPPER = ns.L"|cffffd700po|r", ns.L"|cffc7c7cfpa|r", ns.L"|cffeda55fpc|r"
  copper = math.floor((copper or 0) + 0.5)
  local neg = copper < 0
  if neg then copper = -copper end
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  local parts
  if short then
    if g >= 100 then parts = { g .. GOLD }
    elseif g > 0 then parts = s > 0 and { g .. GOLD, s .. SILVER } or { g .. GOLD }
    elseif s > 0 then parts = c > 0 and { s .. SILVER, c .. COPPER } or { s .. SILVER }
    else parts = { c .. COPPER } end
  else
    parts = {}
    if g > 0 then parts[#parts + 1] = g .. GOLD end
    if s > 0 then parts[#parts + 1] = s .. SILVER end
    if c > 0 or (g == 0 and s == 0) then parts[#parts + 1] = c .. COPPER end
  end
  local txt = table.concat(parts, " ")
  if neg then txt = "-" .. txt end
  return txt
end

function ns.FormatTime(sec)
  sec = math.max(0, math.floor(sec or 0))
  return ("%02d:%02d:%02d"):format(math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60)
end

function ns.ItemIdFromLink(link)
  if type(link) ~= "string" then return nil end
  local id = link:match("item:(%d+)")
  return id and tonumber(id) or nil
end

--------------------------------------------------------------------------------
-- Événements : un seul cadre, plusieurs abonnés par événement.
--------------------------------------------------------------------------------
local handlers = {}
local eventFrame

function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    if eventFrame and not event:match("^GPH_") then -- GPH_* : événements internes
      local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
      if not ok then handlers[event] = nil; return false end
    end
  end
  table.insert(handlers[event], fn)
  return true
end

function ns.Fire(event, ...)
  local list = handlers[event]
  if not list then return end
  for _, fn in ipairs(list) do
    local ok, err = pcall(fn, event, ...)
    if not ok and _G.geterrorhandler then _G.geterrorhandler()(err) elseif not ok then error(err) end
  end
end

-- Liste des modules à initialiser au chargement (ordre du TOC).
ns.modules = {}
function ns.Module(name)
  local m = ns[name] or {}
  ns[name] = m
  table.insert(ns.modules, m)
  return m
end

function ns.OnLoaded()
  GPHDB = GPHDB or {}
  GPHCharDB = GPHCharDB or {}
  ns.db = ns.ApplyDefaults(GPHDB, ns.DEFAULTS)
  if ns.db.historyMax == 50 then ns.db.historyMax = 200 end -- farming et donjons se partagent la liste
  ns.char = GPHCharDB
  ns.char.history = ns.char.history or {}
  for _, m in ipairs(ns.modules) do
    if type(m.Init) == "function" then m.Init() end
  end
end

if type(_G.CreateFrame) == "function" then
  eventFrame = _G.CreateFrame("Frame")
  eventFrame:RegisterEvent("ADDON_LOADED")
  eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
      if ... == ns.NAME then ns.OnLoaded() end
      return
    end
    ns.Fire(event, ...)
  end)
end
ns.eventFrame = eventFrame
