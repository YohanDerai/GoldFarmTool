-- Rares.lua : un rare apparaît (barre de vie au-dessus de sa tête) : son d'alerte au choix, son nom au milieu
-- de l'écran, et une tête de mort au-dessus de lui. En donjon comme en farm, sans avoir à le cibler.
-- La vraie marque du jeu (/tm) est réservée aux clics du joueur : la tête de mort de GFT n'est vue que par toi.
local _, ns = ...
local L = ns.L
local R = ns.Module("Rares")

R.SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
R.AGAIN = 300 -- secondes : le même rare ne resonne pas avant 5 min (il sort et rentre dans le champ de vision)

-- Sons d'alerte : nom dans SOUNDKIT (s'il existe dans ce jeu), sinon numéro du son.
R.SOUNDS = {
  { key = "RAID_WARNING", id = 8959, name = "Alerte de raid" },
  { key = "READY_CHECK", id = 8960, name = "Appel « Prêt ? »" },
  { key = "ALARM_CLOCK_WARNING_3", id = 12889, name = "Réveil" },
  { key = "UI_RAID_BOSS_WHISPER_WARNING", id = 37666, name = "Murmure de boss" },
  { key = "RAID_BOSS_EMOTE_WARNING", id = 12197, name = "Emote de boss" },
  { key = "PVP_THROUGH_QUEUE", id = 8459, name = "Champ de bataille prêt" },
  { key = "PVP_WARNING_HORDE", id = 8174, name = "Cor de guerre" },
  { key = "TELL_MESSAGE", id = 3081, name = "Message privé" },
  { key = "IG_QUEST_LIST_COMPLETE", id = 878, name = "Quête terminée" },
  { key = "LEVEL_UP", id = 888, name = "Niveau supérieur" },
  { key = "UI_EPICLOOT_TOAST", id = 31578, name = "Butin épique" },
  { key = "UI_LEGENDARY_LOOT_TOAST", id = 63971, name = "Butin légendaire" },
  { key = "MAP_PING", id = 3175, name = "Signal sur la carte" },
  { key = "UI_BNET_TOAST", id = 18019, name = "Notification" },
}

function R.Find(key)
  for i, s in ipairs(R.SOUNDS) do if s.key == key then return s, i end end
end

-- Son choisi (nil : aucun).
function R.Current()
  local key = ns.db.rareSound
  if key == "none" then return nil end
  return R.Find(key) or R.SOUNDS[1]
end

function R.SoundId(s)
  if not s then return nil end
  local kit = _G.SOUNDKIT
  return type(kit) == "table" and type(kit[s.key]) == "number" and kit[s.key] or s.id
end

function R.Play(s)
  local id = R.SoundId(s)
  if id and type(_G.PlaySound) == "function" then pcall(_G.PlaySound, id, "Master") end
end

-- Options : son suivant (step = 1) ou précédent (-1), « Aucun » entre le dernier et le premier. Joué pour l'essayer.
function R.Cycle(step)
  local _, i = R.Find(ns.db.rareSound)
  if ns.db.rareSound == "none" then i = 0 end
  i = ((i or 1) + step) % (#R.SOUNDS + 1)
  ns.db.rareSound = i == 0 and "none" or R.SOUNDS[i].key
  R.Play(R.Current())
end

function R.SoundName()
  local s = R.Current()
  return s and L(s.name) or L"Aucun"
end

--------------------------------------------------------------------------------
-- Détection : un monstre rare vivant et attaquable
--------------------------------------------------------------------------------
local function isRare(unit)
  local class = ns.Call("UnitClassification", unit)
  return (class == "rare" or class == "rareelite") and ns.Call("UnitIsDead", unit) == false
    and ns.Call("UnitCanAttack", "player", unit) == true
end
R.IsRare = isRare

R.seen = {} -- [guid] = dernière alerte

-- Son + nom au milieu de l'écran, une fois par rare (et pas plus d'une fois toutes les 5 min pour le même).
function R.Alert(unit)
  local guid = ns.Call("UnitGUID", unit)
  local key = guid or ("?" .. tostring(ns.Call("UnitName", unit)))
  local now = ns.now()
  if R.seen[key] and now - R.seen[key] < R.AGAIN then return false end
  R.seen[key] = now
  R.Play(R.Current())
  local name = ns.Call("UnitName", unit)
  local msg = type(name) == "string" and (L"Rare repéré : %s"):format(name) or L"Rare repéré !"
  local rw = _G.RaidNotice_AddMessage
  if type(rw) == "function" and _G.RaidWarningFrame and _G.ChatTypeInfo then
    pcall(rw, _G.RaidWarningFrame, msg, _G.ChatTypeInfo["RAID_WARNING"])
  end
  ns.Print("|cffff8000" .. msg .. "|r")
  return true
