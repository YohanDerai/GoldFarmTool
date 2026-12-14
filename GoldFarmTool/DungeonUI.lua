-- DungeonUI.lua : onglet Donjon. Portraits ronds des boss et des rares, clic gauche = cibler, clic droit = loots.
--
-- Cibler demande un « bouton sécurisé » de Blizzard, qu'un addon ne peut ni déplacer, ni montrer, ni cacher en
-- combat, pas plus que la fenêtre qui le contient. Les boutons sont donc invisibles, hors de la fenêtre GFT,
-- et posés par-dessus les portraits hors combat. En combat ils restent cliquables, et la fenêtre ne bouge pas.
local _, ns = ...
local L, K = ns.L, ns.K
local UI, T = ns.UI, ns.Theme

local MUTED, GREEN, SEP
T.OnTheme(function() MUTED, GREEN, SEP = T.MUTED, T.GREEN, T.SEP end)
local TABS = { { key = "bosses", label = "Boss" }, { key = "loot", label = "Butin" }, { key = "history", label = "Historique" } }
UI.PORTRAIT_MIN, UI.PORTRAIT_MAX = 16, 50
local RESET_H = 16 -- barre des resets, en bas
local OTHER_H = 14 -- au-dessus : les autres donjons faits dans l'heure, seulement s'il y en a
local RING = { boss = { 0.85, 0.68, 0.30 }, rare = { 0.36, 0.68, 1 }, dead = { 0.3, 0.3, 0.33 },
               spotted = { 1, 0.5, 0 }, found = { 0.25, 1, 0.25 } }

UI.cells, UI.targets = {}, {}

local function M(c) return ns.FormatMoney(c, true) end
local function inCombat() return ns.Call("InCombatLockdown") and true or false end

-- En combat avec des portraits cliquables à l'écran : la fenêtre reste où elle est.
function UI.Frozen() return UI.targetsShown and inCombat() or false end

function UI.DungeonTab()
  local t = ns.db.dungeonTab
  return (t == "loot" or t == "history") and t or "bosses"
end

function UI.SetView(view)
  if ns.char.view == view then return end
  ns.char.view = view
  UI.info = nil
  if view ~= "dungeon" then UI.HideBossLoot() end
  UI.tileCount = nil
  UI.Refresh() -- les totaux d'abord : leur hauteur décide de la disposition
  UI.Layout()
  UI.Refresh()
end

--------------------------------------------------------------------------------
-- Donjon à l'écran : celui où l'on est. Dehors : rien. Le suivi des boss (ns.Dungeon.List) n'en dépend pas.
--------------------------------------------------------------------------------
local EMPTY = { rares = {}, bosses = {} }

function UI.List()
  if ns.char.inDungeon then return ns.Dungeon.List() end
  return EMPTY, "-"
end

