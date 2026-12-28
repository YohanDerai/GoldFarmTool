-- Hud.lua : affichages à l'écran, hors de la fenêtre principale.
--   * fil de butin : chaque objet ou pièce ramassé apparaît puis s'efface ;
--   * chrono de combat et chrono de récolte (au millième) ;
--   * bouton de la minicarte et entrée dans Options > AddOns.
-- Chaque affichage se place à la souris (« Placer les affichages » ou /gft placer).
local _, ns = ...
local L, K = ns.L, ns.K
local H = ns.Module("Hud")
local T

local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local ROWS = 6         -- lignes visibles du fil
local ROW_H = 22
local FEED_W = 330     -- largeur du fil : icône, nom, colonne HV, colonne PNJ
local COL = 70         -- largeur d'une colonne de prix
local FADE = 0.8       -- secondes de fondu
local STAGGER = 0.25   -- les lignes s'effacent l'une après l'autre

H.DEFAULT_POS = {
  feed = { "CENTER", 300, 60 },
  combat = { "CENTER", 0, 180 },
  gather = { "CENTER", 0, 134 },
}

local function now()
  local f = _G.GetTime
  if type(f) == "function" then
    local ok, t = pcall(f)
    if ok and type(t) == "number" then return t end
  end
  return ns.now()
end
H.Now = now

--------------------------------------------------------------------------------
-- Cadres déplaçables
--------------------------------------------------------------------------------
local function place(f, key)
  local p = (ns.db.hudPos or {})[key] or H.DEFAULT_POS[key]
  f:ClearAllPoints()
  f:SetPoint(p[1], _G.UIParent, p[1], p[2], p[3])
end

local function savePos(f, key)
  local cx, cy = f:GetCenter()
  local ux, uy = _G.UIParent:GetCenter()
  if type(cx) ~= "number" or type(ux) ~= "number" then return end
  ns.db.hudPos = ns.db.hudPos or {}
  ns.db.hudPos[key] = { "CENTER", math.floor(cx - ux + 0.5), math.floor(cy - uy + 0.5) }
  place(f, key)
end

-- Cadre vide, déplaçable seulement en mode « placer » (cadre doré + nom).
local function holder(key, w, h, label)
  local f = _G.CreateFrame("Frame", "GPHHud_" .. key, _G.UIParent)
  f:SetSize(w, h)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f.key = key
  f.edit = _G.CreateFrame("Frame", nil, f)
  f.edit:SetAllPoints(f)
  f.edit.fill = T.Fill(f.edit, "BACKGROUND", T.gold, 0.12)
  f.edit.fill:SetAllPoints(f.edit)
  f.edit.box = T.Box(f.edit, "BORDER", 1)
  T.PaintBox(f.edit.box, T.gold, 0.9)
  f.edit.text = T.Text(f.edit, "Tiny", T.gold)
  f.edit.text:SetPoint("BOTTOM", f.edit, "TOP", 0, 2)
  T.Say(f.edit.text, label)
  f.edit:EnableMouse(true)
  f.edit:RegisterForDrag("LeftButton")
  f.edit:SetScript("OnDragStart", function() f:StartMoving() end)
  f.edit:SetScript("OnDragStop", function() f:StopMovingOrSizing(); savePos(f, key) end)
  f.edit:Hide()
  place(f, key)
  return f
end

--------------------------------------------------------------------------------
-- Fil de butin
--------------------------------------------------------------------------------
H.feed = {} -- lignes actives, la plus récente en premier : { key, icon, text, value, born, ends }

local function itemIcon(id)
  local C = _G.C_Item
  if C and type(C.GetItemIconByID) == "function" then
    local icon = ns.Call(C.GetItemIconByID, id)
    if icon then return icon end
  end
  if C and type(C.GetItemInfoInstant) == "function" then
    local _, _, _, _, icon = ns.Call(C.GetItemInfoInstant, id)
    if icon and icon ~= 0 then return icon end
  end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }

