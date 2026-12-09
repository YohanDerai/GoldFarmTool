-- Pools.lua : remous d'eau élémentaire (Azshara). Chaque prise relance un minuteur, affiché sur la
-- minicarte et la carte (M) à l'endroit où était le joueur : la dernière prise = remous vidé.
local _, ns = ...
local L = ns.L
local P = ns.Module("Pools")

P.OBJECT = 180753                                         -- remous d'eau élémentaire
P.BOBBER = 35591                                          -- flotteur : pêche hors remous
P.ITEMS = { [7070] = true, [7079] = true, [7080] = true } -- eau élémentaire, globe d'eau, essence d'eau

local SAME_SPOT = 100      -- mètres : même remous (les remous sont à plusieurs centaines de mètres)
local NEW_POOL = 600       -- secondes entre deux prises : c'est un nouveau remous, pas la prise suivante
local KEEP = 3 * 3600      -- un point est effacé 3 h après la dernière prise
local EDGE_RANGE = 2000    -- mètres : au-delà, le point n'est plus montré au bord de la minicarte
local MAX_DELAYS = 50
local SIZE, EDGE_SIZE, MAP_SIZE = 18, 14, 22

P.pins = {}      -- minicarte
P.mapPins = {}   -- carte (M)

-- Position du joueur : nord, ouest, continent (nil en instance).
function P.Position()
  local north, west, _, continent = ns.Call("UnitPosition", "player")
  if type(north) ~= "number" or type(west) ~= "number" then return nil end
  return north, west, continent
end

local function list()
  ns.char.pools = ns.char.pools or {}
  return ns.char.pools
end

function P.Delay() return (ns.db.poolMinutes or 0) * 60 end

-- Ce butin de pêche vient-il d'un remous élémentaire ? object = source du butin, si le jeu la donne.
function P.IsPool(object, items)
  if object == P.OBJECT then return true end
  if object and object ~= P.BOBBER then return false end -- un autre remous
  for _, id in ipairs(items) do if P.ITEMS[id] then return true end end
  return false
end

function P.OnFishing(object, items)
  if P.Delay() <= 0 or not P.IsPool(object, items) then return false end
  local north, west, continent = P.Position()
  if not north then return false end
  local now, pools, spot = ns.now(), list(), nil
  for _, s in ipairs(pools) do
    if s.continent == continent and (s.north - north) ^ 2 + (s.west - west) ^ 2 <= SAME_SPOT ^ 2 then spot = s; break end
  end
  if not spot then
    spot = {}
    pools[#pools + 1] = spot
  elseif not spot.moved and now - spot.t >= NEW_POOL then
    -- Remous revenu : délai réel mesuré (au plus tard, il a pu revenir avant).
    ns.db.poolDelays = ns.db.poolDelays or {}
    table.insert(ns.db.poolDelays, now - spot.t)
    if #ns.db.poolDelays > MAX_DELAYS then table.remove(ns.db.poolDelays, 1) end
  end
  spot.north, spot.west, spot.continent, spot.t, spot.moved = north, west, continent, now, nil
  P.Refresh()
  return true
end

-- Changement de layer : les minuteurs en cours concernent l'ancien, on les grise.
function P.OnLayerChange()
  for _, s in ipairs(list()) do s.moved = true end
  P.Refresh()
end

function P.Remove(spot)
  local pools = list()
  for i = #pools, 1, -1 do if pools[i] == spot then table.remove(pools, i) end end
  P.Refresh()
end

-- Texte du minuteur, et true quand c'est l'heure d'aller voir.
function P.TimerText(spot)
  local left = spot.t + P.Delay() - ns.now()
  if left <= 0 then return "OK", true end
  if left < 60 then return left .. "s", false end
  return math.ceil(left / 60) .. "m", false
end

-- Décalage du point depuis le centre de la minicarte (-1 à 1), et true s'il est ramené au bord.
function P.Offset(east, north, radius, facing, square)
  if facing ~= 0 then
    local c, s = math.cos(-facing), math.sin(-facing)
    east, north = east * c - north * s, east * s + north * c
  end
  local x, y = east / radius, north / radius
  local far = square and math.max(math.abs(x), math.abs(y)) or math.sqrt(x * x + y * y)
  local limit = 0.9
  if far <= limit then return x, y, false end
  return x / far * limit, y / far * limit, true
end

--------------------------------------------------------------------------------
-- Affichage
--------------------------------------------------------------------------------
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }

local function viewRadius(map)
  local C = _G.C_Minimap
  local r = C and ns.Call(C.GetViewRadius)
  if type(r) == "number" and r > 0 then return r end
  return OUTDOOR[ns.Call(map.GetZoom, map) or 0] or 300
end

local function showTooltip(pin)
  local T, spot = _G.GameTooltip, pin.spot
  if not T or not spot then return end
  T:SetOwner(pin, "ANCHOR_LEFT")
  T:SetText(L"Remous élémentaire")
  T:AddLine((L"Pêché il y a %d min"):format(math.floor((ns.now() - spot.t) / 60)), 1, 1, 1)
  if spot.moved then T:AddLine(L"Layer changé depuis", 0.6, 0.6, 0.6) end
  T:AddLine(L"Clic droit : effacer", 0.6, 0.6, 0.6)
  T:Show()
end

local function hideTooltip() if _G.GameTooltip then _G.GameTooltip:Hide() end end