end

--------------------------------------------------------------------------------
-- Tête de mort au-dessus de la barre de vie du rare
--------------------------------------------------------------------------------
R.skulls = {} -- [plaque] = cadre de la tête de mort

local function plateOf(unit)
  local NP = _G.C_NamePlate
  local plate = NP and ns.Call(NP.GetNamePlateForUnit, unit)
  if type(plate) ~= "table" or (plate.IsForbidden and plate:IsForbidden()) then return nil end
  return plate
end

function R.ShowSkull(unit)
  if ns.db.rareSkull == false then return end
  local plate = plateOf(unit)
  if not plate then return end
  local s = R.skulls[plate]
  if not s then
    local ok, f = pcall(_G.CreateFrame, "Frame", nil, plate)
    if not ok or not f then return end
    s = f
    s:SetSize(30, 30)
    s:SetPoint("BOTTOM", plate, "TOP", 0, 4)
    s.tex = s:CreateTexture(nil, "OVERLAY")
    s.tex:SetAllPoints(s)
    s.tex:SetTexture(R.SKULL)
    R.skulls[plate] = s
  end
  s.unit = unit
  -- Déjà une vraie marque du jeu sur lui : pas de deuxième icône.
  local mark = ns.Call("GetRaidTargetIndex", unit)
  if type(mark) == "number" then s:Hide() else s:Show() end
end

function R.HideSkull(unit)
  for _, s in pairs(R.skulls) do
    if s.unit == unit then s:Hide(); s.unit = nil end
  end
end

function R.HideAll()
  for _, s in pairs(R.skulls) do s:Hide(); s.unit = nil end
end

-- Barre de vie qui apparaît : un rare ?
function R.OnPlate(unit)
  if not isRare(unit) then return end
  R.ShowSkull(unit)
  R.Alert(unit)
end

-- Plus de tête de mort sur un rare mort ; une vraie marque posée ou retirée : on suit.
function R.Refresh()
  for _, s in pairs(R.skulls) do
    if s.unit then
      if isRare(s.unit) then R.ShowSkull(s.unit) else s:Hide(); s.unit = nil end
    end
  end
end

function R.SetSkull(on)
  ns.db.rareSkull = on and true or false
  if not on then R.HideAll() end
  local NP = _G.C_NamePlate
  if on and NP and type(NP.GetNamePlates) == "function" then
    for _, plate in ipairs(ns.Call(NP.GetNamePlates) or {}) do
      local unit = plate.namePlateUnitToken
      if type(unit) == "string" and isRare(unit) then R.ShowSkull(unit) end
    end
  end
end

function R.Init()
  ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit) if not ns.IsSecret(unit) then R.OnPlate(unit) end end)
  ns.On("NAME_PLATE_UNIT_REMOVED", function(_, unit) if not ns.IsSecret(unit) then R.HideSkull(unit) end end)
  ns.On("RAID_TARGET_UPDATE", function() R.Refresh() end)
  -- UNIT_HEALTH arrive des dizaines de fois par seconde en groupe : rien à faire sans tête de mort affichée.
  local function anyShown() for _, s in pairs(R.skulls) do if s.unit then return true end end return false end
  ns.On("UNIT_HEALTH", function(_, unit)
    if anyShown() and type(unit) == "string" and not ns.IsSecret(unit) and unit:match("^nameplate") then
      for _, s in pairs(R.skulls) do if s.unit == unit and not isRare(unit) then s:Hide(); s.unit = nil end end
    end
  end)
end