local function newRow(parent)
  local r = _G.CreateFrame("Frame", nil, parent)
  r:SetSize(parent:GetWidth(), ROW_H)
  r.bg = T.Fill(r, "BACKGROUND", T.dark, 1)
  r.bg:SetAllPoints(r)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 4, ROW_H - 4)
  r.icon:SetPoint("LEFT", 2, 0)
  r.text = T.Text(r, "Small")
  r.text:SetPoint("LEFT", ROW_H + 2, 0)
  r.text:SetWidth(FEED_W - ROW_H - 2 - 2 * COL - 10) -- nom trop long : coupé
  r.hv = T.Text(r, "Small")
  r.hv:SetPoint("RIGHT", -(COL + 6), 0)
  r.hv:SetJustifyH("RIGHT")
  r.pnj = T.Text(r, "Small")
  r.pnj:SetPoint("RIGHT", -6, 0)
  r.pnj:SetJustifyH("RIGHT")
  r:Hide()
  return r
end

-- Valeurs d'une ligne d'objet : total HV, total PNJ (« - » si aucun) et la colonne retenue (en doré).
local function prices(entry, n)
  local ah = ns.Prices.AHUnit(entry)
  local vendor = entry.vendor or 0
  local _, src = ns.Prices.UnitValue(entry)
  return ah and ns.FormatMoney(ah * n, true) or "-", vendor > 0 and ns.FormatMoney(vendor * n, true) or "-",
    src == L"HV" and "ah" or src and "vendor" or nil
end

-- Échéance de chaque ligne : sa durée, et jamais avant la ligne plus récente au-dessus + un petit décalage
-- (les plus anciennes, en bas, partent les premières).
local function schedule()
  local life = ns.db.feedTime or 5
  local later
  for i = 1, #H.feed do
    local e = H.feed[i]
    e.ends = e.born + life
    if later and e.ends > later - STAGGER then e.ends = later - STAGGER end
    later = e.ends
  end
end

-- Une ligne de plus en haut. Même clé encore affichée : elle est remplacée (cumul) et remonte.
function H.Push(key, icon, text, hv, pnj, pick)
  if not ns.db.feed then return nil end
  if H.demo then H.feed, H.demo = {}, nil end
  local t = now()
  for i, e in ipairs(H.feed) do
    if e.key == key then table.remove(H.feed, i); break end
  end
  local e = { key = key, icon = icon, text = text, hv = hv, pnj = pnj, pick = pick, born = t }
  table.insert(H.feed, 1, e)
  while #H.feed > ROWS do table.remove(H.feed) end
  schedule()
  H.DrawFeed()
  return e
end

local function shown(key)
  for _, e in ipairs(H.feed) do if e.key == key then return e end end
end

function H.OnItem(entry, qty)
  local id = entry.id
  local q = QUALITY[entry.quality or 1] or "ffffff"
  local key = "item:" .. id
  local old = shown(key)
  local n = (old and old.n or 0) + (qty or 1)
  local text = ("%s|cff%s%s|r"):format(n > 1 and (n .. "× ") or "", q, entry.name or ("#" .. id))
  local e = H.Push(key, itemIcon(id), text, prices(entry, n))
  if e then e.n = n end
end

function H.OnMoney(copper)
  local old = shown("money")
  local total = (old and old.copper or 0) + copper
  local e = H.Push("money", COIN, ns.FormatMoney(total, true))
  if e then e.copper = total end
end

-- Appelé à chaque image tant que le fil est affiché : une ligne n'est écrite qu'à son arrivée,
-- ensuite seule sa transparence change.
function H.DrawFeed()
  local f = H.feedFrame
  if not f then return end
  local t, alpha = now(), ns.db.feedAlpha or 0.6
  for i = #H.feed, 1, -1 do
    if t >= H.feed[i].ends + FADE then table.remove(H.feed, i) end
  end
  local any = #H.feed > 0
  if f.head.gs ~= any then f.head.gs = any; if any then f.head:Show() else f.head:Hide() end end
  for i = 1, ROWS do
    local r, e = f.rows[i], H.feed[i]
    if e then
      if r.entry ~= e then
        r.entry = e
        r.icon:SetTexture(e.icon)
        r.text:SetText(e.text)
        r.hv:SetText(e.hv or "")
        r.pnj:SetText(e.pnj or "")
        T.Color(r.hv, e.pick == "ah" and T.gold or T.muted)
        T.Color(r.pnj, e.pick == "vendor" and T.gold or T.muted)
      end
      local fade = t > e.ends and math.max(0, 1 - (t - e.ends) / FADE) or 1
      local a = fade * math.min(1, (t - e.born) / 0.2) -- arrivée en douceur
      if r.ga ~= a then r.ga = a; r:SetAlpha(a) end
      if r.gb ~= alpha then r.gb = alpha; r.bg:SetAlpha(alpha) end
      if not r.placed then
        r.placed = true
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(i - 1) * (ROW_H + 2))
      end
      if not r.gs then r.gs = true; r:Show() end
    elseif r.gs ~= false then
      r.gs, r.entry = false, nil
      r:Hide()
    end
  end