-- Cadre sans nom : les addons qui rangent les boutons de minicarte l'ignorent.
local function getPin(pins, i, parent, level)
  local pin = pins[i]
  if pin then return pin end
  pin = _G.CreateFrame("Frame", nil, parent)
  pin:SetFrameLevel(level)
  pin.icon = pin:CreateTexture(nil, "ARTWORK")
  pin.icon:SetAllPoints(pin)
  local I = _G.C_Item
  pin.icon:SetTexture(I and ns.Call(I.GetItemIconByID, 7080) or "Interface\\Icons\\Spell_Nature_Acid_01")
  pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  pin.text = pin:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  pin.text:SetPoint("TOP", pin, "BOTTOM", 0, 2)
  pin:EnableMouse(true)
  pin:SetScript("OnEnter", showTooltip)
  pin:SetScript("OnLeave", hideTooltip)
  pin:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and self.spot then hideTooltip(); P.Remove(self.spot) end
  end)
  pins[i] = pin
  return pin
end

local function setState(pin, spot)
  local text, ready = P.TimerText(spot)
  pin.spot = spot
  pin.text:SetText(text)
  if spot.moved then pin.text:SetTextColor(0.6, 0.6, 0.6)
  elseif ready then pin.text:SetTextColor(0.25, 1, 0.25)
  else pin.text:SetTextColor(1, 1, 1) end
  pin.icon:SetDesaturated(spot.moved == true)
  pin:Show()
end

local function hideFrom(pins, first)
  for i = first, #pins do pins[i].spot = nil; pins[i]:Hide() end
end

-- Position d'un remous sur une carte de zone (0 à 1), nil s'il est en dehors.
function P.MapPosition(spot, mapID)
  local C = _G.C_Map
  if not C or not mapID then return nil end
  local info = ns.Call(C.GetMapInfo, mapID)
  if type(info) ~= "table" or (info.mapType or 0) < 3 then return nil end -- pas sur les cartes du monde / continent
  local world = ns.Call("CreateVector2D", spot.north, spot.west)
  local _, pos = ns.Call(C.GetMapPosFromWorldPos, spot.continent, world, mapID)
  if not pos then return nil end
  local x, y = ns.Call(pos.GetXY, pos)
  if type(x) ~= "number" or type(y) ~= "number" or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
  return x, y
end

function P.DrawMap()
  local map, used = _G.WorldMapFrame, 0
  if not map or not map:IsShown() then return end
  local canvas = ns.Call(map.GetCanvas, map)
  if canvas and P.Delay() > 0 then
    local mapID = ns.Call(map.GetMapID, map)
    local scale = canvas:GetScale() or 1 -- zoom de la carte : l'icône garde sa taille
    if scale <= 0 then scale = 1 end
    for _, s in ipairs(list()) do
      local x, y = P.MapPosition(s, mapID)
      if x then
        used = used + 1
        local pin = getPin(P.mapPins, used, canvas, 9000) -- au-dessus des autres icônes de la carte
        pin:SetScale(1 / scale)
        pin:SetSize(MAP_SIZE, MAP_SIZE)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth() * scale, -y * canvas:GetHeight() * scale)
        setState(pin, s)
      end
    end
  end
  hideFrom(P.mapPins, used + 1)
end

function P.Draw()
  P.DrawMap()
  local map, used = _G.Minimap, 0
  local north, west, continent = P.Position()
  if map and north and P.Delay() > 0 then
    local radius = viewRadius(map)
    local rotate = ns.Call("GetCVar", "rotateMinimap") == "1"
    local facing = rotate and ns.Call("GetPlayerFacing") or 0
    local square = ns.Call("GetMinimapShape") == "SQUARE"
    local halfW, halfH = (map:GetWidth() or 140) / 2, (map:GetHeight() or 140) / 2
    for _, s in ipairs(list()) do
      local dEast, dNorth = west - s.west, s.north - north
      if s.continent == continent and dEast ^ 2 + dNorth ^ 2 <= EDGE_RANGE ^ 2 then
        used = used + 1
        local pin = getPin(P.pins, used, map, (map:GetFrameLevel() or 1) + 6)
        local x, y, edge = P.Offset(dEast, dNorth, radius, facing, square)
        pin:SetSize(edge and EDGE_SIZE or SIZE, edge and EDGE_SIZE or SIZE)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", map, "CENTER", x * halfW, y * halfH)
        setState(pin, s)
      end
    end
  end
  hideFrom(P.pins, used + 1)
end

-- Efface les points trop vieux ; le dessin ne tourne que s'il reste des points.
function P.Refresh()
  local pools, now = list(), ns.now()
  local keep = math.max(KEEP, P.Delay() + 3600)
  for i = #pools, 1, -1 do if now - pools[i].t > keep then table.remove(pools, i) end end
  P.Draw()
  if P.frame then
    if #pools > 0 and P.Delay() > 0 then P.frame:Show() else P.frame:Hide() end
  end
end

-- Résumé des délais mesurés, pour /gft remous.
function P.DelayText()
  local d = ns.db.poolDelays or {}
  if #d == 0 then return L"aucun retour mesuré pour l'instant" end
  local min, sum = d[1], 0
  for _, v in ipairs(d) do min = math.min(min, v); sum = sum + v end
  return (L"%d retour(s) mesuré(s) : le plus rapide %d min, moyenne %d min"):format(
    #d, math.floor(min / 60 + 0.5), math.floor(sum / #d / 60 + 0.5))
end

function P.Init()
  if type(_G.CreateFrame) == "function" then
    local elapsed, total = 0, 0
    P.frame = _G.CreateFrame("Frame")
    P.frame:SetScript("OnUpdate", function(_, dt)
      elapsed, total = elapsed + dt, total + dt
      if total >= 60 then elapsed, total = 0, 0; P.Refresh()
      elseif elapsed >= 0.05 then elapsed = 0; P.Draw() end
    end)
  end
  ns.On("SHARD_TRANSFER", function() P.OnLayerChange() end)
  ns.On("PLAYER_ENTERING_WORLD", function() P.Refresh() end)
  P.Refresh()
end