-- Nom affiché. Dehors, il reste tant que la session du donjon est en cours.
function UI.PlaceName()
  local D = ns.Dungeon
  if ns.char.inDungeon or ns.Session.State() ~= "stopped" and (D.Instance() or #(ns.Session.Get().runs or {}) > 0) then return D.Name() end
end

--------------------------------------------------------------------------------
-- Portraits
--------------------------------------------------------------------------------
local circle = T.Circle

local function showTooltip(anchor, e)
  local T = _G.GameTooltip
  if not T or not e or not UI.bossPane:IsVisible() then return end
  T:SetOwner(anchor, "ANCHOR_RIGHT")
  T:SetText((ns.Dungeon.BossLabel(e.boss)))
  if e.rare then T:AddLine(L"Boss rare", RING.rare[1], RING.rare[2], RING.rare[3]) end
  for _, o in ipairs(UI.List().rares) do
    for _, name in ipairs(ns.Bosses.Mates(e)) do
      if o.boss[1] == name then T:AddLine(L"Jamais en même temps que : " .. ns.Dungeon.BossLabel(o.boss), 0.76, 0.79, 0.85) end
    end
  end
  local k = ns.Dungeon.Killed(e.kill)
  if k then T:AddLine(L"Tué à " .. ns.FormatTime(k.at), 0.25, 1, 0.25)
  elseif ns.Dungeon.spotted[e.id] then T:AddLine(L"Rare repéré, peut-être celui-ci", 1, 0.5, 0) end
  if UI.TargetMacro(e) then T:AddLine(L"Clic gauche : cibler", 0.6, 0.6, 0.6) end
  T:AddLine(L"Clic droit : loots", 0.6, 0.6, 0.6)
  T:AddLine(L"Clic molette : marquer " .. (k and L"vivant" or L"mort"), 0.6, 0.6, 0.6)
  T:Show()
end

local hideTooltip = T.HideTip

function UI.CellClick(e, btn)
  if btn == "RightButton" then UI.ToggleBossLoot(e); return true end
  if btn == "MiddleButton" then ns.Dungeon.ToggleKilled(e.kill); hideTooltip(); UI.Refresh(); return true end
  return btn ~= "LeftButton"
end

local function getCell(i)
  local c = UI.cells[i]
  if c then return c end
  c = _G.CreateFrame("Frame", nil, UI.bossPane)
  c.ring = circle(c, "BACKGROUND", 38)
  c.ring:SetPoint("TOP", 0, 0)
  c.face = circle(c, "ARTWORK", 34)
  c.face:SetPoint("CENTER", c.ring, "CENTER", 0, 0)
  -- Boss mort : voile léger + croix rouge par-dessus le portrait en noir et blanc.
  c.top = _G.CreateFrame("Frame", nil, c)
  c.top:SetAllPoints(c.ring)
  c.shade = circle(c.top, "OVERLAY", 38)
  c.shade:SetPoint("CENTER", 0, 0)
  c.shade:SetColorTexture(0, 0, 0, 0.4)
  c.cross = c.top:CreateTexture(nil, "OVERLAY", nil, 7)
  c.cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
  c.cross:SetPoint("CENTER", 0, 0)
  -- Rare trouvé : lueur douce qui va et vient sur le portrait.
  c.shine = _G.CreateFrame("Frame", nil, c)
  c.shine:SetAllPoints(c.ring)
  c.shineTex = circle(c.shine, "OVERLAY", 38)
  c.shineTex:SetPoint("CENTER", 0, 0)
  c.shineTex:SetColorTexture(1, 0.8, 0.4, 1)
  c.shineTex:SetBlendMode("ADD")
  c.shine:SetAlpha(0)
  c.pulse = c.shine:CreateAnimationGroup()
  c.pulse:SetLooping("BOUNCE")
  local fade = c.pulse:CreateAnimation("Alpha")
  fade:SetFromAlpha(0)
  fade:SetToAlpha(0.55)
  fade:SetDuration(0.6)
  fade:SetSmoothing("IN_OUT")
  c.name = T.Text(c, "Tiny")
  c.name:SetJustifyH("CENTER")
  if c.name.SetWordWrap then c.name:SetWordWrap(true) end
  c.name:SetPoint("TOP", c.ring, "BOTTOM", 0, -1)
  c.name:SetJustifyV("TOP")
  if c.name.SetMaxLines then c.name:SetMaxLines(2) end
  -- Secours quand le bouton de ciblage n'est pas posé (fenêtre ouverte en plein combat).
  c:EnableMouse(true)
  c:SetScript("OnEnter", function(self) showTooltip(self, self.entry) end)
  c:SetScript("OnLeave", hideTooltip)
  c:SetScript("OnMouseUp", function(self, btn) if self.entry then UI.CellClick(self.entry, btn) end end)
  UI.cells[i] = c
  return c
end

-- Redessiné chaque seconde : ne relance que si le jeu a arrêté l'animation (fenêtre ou onglet caché).
local function setShine(c, on)
  local playing = c.pulse:IsPlaying() and true or false
  if on == playing then return end
  if on then c.pulse:Play() else c.pulse:Stop() end
end

local function setGrey(c, grey)
  if c.face.SetDesaturated then c.face:SetDesaturated(grey) end
end

-- Portrait absent de Data.lua : demandé au jeu grâce au numéro du monstre, puis gardé.
local models = {}
local function askFace(npc)
  if not npc then return nil end
  ns.db.faces = ns.db.faces or {}
  if ns.db.faces[npc] then return ns.db.faces[npc] end
  local m = models[npc]
  if not m then
    m = _G.CreateFrame("PlayerModel", nil, _G.UIParent)
    m:SetSize(1, 1)
    m:SetPoint("BOTTOMLEFT")
    m:SetAlpha(0)
    models[npc] = m
    pcall(m.SetCreature, m, npc)
  end
  local ok, id = pcall(m.GetDisplayInfo, m)
  if not ok or ns.IsSecret(id) or type(id) ~= "number" or id <= 0 then return nil end
  ns.db.faces[npc] = id
  m:Hide()
  return id
end

-- Portrait dessiné par le jeu. Inconnu : un crâne ; coffre : une caisse.
local function drawFace(c)
  local b = c.entry.boss
  local npc = not b.chest and not b.d and b.npcs[1]
  local display = not b.chest and (b.d or askFace(npc))
  c.face:SetTexture(nil)
  if display and type(_G.SetPortraitTextureFromCreatureDisplayID) == "function"
    and pcall(_G.SetPortraitTextureFromCreatureDisplayID, c.face, display) then
    local shown = c.face:GetTexture()
    c.faceOK = shown ~= nil and shown ~= 0 and shown ~= ""
  else
    c.faceOK = false
  end
  if not c.faceOK then
    c.face:SetTexture(b.chest and "Interface\\Icons\\INV_Box_01" or "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
    c.faceOK = not (display or npc) -- rien à attendre
  end
end

--------------------------------------------------------------------------------
-- Boutons de ciblage (sécurisés, invisibles)
--------------------------------------------------------------------------------
-- Rare : ciblé et marqué d'un crâne, pour le voir de loin. En combat, sans résultat : on rend la cible d'avant.
function UI.TargetMacro(e)
  if e.chest or not e.npc then return nil end
  local text = "/cleartarget\n/targetexact " .. ns.Dungeon.BossName(e.boss)
  if e.rare then text = text .. "\n/click [harm,nodead]GPHMark" end
  return text .. "\n/targetlasttarget [noexists,combat]"
end

-- « Chercher les rares » : essaie chaque rare l'un après l'autre. Cible trouvée : clic sur GPHMark avec le numéro du rare.
-- Une macro fait 255 caractères au maximum : au-delà, la suite est dans un autre bouton.
function UI.FindMacros(rares)
  local out, cur, any = {}, "/stopmacro [combat]", false
  for i, e in ipairs(rares) do
    if UI.TargetMacro(e) then
      local step = ("\n/cleartarget\n/targetexact %s\n/click [harm,nodead]GPHMark %d"):format(ns.Dungeon.BossName(e.boss), i)
      if #cur + #step > 235 then
        out[#out + 1] = cur .. "\n/click GPHFind" .. (#out + 2)
        cur = "/stopmacro [combat]"
      end
      cur, any = cur .. step, true
    end
  end
  if any then out[#out + 1] = cur .. "\n/click GPHBack" end
  return out
end

function UI.AfterFind(rares, hits)
  if inCombat() then return end
  local D, names, last = ns.Dungeon, {}, nil
  for i, e in ipairs(rares) do
    if hits[i] then
      names[#names + 1], last = ns.Dungeon.BossLabel(e.boss), e
      D.found[e.id] = true
    else
      D.found[e.id] = nil
    end
  end
  if last and ns.Call("UnitExists", "target") then ns.Bosses.OnExactTarget(last) end
  UI.info = last and GREEN .. table.concat(names, ", ") .. L" : trouvé !|r"
    or MUTED .. L"Aucun rare à portée. Réessaie plus loin.|r"
  UI.infoAt = ns.now()
  UI.Refresh()
end

function UI.AfterTarget(e)
  if inCombat() then return end -- la macro a pu rendre l'ancienne cible : on ne sait pas
  local name = ns.Dungeon.BossLabel(e.boss)
  if ns.Call("UnitExists", "target") then
    ns.Dungeon.found[e.id], UI.info = true, GREEN .. name .. L" : trouvé !|r"
    UI.infoAt = ns.now()
    ns.Bosses.OnExactTarget(e)
  else
    ns.Dungeon.found[e.id] = nil
    UI.info, UI.infoAt = MUTED .. name .. L" : pas à portée.|r", ns.now()
  end
  UI.Refresh()
end

local function secureButton(name, parent)
  local b = _G.CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp")
  b:SetAttribute("useOnKeyDown", false)
  return b
end

-- Boutons cliqués par les macros. « /tm » est interdit aux addons : le crâne passe par un bouton de Blizzard.
local function createHelpers()
  local back, hits, rares = secureButton("GPHBack", _G.UIParent), {}, {}
  UI.mark = secureButton("GPHMark", _G.UIParent)
  UI.mark:SetAttribute("type", "raidtarget")
  UI.mark:SetAttribute("action", "set")
  UI.mark:SetAttribute("marker", 8)
  UI.mark:SetScript("PostClick", function(_, n)
    local e = rares[tonumber(n)]
    if not e or inCombat() then return end
    hits[tonumber(n)] = true
    back:SetAttribute("type", "macro") -- la recherche finit sur le rare trouvé
    back:SetAttribute("macrotext", "/targetexact " .. ns.Dungeon.BossName(e.boss))
  end)
  local f = secureButton("GPHFind1", UI.targetRoot)
  UI.find, UI.finds, UI.back = f, { f }, back
  f:SetAttribute("type1", "macro")
  f:SetScript("PreClick", function()
    if inCombat() then return end
    hits, rares = {}, ns.Dungeon.List().rares
    back:SetAttribute("type", ns.Call("UnitExists", "target") and "macro" or nil) -- rien trouvé : on rend la cible d'avant
    back:SetAttribute("macrotext", "/targetlasttarget")
  end)
  f:SetScript("PostClick", function(_, btn)
    if btn ~= "LeftButton" or UI.View() ~= "dungeon" then return end
    if UI.DungeonTab() ~= "bosses" then UI.dungeonTabs.bosses:GetScript("OnClick")(); return end -- changé d'onglet en combat
    if inCombat() then
      UI.info, UI.infoAt = MUTED .. L"Recherche possible hors combat.|r", ns.now()
      UI.Refresh()
      return
    end
    local r, h = rares, hits
    if _G.C_Timer then _G.C_Timer.After(0.2, function() UI.AfterFind(r, h) end) else UI.AfterFind(r, h) end
  end)
  f:SetScript("OnEnter", function(self)
    UI.dungeonTabs.bosses:LockHighlight()
    local G = _G.GameTooltip
    if not G then return end
    G:SetOwner(self, "ANCHOR_TOP")
    G:SetText(L"Chercher les rares")
    G:AddLine(L"Cible les rares du donjon s'ils sont assez proches. Trop loin, le jeu ne les voit pas : reclique en avançant.", 0.76, 0.79, 0.85, true)
    G:Show()
  end)
  f:SetScript("OnLeave", function() UI.dungeonTabs.bosses:UnlockHighlight(); hideTooltip() end)
end

-- Posé sur l'onglet Boss quand il est déjà ouvert : cliquer dessus cherche les rares.
local function placeFind()
  local v, f = UI.dungeonTabs.bosses, UI.find
  local texts = UI.FindMacros(ns.Dungeon.List().rares)
  local left, top = v:GetLeft(), v:GetTop()
  if #texts == 0 or not left or not top then f:Hide(); return end
  for i, text in ipairs(texts) do
    local b = UI.finds[i]
    if not b then
      b = secureButton("GPHFind" .. i, _G.UIParent)
      b:SetAttribute("type1", "macro")
      UI.finds[i] = b
    end
    b:SetAttribute("macrotext1", text)
  end
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", left, top)
  f:SetSize(v:GetWidth(), v:GetHeight())
  f:Show()
end

local function getTarget(i)
  local b = UI.targets[i]
  if b then return b end
  b = _G.CreateFrame("Button", "GPHTarget" .. i, UI.targetRoot, "SecureActionButtonTemplate")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
  b:SetAttribute("useOnKeyDown", false)
  b:SetAttribute("type1", "macro")
  b:SetScript("PostClick", function(self, btn, down)
    local e = self.entry
    if down or not e or not UI.bossPane:IsVisible() then return end
    if UI.CellClick(e, btn) then return end
    if not UI.TargetMacro(e) then return end
    if _G.C_Timer then _G.C_Timer.After(0.2, function() UI.AfterTarget(e) end) else UI.AfterTarget(e) end
  end)
  b:SetScript("OnEnter", function(self) showTooltip(self, self.entry) end)
  b:SetScript("OnLeave", hideTooltip)
  b:EnableMouseWheel(true)
  b:SetScript("OnMouseWheel", function(_, delta) UI.ScrollBosses(delta) end)
  UI.targets[i] = b
  return b
end

-- Pose les boutons sur les portraits visibles. Impossible en combat : refait à la fin du combat.
function UI.PlaceTargets()
  local root, f = UI.targetRoot, UI.frame
  if not root or inCombat() then return end
  local show = f:IsShown() and UI.bossPane:IsShown()
  local used = 0
  if show then
    root:SetScale(ns.db.scale or 1)
    root:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    for _, c in ipairs(UI.cells) do
      local left, top = c:GetLeft(), c:GetTop()
      if c:IsShown() and c.entry and left and top then
        used = used + 1
        local b = getTarget(used)
        b.entry = c.entry
        b:SetAttribute("macrotext1", UI.TargetMacro(c.entry) or "")
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", left, top)
        b:SetSize(c:GetWidth(), c:GetHeight())
        b:Show()
      end
    end
  end
  for i = used + 1, #UI.targets do UI.targets[i].entry = nil; UI.targets[i]:Hide() end
  UI.targetsShown = used > 0
  if used > 0 then placeFind() end
  if used > 0 then root:Show() else root:Hide() end
end

--------------------------------------------------------------------------------
-- Disposition
--------------------------------------------------------------------------------
function UI.CreateDungeon(f)
  UI.dungeonTabs = {}
  for i, t in ipairs(TABS) do
    local b = T.Tab(f, t.label, T.violet)
    b:SetScript("OnClick", function() ns.db.dungeonTab = t.key; UI.Layout(); UI.Refresh() end)
    UI.dungeonTabs[i], UI.dungeonTabs[t.key] = b, b
  end
  -- Loupe de l'onglet Boss : il cherche les rares.
  local loupe = UI.dungeonTabs.bosses:CreateTexture(nil, "ARTWORK")
  UI.loupe = loupe
  loupe:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  loupe:SetSize(13, 13)
  loupe:SetPoint("CENTER", 27, -1)
  loupe:Hide()
  local p = _G.CreateFrame("Frame", nil, f)
  UI.bossPane = p
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta) UI.ScrollBosses(delta) end)
  p.info = T.Text(p, "Tiny")
  p.info:SetPoint("TOPLEFT", 2, -2)
  p.rares = T.Text(p, "Bold", RING.rare)
  T.Say(p.rares, K"Boss rares")
  p.bosses = T.Text(p, "Bold", RING.boss)
  p.bosses:SetText("Boss")
  p:Hide()
  -- Resets : 5 cases. Pleine = disponible ; sinon elle se remplit et affiche le temps restant.
  local bar = _G.CreateFrame("Frame", nil, f)
  UI.resetBar = bar
  bar:SetHeight(RESET_H)
  bar:EnableMouse(true)
  bar:SetScript("OnEnter", UI.ResetTooltip)
  bar:SetScript("OnLeave", hideTooltip)
  bar:SetScript("OnMouseUp", function(_, btn) if btn == "LeftButton" then hideTooltip(); UI.ResetGame() end end)
  bar.label = T.Text(bar, "Bold")
  bar.label:SetPoint("LEFT", 2, 0)
  bar.slots = {}
  for i = 1, ns.Dungeon.MAX_RESETS do
    local c = _G.CreateFrame("Frame", nil, bar)
    c:SetHeight(14)
    c.back = T.Fill(c, "BACKGROUND", T.dark, 0.85)
    c.back:SetAllPoints(c)
    c.fill = T.Fill(c, "ARTWORK", T.violet, 1)
    c.fill:SetPoint("TOPLEFT", 0, 0)
    c.fill:SetHeight(14)
    c.text = T.Text(c, "Tiny")
    c.text:SetPoint("CENTER", 0, 0)
    bar.slots[i] = c
  end
  bar:Hide()
  -- Une ligne discrète pour les autres donjons faits dans l'heure (ex. LBRS quand on est passé à BRD).
  local other = _G.CreateFrame("Frame", nil, f)
  UI.otherResets = other
  other:SetHeight(OTHER_H)
  other:EnableMouse(true)
  other:SetScript("OnEnter", UI.ResetTooltip)
  other:SetScript("OnLeave", hideTooltip)
  other.text = T.Text(other, "Tiny", T.muted)
  other.text:SetPoint("LEFT", 2, 0)
  other.text:SetPoint("RIGHT", -2, 0)
  other.text:SetJustifyH("LEFT")
  if other.text.SetWordWrap then other.text:SetWordWrap(false) end
  other:Hide()
  UI.targetRoot = _G.CreateFrame("Frame", "GPHTargets", _G.UIParent, "SecureFrameTemplate")
  UI.targetRoot:SetFrameStrata("MEDIUM")
  UI.targetRoot:SetSize(1, 1)
  UI.targetRoot:SetPoint("TOPLEFT")
  UI.targetRoot:Hide()
  createHelpers()
end

function UI.PortraitSize()
  local s = math.floor((tonumber(ns.db.portraitSize) or 28) + 0.5)
  return math.max(UI.PORTRAIT_MIN, math.min(UI.PORTRAIT_MAX, s))
end

function UI.SetPortraitSize(s)
  ns.db.portraitSize = s
  ns.db.portraitSize = UI.PortraitSize()
  if UI.bossPane:IsShown() then UI.LayoutBosses(); UI.PlaceTargets(); UI.Refresh() end
end

-- La taille des portraits est toujours celle choisie par le joueur. Fenêtre trop petite : les noms
-- disparaissent, puis les titres et l'aide, puis la molette fait défiler les lignes de portraits.
local function buildRows(list, w, g)
  local cols, rows = math.max(1, math.floor(w / g[1])), {}
  for _, group in ipairs({ "rares", "bosses" }) do
    for i, e in ipairs(list[group]) do
      if (i - 1) % cols == 0 then rows[#rows + 1] = { group = group, first = i == 1 } end
      table.insert(rows[#rows], e)
    end
  end
  return rows
end

-- Hauteur des lignes first..dernière (un titre au début de chaque groupe et en haut).
local function rowsHeight(rows, first, g)
  local y = g.info
  for i = first, #rows do y = y + g[2] + ((rows[i].first or i == first) and g.label or 0) end
  return y
end

function UI.LayoutBosses()
  if UI.Frozen() then UI.layoutLate = true; return end -- les boutons ne peuvent pas suivre : on attend
  local p = UI.bossPane
  local list, sig = UI.List()
  local w, h = p:GetWidth() or 0, (p:GetHeight() or 0) + 2
  local size = UI.PortraitSize()
  -- Largeur, hauteur, portrait, noms affichés ; label = hauteur des titres, info = ligne d'aide
  local g, rows
  for _, try in ipairs({ { math.max(62, size + 14), size + 28, size, true, label = 16, info = 16 },
    { size + 6, size + 6, size, label = 16, info = 16 }, { size + 6, size + 5, size, label = 4, info = 0 } }) do
    g, rows = try, buildRows(list, w, try)
    if rowsHeight(rows, 1, g) <= h then break end
  end
  local last = 1 -- défilement maximum : la fin de la liste est visible
  while last < #rows and rowsHeight(rows, last, g) > h do last = last + 1 end
  local top = sig == UI.bossSig and math.min(UI.bossTop or 1, last) or 1
  p.rares:Hide(); p.bosses:Hide()
  local y, n, shown, full = g.info, 0, 0, false
  for r, row in ipairs(rows) do
    local label = (row.first or r == top) and g.label or 0
    if r == top and y + label + g[2] > h then label = 0 end -- très peu de place : le portrait avant le titre
    local visible = r >= top and not full and y + label + g[2] <= h
    if r >= top and not visible then full = true end
    if visible then
      if label > 4 then
        p[row.group]:ClearAllPoints()
        p[row.group]:SetPoint("TOPLEFT", 2, -(y + 2))
        p[row.group]:Show()
      end
      y, shown = y + label, shown + 1
    end
    for i, e in ipairs(row) do
      n = n + 1
      local c = getCell(n)
      c:SetSize(g[1], g[2])
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", (i - 1) * g[1], -y)
      for _, t in ipairs({ c.ring, c.shade, c.shineTex }) do t:SetSize(size, size) end
      c.cross:SetSize(size * 0.8, size * 0.8)
      c.name:SetWidth(g[1] - 2)
      c.name:SetText(g[4] and ns.Dungeon.BossLabel(e.boss) or "")
      c.face:SetSize(size - 4, size - 4)
      if c.entry ~= e or not c.faceOK then c.entry, c.tries = e, 0; drawFace(c) end
      if visible then c:Show() else c:Hide() end -- jamais hors de la fenêtre
    end
    if visible then y = y + g[2] end
  end
  for i = n + 1, #UI.cells do UI.cells[i].entry = nil; UI.cells[i]:Hide() end
  UI.bossSig, UI.layoutLate, UI.usedGrid, UI.bossTop, UI.bossLast = sig, nil, g, top, last
  if g.info > 0 or shown == 0 then p.info:Show() else p.info:Hide() end -- sans place : message à côté du nom du donjon
  UI.bossHidden = shown == 0 and #rows > 0 and "all" or shown < #rows and "some" or nil
end

function UI.ScrollBosses(delta)
  if UI.Frozen() or not UI.bossPane:IsShown() then return end
  local top = math.max(1, math.min(UI.bossLast or 1, (UI.bossTop or 1) - delta))
  if top == UI.bossTop then return end
  UI.bossTop = top
  hideTooltip()
  UI.LayoutBosses(); UI.PlaceTargets(); UI.Refresh()
end

-- Suite de UI.Layout pour l'onglet Donjon : totaux, trois onglets, puis le contenu sur toute la hauteur restante.
function UI.LayoutDungeon(w, h, y)
  local bodyH = h - y - 26 - RESET_H - 8
  if UI.othersShown and bodyH - OTHER_H >= 40 then
    bodyH = bodyH - OTHER_H
    UI.otherResets:ClearAllPoints()
    UI.otherResets:SetPoint("TOPLEFT", 12, -(h - RESET_H - 6 - OTHER_H - 1))
    UI.otherResets:SetWidth(w - 24)
    UI.otherResets:Show()
  end
  if h - y >= RESET_H + 6 then
    local bar, slotW = UI.resetBar, math.floor((w - 24 - 72) / ns.Dungeon.MAX_RESETS)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", 12, -(h - RESET_H - 6))
    bar:SetWidth(w - 24)
    for i, c in ipairs(bar.slots) do
      c:ClearAllPoints()
      c:SetPoint("LEFT", 72 + (i - 1) * slotW, 0)
      c:SetWidth(slotW - 3)
    end
    bar.slotW = slotW - 3
    bar:Show()
  end
  UI.mode = bodyH >= 40 and "tabs" or "stats"
  if UI.mode == "tabs" then
    UI.PlaceTabs(UI.dungeonTabs, w - 24, y)
    y = y + 26
    local tab = UI.DungeonTab()
    if tab == "bosses" then
      UI.bossPane:ClearAllPoints()
      UI.bossPane:SetPoint("TOPLEFT", 12, -y)
      UI.bossPane:SetSize(w - 24, bodyH)
      UI.bossPane:Show()
      UI.LayoutBosses()
    else
      local list = tab == "history" and UI.histScroll or UI.bottomScroll
      T.PlaceList(list, 12, y, w - 24, bodyH)
      list:Show()
    end
    y = y + bodyH
  end
  UI.used = y
  UI.PlaceTargets()
end

--------------------------------------------------------------------------------
-- Textes et couleurs
--------------------------------------------------------------------------------
-- Toujours 6 valeurs : une ligne de plus en plein combat décalerait les portraits sous leurs boutons.
function UI.DungeonTiles(st)
  local name, s = UI.PlaceName(), ns.Session.Get()
  -- Temps moyen : runs de cette session, sinon ceux de l'historique pour ce donjon
  local runs, time = #(s.runs or {}), 0
  for _, r in ipairs(s.runs or {}) do time = time + r.time end
  if runs == 0 then
    for _, h in ipairs(ns.char.history or {}) do
      if h.dungeon and h.zone == name then local n, t = ns.Session.Runs(h); runs, time = runs + n, time + t end
    end
  end
  local out = UI.SaleTiles(st)
  out[4] = { L"Monstres", tostring(st.kills) }
  out[5] = s.clear and { L"Fini en", GREEN .. ns.FormatTime(s.clear) .. "|r" }
    or { L"Temps moyen", runs > 0 and UI.Clock(time / runs) .. SEP .. runs .. (runs > 1 and " runs" or " run") or "-" }
  out[6] = UI.BagTile()
  return out
end

local function clock(sec) return ("%d:%02d"):format(math.floor(sec / 60), math.floor(sec) % 60) end
UI.Clock = clock

-- « Run 3 · 08:12 » (ou « Run 3 · en pause », « arrêté ») : le run en cours ; le grand chrono compte toute la session.
function UI.RunText()
  local state = UI.StateText()
  if not ns.Dungeon.Instance() or ns.Session.State() == "stopped" then return state end
  return ("Run %d%s%s"):format(#(ns.Session.Get().runs or {}) + 1, SEP, state ~= "" and state or clock(ns.Dungeon.RunTime()))
end

-- En haut de l'Historique : les runs de la session en cours.
function UI.RunRows()
  local out, runs = {}, ns.Session.Get().runs or {}
  if #runs == 0 then return out end
  out[1] = { left = L"Session en cours", right = clock(ns.Session.Elapsed()), fill = true, font = "GPHFontBold", h = 23 }
  for i, r in ipairs(runs) do
    out[#out + 1] = { left = ("%sRun %d|r  %s"):format(MUTED, i, ns.ZoneText(r.zone)), right = clock(r.time) .. SEP .. r.bosses .. L" boss", indent = 10, h = 18,
      click = function() UI.ShowRun(i, r) end }
  end
  return out
end

function UI.DrawResets()
  local bar, max = UI.resetBar, ns.Dungeon.MAX_RESETS
  local _, waits, refused = ns.Dungeon.Resets()
  local left = ns.Dungeon.ResetsLeft()
  bar.label:SetText("Resets " .. (left == 0 and T.RED or GREEN) .. left .. " / " .. max .. "|r")
  for i, c in ipairs(bar.slots) do
    local wait = waits[i - (max - #waits)] -- disponibles à gauche, puis la plus proche
    local part = wait and 1 - wait / 3600 or 1
    local color = refused and not wait and T.red or T.violet
    c.fill:SetColorTexture(color[1], color[2], color[3], wait and 0.35 or 0.9)
    c.fill:SetWidth(math.max(0.1, (bar.slotW or 40) * part))
    c.text:SetText(wait and clock(wait) or "")
  end
  -- Autres donjons : le plus bloqué, et combien d'autres (le détail au survol).
  local others = ns.Dungeon.OtherResets()
  if (#others > 0) ~= (UI.othersShown or false) then
    UI.othersShown = #others > 0
    UI.Layout()
  end
  local o = others[1]
  if o then
    local text = ("%s  %s%d / %d|r"):format(o.name, o.left == 0 and T.RED or GREEN, o.left, max)
    if o.left == 0 then text = text .. "  ·  " .. (L"+1 dans %s"):format(clock(o.waits[1])) end
    if #others == 2 then text = text .. "  ·  " .. L"+1 autre donjon"
    elseif #others > 2 then text = text .. "  ·  " .. (L"+%d autres donjons"):format(#others - 1) end
    UI.otherResets.text:SetText(text)
  end
end

function UI.ResetTooltip(self)
  local G = _G.GameTooltip
  if not G then return end
  local last, waits, refused = ns.Dungeon.Resets()
  local max = ns.Dungeon.MAX_RESETS
  G:SetOwner(self, "ANCHOR_TOP")
  G:SetText(last and last.name or L"Resets de donjon")
  G:AddDoubleLine(L"Resets restants", ns.Dungeon.ResetsLeft() .. " / " .. max, 1, 1, 1, 1, 1, 1)
  if #waits > 0 then
    G:AddDoubleLine(L"Prochain de retour", clock(waits[1]), 1, 1, 1, 1, 1, 1)
    G:AddDoubleLine(L"Tous de retour", clock(waits[#waits]), 1, 1, 1, 1, 1, 1)
  end
  if refused then G:AddLine(L"Le jeu vient de refuser l'entrée : réessaie dans quelques minutes.", 1, 0.42, 0.42, true) end
  local others = ns.Dungeon.OtherResets()
  if #others > 0 then
    G:AddLine(" ")
    G:AddLine(L"Autres donjons", T.gold[1], T.gold[2], T.gold[3])
    for _, o in ipairs(others) do
      local right = (o.left == 0 and T.RED or GREEN) .. o.left .. " / " .. max .. "|r"
      right = right .. MUTED .. "  " .. (o.left == 0 and (L"+1 dans %s"):format(clock(o.waits[1]))
        or (L"tous dans %s"):format(clock(o.waits[#o.waits]))) .. "|r"
      G:AddDoubleLine(o.name, right, 1, 1, 1, 1, 1, 1)
    end
    G:AddLine(" ")
  end
  if self == UI.resetBar then G:AddLine(L"Clic : réinitialiser le donjon dans le jeu. Le chrono continue.", 0.45, 1, 0.55, true) end
  G:AddLine(L"5 par heure, pour chaque donjon. Chaque entrée dans un donjon neuf prend une place, rendue 1 h plus tard.", 0.76, 0.79, 0.85, true)
  G:Show()
end

-- Résultat du dernier ciblage : affiché 6 secondes.
local function recentInfo()
  if UI.info and ns.now() - (UI.infoAt or 0) > 6 then UI.info = nil end
  return UI.info
end

local function spottedInfo(list)
  if ns.Dungeon.unsure then return L"|cffff8000Rare mort : clique sur son portrait près du corps.|r" end
  for _, e in ipairs(list.rares) do
    if ns.Dungeon.spotted[e.id] then return L"|cffff8000Rare repéré ! Clique sur son portrait.|r" end
  end
end

-- Fenêtre trop petite pour la ligne d'aide : le message remplace le nom du donjon.
function UI.PlaceMessage()
  if UI.mode ~= "tabs" or not UI.bossPane:IsShown() or UI.bossPane.info:IsShown() then return nil end
  if not ns.char.inDungeon then return recentInfo() end
  return recentInfo() or (spottedInfo(ns.Dungeon.List()) and (ns.Dungeon.unsure and L"|cffff8000Rare mort : lequel ?|r" or L"|cffff8000Rare repéré !|r"))
end

local function defaultInfo(list)
  if not ns.char.inDungeon then return MUTED .. L"Entre dans un donjon.|r" end
  if #list.bosses + #list.rares == 0 then return MUTED .. L"Boss inconnus ici, mais le run est compté.|r" end
  local spotted = spottedInfo(list)
  if spotted then return spotted end
  if UI.bossHidden == "all" then return MUTED .. L"Agrandis la fenêtre pour voir les portraits.|r" end
  if UI.bossHidden then return MUTED .. L"Molette : voir les autres boss|r" end
  return MUTED .. L"Clic gauche : cibler" .. SEP .. MUTED .. L"clic droit : loots|r"
end

function UI.DrawBosses()
  local D, list, sig = ns.Dungeon, UI.List()
  if sig ~= UI.bossSig and not UI.Frozen() then UI.LayoutBosses(); UI.PlaceTargets() end
  UI.bossPane.info:SetText(recentInfo() or defaultInfo(list))
  for _, c in ipairs(UI.cells) do
    local e = c.entry
    if e and c:IsShown() then
      if not c.faceOK and (c.tries or 0) < 30 then c.tries = (c.tries or 0) + 1; drawFace(c) end -- portrait pas encore chargé
      local dead, found, spotted = D.Killed(e.kill) ~= nil, D.found[e.id], D.spotted[e.id]
      local color = dead and RING.dead or found and RING.found or spotted and RING.spotted
        or e.rare and RING.rare or RING.boss
      c.ring:SetColorTexture(color[1], color[2], color[3], 1)
      if dead then c.top:Show() else c.top:Hide() end
      setGrey(c, dead)
      setShine(c, not dead and (found or spotted) and true or false)
      c.dead = dead
    end
  end
end

-- Suite de UI.Draw pour l'onglet Donjon.
function UI.DrawDungeon()
  local tab = UI.DungeonTab()
  if tab == "bosses" and #UI.List().rares > 0 then UI.loupe:Show() else UI.loupe:Hide() end
  UI.DrawResets()
  for _, t in ipairs(TABS) do T.SetTab(UI.dungeonTabs[t.key], t.key == tab) end
  if UI.mode == "tabs" then
    if tab == "bosses" then UI.DrawBosses()
    elseif tab == "history" then UI.RenderHistory()
    else T.SetRows(UI.bottomScroll, UI.DisenchantRows(UI.LootRows(true)), L"Aucun objet.") end
  end
end

--------------------------------------------------------------------------------
-- Fenêtre des loots d'un boss (clic droit)
--------------------------------------------------------------------------------
local LOOT_W, LOOT_MAX = 290, 340

function UI.HideBossLoot()
  if UI.lootFrame then UI.lootFrame:Hide() end
  UI.lootEntry = nil
end

-- Fenêtre à côté de GFT, même fond : titre, croix, liste.
local function sidePanel(name, w, onClose)
  local f = _G.CreateFrame("Frame", name, _G.UIParent)
  f:SetSize(w, LOOT_MAX)
  f:SetScale(ns.db.scale or 1)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints(f)
  f.title = T.Text(f, "Tab", T.violet)
  f.title:SetPoint("TOPLEFT", 14, -10)
  f.title:SetWidth(w - 48)
  T.Close(f, onClose):SetPoint("TOPRIGHT", -7, -5)
  local line = T.Fill(f, "BORDER", T.violet, 0.6)
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", 12, -28)
  line:SetPoint("TOPRIGHT", -12, -28)
  f.scroll = T.List(f, name .. "Scroll", 0)
  f.rows = f.scroll.rows
  return f
end

UI.SidePanel = sidePanel

local function createLoot()
  UI.lootFrame = sidePanel("GPHBossLoot", LOOT_W, UI.HideBossLoot)
  UI.ApplyStyle()
  return UI.lootFrame
end

-- Ajoute les objets d'un boss, avec leur prix.
local function addLoot(rows, boss, indent)
  local got = ns.Session.In("dungeon", ns.Session.Get).items
  for _, id in ipairs(boss.i or {}) do
    local entry = { id = id }
    ns.Prices.Refresh(entry)
    local ah = ns.Prices.AHUnit(entry)
    rows[#rows + 1] = { icon = T.ItemIcon(id), h = 24, id = id, link = entry.link, indent = indent, trend = true,
      click = function() UI.ItemClick({ id = id, link = entry.link, q = entry.quality, n = 1, ah = ah, v = entry.vendor }) end,
      left = (got[id] and GREEN .. L"reçu|r " or "") .. T.ItemName(entry, L"Objet " .. id),
      right = ah and MUTED .. L"HV" .. "|r " .. M(ah) or (entry.vendor or 0) > 0 and MUTED .. L"PNJ" .. "|r " .. M(entry.vendor) or MUTED .. "-|r" }
  end
  return rows
end

function UI.DrawBossLoot()
  local f, e = UI.lootFrame, UI.lootEntry
  if not f or not e or not f:IsShown() then return end
  f.title:SetText((ns.Dungeon.BossLabel(e.boss)))
  local rows = addLoot({}, e.boss)
  -- La fenêtre s'adapte au nombre d'objets
  local h = math.min(LOOT_MAX, 44 + math.max(1, #rows) * 24)
  f:SetHeight(h)
  T.PlaceList(f.scroll, 12, 34, LOOT_W - 24, h - 42)
  T.SetRows(f.scroll, rows, L"Aucun loot connu.")
end

function UI.ToggleBossLoot(e)
  local f = UI.lootFrame or createLoot()
  if UI.lootEntry == e and f:IsShown() then UI.HideBossLoot(); return end
  UI.lootEntry = e
  UI.HideDungeons()
  if UI.HideDetail then UI.HideDetail() end
  f.side = UI.PlaceBeside(f, LOOT_W)
  f:Show()
  hideTooltip()
  UI.DrawBossLoot()
end

--------------------------------------------------------------------------------
-- Tous les donjons (flèche à côté de l'engrenage) : un clic déplie un donjon, puis un boss.
--------------------------------------------------------------------------------
local LIST_W, LIST_H = 300, 440

-- Portrait rond dans une ligne de liste. Renvoie où commence le nom.
local function rowFace(e)
  return function(row, x)
    local d = row.disc
    if not d then
      d = _G.CreateFrame("Frame", nil, row)
      d:SetSize(24, 24)
      d.ring = circle(d, "BACKGROUND", 24)
      d.ring:SetPoint("CENTER", 0, 0)
      d.face = circle(d, "ARTWORK", 21)
      d.face:SetPoint("CENTER", 0, 0)
      row.disc = d
    end
    d:ClearAllPoints()
    d:SetPoint("LEFT", x, 0)
    d:Show()
    local c = e.rare and RING.rare or RING.boss
    d.ring:SetColorTexture(c[1], c[2], c[3], 1)
    if d.entry ~= e then d.entry, d.faceOK, d.tries = e, false, 0 end
    if not d.faceOK and d.tries < 30 then d.tries = d.tries + 1; drawFace(d) end
    return x + 30
  end
end

local order
local function dungeonOrder()
  if order then return order end
  order = {}
  for i, d in ipairs(ns.DUNGEONS) do
    local lo, hi = ns.Dungeon.Levels(d.key)
    order[i] = { d = d, lo = lo, hi = hi, at = i }
  end
  table.sort(order, function(a, b) -- du plus bas niveau au plus haut, niveau inconnu à la fin
    local x, y = (a.lo or 99) * 100 + (a.hi or 99), (b.lo or 99) * 100 + (b.hi or 99)
    if x ~= y then return x < y end
    return a.at < b.at
  end)
  return order
end

function UI.DungeonRows()
  local D, rows, f = ns.Dungeon, {}, UI.dungeons
  local inst = ns.char.inDungeon and D.Instance()
  for _, o in ipairs(dungeonOrder()) do
    local d, icon = o.d, ns.MAP_ICONS[o.d.map]
    local open = f.open == d.key
    local here = inst and (inst.key == d.key or not inst.key and inst.map == d.map)
    rows[#rows + 1] = { key = d.key, h = 32, icon = icon[1], coord = icon[2] and icon, fill = open, font = "GPHFontBold",
      left = ns.ZoneText(D.NameOf(d.key)), color = (open or here) and T.violet,
      right = o.lo and MUTED .. o.lo .. (o.hi > o.lo and "-" .. o.hi or "") .. "|r" or "",
      click = function() f.open, f.boss = not open and d.key or nil, nil; UI.DrawDungeons(d.key) end }
    if open then
      local list = D.ListOf(d.key)
      for _, group in ipairs({ list.rares, list.bosses }) do
        for _, e in ipairs(group) do
          local shown = f.boss == e
          rows[#rows + 1] = { key = e, h = 28, indent = 10, disc = rowFace(e), left = D.BossLabel(e.boss), color = shown and T.violet,
            right = e.rare and L"|cff5cadffrare|r" or "",
            click = function() f.boss = not shown and e or nil; UI.DrawDungeons(e) end }
          if shown then
            local n = #rows
            addLoot(rows, e.boss, 28)
            if #rows == n then rows[n + 1] = { left = L"Aucun loot connu.", muted = true, indent = 28, h = 20 } end
          end
        end
      end
    end
  end
  return rows
end

-- clicked : la ligne cliquée reste sous la souris, même si une autre se replie au-dessus.
function UI.DrawDungeons(clicked)
  local f = UI.dungeons
  if not f or not f:IsShown() then return end
  local function top(rows) local y = 0; for _, r in ipairs(rows or {}) do if r.key == clicked then return y end y = y + r.h end end
  local old, scroll = clicked and top(f.data), f.scroll.bar:GetValue() or 0
  f.title:SetText(L"Donjons")
  f.data = UI.DungeonRows()
  T.SetRows(f.scroll, f.data)
  local new = old and top(f.data)
  if new then f.scroll.bar:SetValue(math.max(0, math.min(f.scroll.range or 0, new - old + scroll))) end
end

-- Flèche vers la droite ; vers la gauche quand la liste est ouverte.
local function turnArrow(open)
  if open then UI.arrow.tex:SetTexCoord(1, 0, 0, 1) else UI.arrow.tex:SetTexCoord(0, 1, 0, 1) end
end

function UI.HideDungeons()
  if UI.dungeons then UI.dungeons:Hide() end
  turnArrow(false)
end

function UI.ToggleDungeons()
  local f = UI.dungeons
  if f and f:IsShown() then UI.HideDungeons(); return end
  if not f then
    f = sidePanel("GPHDungeons", LIST_W, UI.HideDungeons)
    UI.dungeons = f
    f:SetHeight(LIST_H)
    T.PlaceList(f.scroll, 12, 34, LIST_W - 24, LIST_H - 42)
    UI.ApplyStyle()
  end
  UI.HideBossLoot()
  if UI.options then UI.options:Hide() end
  T.HideTip()
  if UI.HideDetail then UI.HideDetail() end
  f.side = UI.PlaceBeside(f, LIST_W)
  f:Show()
  turnArrow(true)
  UI.DrawDungeons()
end

function UI.InitDungeon()
  ns.On("PLAYER_REGEN_ENABLED", function()
    if UI.layoutLate then UI.SetScale(ns.db.scale or 1); UI.Layout(); UI.Refresh() else UI.PlaceTargets() end
  end)
  -- Noms et prix des objets : le jeu les envoie parfois après coup.
  ns.On("GET_ITEM_INFO_RECEIVED", function()
    if UI.lootPending or not UI.lootEntry or not _G.C_Timer then return end
    UI.lootPending = true
    _G.C_Timer.After(0.3, function() UI.lootPending = nil; UI.DrawBossLoot() end)
  end)
end