end

--------------------------------------------------------------------------------
-- Annonces de butin du jeu (cadres « objet obtenu ») : masquées quand notre fil les remplace.
--------------------------------------------------------------------------------
H.TOAST_SYSTEMS = { "LootAlertSystem", "LootUpgradeAlertSystem", "MoneyWonAlertSystem" }

function H.ToastsHidden() return ns.db.feed and ns.db.hideToasts ~= false end

function H.HideToasts(system)
  if H.hidingToasts or not H.ToastsHidden() then return end
  local pool = type(system) == "table" and system.alertFramePool
  if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
  H.hidingToasts = true
  local list = {}
  for frame in pool:EnumerateActive() do list[#list + 1] = frame end
  for _, frame in ipairs(list) do if frame:IsShown() then pcall(frame.Hide, frame) end end
  H.hidingToasts = nil
end

function H.HookToasts()
  local hook = _G.hooksecurefunc
  if type(hook) ~= "function" then return end
  H.hookedToasts = H.hookedToasts or {}
  for _, name in ipairs(H.TOAST_SYSTEMS) do
    local system = _G[name]
    if type(system) == "table" and type(system.ShowAlert) == "function" and not H.hookedToasts[name] then
      H.hookedToasts[name] = pcall(hook, system, "ShowAlert", function(self) H.HideToasts(self) end)
    end
  end
end

--------------------------------------------------------------------------------
-- Chronos : combat (entrée -> sortie de combat) et récolte (sort de dépeçage, minage, herboristerie)
--------------------------------------------------------------------------------
local function stopwatch(sec)
  sec = math.max(0, sec or 0)
  return ("%02d:%02d.%03d"):format(math.floor(sec / 60), math.floor(sec) % 60, math.floor(sec * 1000) % 1000)
end
H.Stopwatch = stopwatch

local function timer(key, label, icon)
  local f = holder(key, 150, 26, label)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(20, 20)
  f.icon:SetPoint("LEFT", 2, 0)
  f.icon:SetTexture(icon)
  f.text = T.Text(f, "Big")
  f.text:SetPoint("LEFT", 26, 0)
  f.state = nil -- { start, stop }
  return f
end

function H.StartTimer(key)
  local f = H[key]
  if not f or not ns.db[key .. "Timer"] then return end
  f.state = { start = now() }
  f:SetAlpha(1)
  f:Show()
end

function H.StopTimer(key)
  local f = H[key]
  if not f or not f.state or f.state.stop then return end
  f.state.stop = now()
end

-- Après l'arrêt : le temps final clignote, puis s'efface.
local HOLD = 2.5
function H.DrawTimer(f)
  if H.editing then return end
  local st = f.state
  if not st then f:Hide(); return end
  local t = now()
  f.text:SetText(stopwatch((st.stop or t) - st.start))
  local since = st.stop and t - st.stop
  local c = since and math.floor(since * 4) % 2 == 0 and T.gold or T.label
  if f.text.gc ~= c then f.text.gc = c; T.Color(f.text, c) end
  if not since then return end
  if since > HOLD then
    local a = 1 - (since - HOLD) / FADE
    if a <= 0 then f.state = nil; f:Hide(); return end
    f:SetAlpha(a)
  end
end

function H.OnSpellStart(unit, spellId)
  if unit ~= "player" then return end
  local cat = ns.Loot.spellById[spellId]
  if cat == "herb" or cat == "mining" or cat == "skinning" then
    H.gatherCast = true
    H.StartTimer("gather")
  end
end

function H.OnSpellEnd(unit)
  if unit ~= "player" or not H.gatherCast then return end
  H.gatherCast = nil
  H.StopTimer("gather")
end

--------------------------------------------------------------------------------
-- Mode « placer » : tous les affichages visibles avec un exemple, à glisser
--------------------------------------------------------------------------------
function H.SetEditing(on)
  H.editing = on and true or nil
  for _, f in ipairs({ H.feedFrame, H.combat, H.gather }) do
    if f then
      if on then f.edit:Show(); f:SetAlpha(1); f:Show() else f.edit:Hide() end
    end
  end
  if on then
    H.combat.text:SetText(stopwatch(12.345))
    H.gather.text:SetText(stopwatch(1.5))
    if #H.feed == 0 then
      local t = now() + 3600
      H.feed = {
        { key = "demo1", icon = COIN, text = ns.FormatMoney(12345, true), born = t - 3600, ends = t },
        { key = "demo2", icon = "Interface\\Icons\\INV_Misc_LeatherScrap_03", text = "3× |cffffffff" .. L"Cuir léger" .. "|r",
          hv = ns.FormatMoney(900, true), pnj = ns.FormatMoney(150, true), pick = "ah", born = t - 3600, ends = t },
      }
      H.demo = true
    end
    ns.Print(L"glisse les cadres dorés, puis « Placer les affichages » ou /gft placer pour finir.")
  else
    if H.demo then H.feed, H.demo = {}, nil end
    H.combat.state, H.gather.state = nil, nil
    H.combat:Hide(); H.gather:Hide()
  end
  H.DrawFeed()
end

function H.ResetPositions()
  ns.db.hudPos = nil
  for _, f in ipairs({ H.feedFrame, H.combat, H.gather }) do if f then place(f, f.key) end end
end

--------------------------------------------------------------------------------
-- Bouton de la minicarte (glissé autour de la carte) et Options > AddOns
--------------------------------------------------------------------------------
-- Autour de la minicarte. Si un autre addon la cache (carte carrée, OpenMap...) : bouton libre, posé où on le glisse.
local function onMap()
  local map = _G.Minimap
  return map and map:IsVisible() and true or false
end

function H.PlaceMinimapButton()
  local b, map = H.mapButton, _G.Minimap
  if not b then return end
  b:ClearAllPoints()
  if onMap() then
    local a = math.rad(ns.db.minimapAngle or 200)
    local r = (map:GetWidth() or 140) / 2 + 6
    b:SetPoint("CENTER", map, "CENTER", math.cos(a) * r, math.sin(a) * r)
  else
    local p = ns.db.minimapFree or { "TOPRIGHT", -12, -260 }
    b:SetPoint(p[1], _G.UIParent, p[1], p[2], p[3])
  end
  if ns.db.minimap == false then b:Hide() else b:Show() end
end

function H.CreateMinimapButton()
  local map = _G.Minimap
  if H.mapButton then return end
  local b = _G.CreateFrame("Button", "GPHMinimapButton", _G.UIParent)
  b:SetMovable(true)
  b:SetClampedToScreen(true)
  H.mapButton = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture(COIN)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then ns.UI.ToggleOptions() else ns.UI.Toggle() end
  end)
  b:SetScript("OnDragStart", function(self)
    if not onMap() then self:StartMoving(); return end
    self:SetScript("OnUpdate", function()
      local mx, my = _G.GetCursorPosition()
      local cx, cy = map:GetCenter()
      local s = map:GetEffectiveScale()
      if type(mx) ~= "number" or type(cx) ~= "number" then return end
      ns.db.minimapAngle = math.deg(math.atan2(my / s - cy, mx / s - cx))
      H.PlaceMinimapButton()
    end)
  end)
  b:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    if onMap() then return end
    self:StopMovingOrSizing()
    local x, y, ux, uy = self:GetRight(), self:GetTop(), _G.UIParent:GetRight(), _G.UIParent:GetTop()
    if type(x) == "number" and type(ux) == "number" then
      ns.db.minimapFree = { "TOPRIGHT", math.floor(x - ux + 0.5), math.floor(y - uy + 0.5) }
    end
    H.PlaceMinimapButton()
  end)
  if map and map.HookScript then
    map:HookScript("OnShow", H.PlaceMinimapButton)
    map:HookScript("OnHide", H.PlaceMinimapButton)
  end
  b:SetScript("OnEnter", function(self)
    local G = _G.GameTooltip
    if not G then return end
    G:SetOwner(self, "ANCHOR_LEFT")
    G:SetText("Gold Farm Tool")
    local st = ns.Session.Stats()
    G:AddDoubleLine(L"Or / heure", ns.FormatMoney(st.gph or 0, true), 1, 1, 1, 1, 1, 1)
    G:AddDoubleLine("Total", ns.FormatMoney(st.total or 0, true), 1, 1, 1, 1, 1, 1)
    if st.cost > 0 then G:AddDoubleLine(L"dont consommables", ns.FormatMoney(-st.cost, true), 1, 1, 1, 1, 1, 1) end
    G:AddLine(L"Clic : fenêtre   Clic droit : options   Glisser : déplacer", 0.6, 0.6, 0.6)
    G:Show()
  end)
  b:SetScript("OnLeave", T.HideTip)
  H.PlaceMinimapButton()
end

function H.SetMinimap(on)
  ns.db.minimap = on and true or false
  H.PlaceMinimapButton()
end

-- Options > AddOns : une page qui ouvre les options de GFT.
function H.RegisterSettings()
  local S = _G.Settings
  local p = _G.CreateFrame("Frame")
  p.name = "Gold Farm Tool"
  local title = T.Text(p, "Tab", T.gold)
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Gold Farm Tool " .. ns.VERSION)
  local info = T.Text(p, "Small")
  info:SetPoint("TOPLEFT", 16, -44)
  T.Say(info, K"Les réglages sont dans la fenêtre de l'addon : /gft options")
  local b = T.Button(p, K"Ouvrir les options", 160, 24)
  b:SetPoint("TOPLEFT", 16, -70)
  b:SetScript("OnClick", function()
    if _G.SettingsPanel and _G.SettingsPanel.Close then pcall(_G.SettingsPanel.Close, _G.SettingsPanel) end
    if not ns.UI.frame or not ns.UI.frame:IsShown() then ns.UI.Toggle() end
    if not (ns.UI.options and ns.UI.options:IsShown()) then ns.UI.ToggleOptions() end
  end)
  H.settingsPanel = p
  if S and type(S.RegisterCanvasLayoutCategory) == "function" then
    local ok, cat = pcall(S.RegisterCanvasLayoutCategory, p, "Gold Farm Tool")
    if ok and cat then pcall(S.RegisterAddOnCategory, cat); H.settingsCategory = cat end
  elseif type(_G.InterfaceOptions_AddCategory) == "function" then
    pcall(_G.InterfaceOptions_AddCategory, p)
  end
end

--------------------------------------------------------------------------------
-- Création
--------------------------------------------------------------------------------
function H.Create()
  if H.feedFrame then return end
  T = ns.Theme
  local f = holder("feed", FEED_W, ROWS * (ROW_H + 2), K"Fil de butin")
  -- En-tête des colonnes, au-dessus de la première ligne, visible tant qu'il y a des lignes.
  f.head = _G.CreateFrame("Frame", nil, f)
  f.head:SetSize(FEED_W, 14)
  f.head:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 1)
  f.head.hv = T.Text(f.head, "Tiny", T.muted)
  f.head.hv:SetPoint("RIGHT", -(COL + 6), 0)
  T.Say(f.head.hv, K"HV")
  f.head.pnj = T.Text(f.head, "Tiny", T.muted)
  f.head.pnj:SetPoint("RIGHT", -6, 0)
  T.Say(f.head.pnj, K"PNJ")
  f.head:Hide()
  f.rows = {}
  for i = 1, ROWS do f.rows[i] = newRow(f) end
  H.feedFrame = f
  H.combat = timer("combat", K"Chrono de combat", "Interface\\Icons\\Ability_DualWield")
  H.gather = timer("gather", K"Chrono de récolte", "Interface\\Icons\\INV_Pick_02")
  H.combat:Hide(); H.gather:Hide()
  -- Un seul OnUpdate pour tout : rien à faire quand rien n'est affiché.
  local clock = _G.CreateFrame("Frame")
  clock:SetScript("OnUpdate", function()
    if #H.feed > 0 then H.DrawFeed() end
    if H.combat.state then H.DrawTimer(H.combat) end
    if H.gather.state then H.DrawTimer(H.gather) end
  end)
  H.clock = clock
  H.CreateMinimapButton()
  H.RegisterSettings()
  H.HookToasts()
end

function H.Init()
  T = ns.Theme
  ns.On("GPH_LOOT_ITEM", function(_, entry, qty) H.OnItem(entry, qty) end)
  ns.On("GPH_LOOT_MONEY", function(_, copper) H.OnMoney(copper) end)
  ns.On("PLAYER_REGEN_DISABLED", function() H.StartTimer("combat") end)
  ns.On("PLAYER_REGEN_ENABLED", function() H.StopTimer("combat") end)
  ns.On("UNIT_SPELLCAST_START", function(_, unit, _, spellId) H.OnSpellStart(unit, spellId) end)
  for _, e in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
    ns.On(e, function(_, unit) H.OnSpellEnd(unit) end)
  end
  H.Create()
end
