-- Tests hors-jeu de GPH.  Lancer :  lua run_tests.lua  (depuis ce dossier ou avec le chemin)
local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local ADDON_DIR = here .. "/../../GoldFarmTool/"

--------------------------------------------------------------------------------
-- Faux environnement WoW
--------------------------------------------------------------------------------
local W
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local noop = function() end

-- Cadre permissif : toute méthode inconnue existe et ne fait rien.
local function newFrame(kind, name, parent, layer, font)
  local f = { kind = kind, name = name, parent = parent, layer = layer, font = font, scripts = {}, events = {}, shown = true, text = nil, points = {} }
  local methods = {}
  function methods:RegisterEvent(e)
    if W.forbidden[e] then error("événement interdit " .. e) end
    self.events[e] = true
  end
  function methods:SetScript(n, fn) self.scripts[n] = fn end
  function methods:GetScript(n) return self.scripts[n] end
  function methods:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
  function methods:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
  function methods:IsShown() return self.shown end
  function methods:IsVisible() return self.shown end
  function methods:SetAttribute(k, v) if W.lockdown then error("bouton sécurisé modifié en combat") end self.attr = self.attr or {}; self.attr[k] = v end
  function methods:SetText(t) self.text = t end
  function methods:GetText() return self.text end
  function methods:GetStringHeight() return 100 end
  function methods:SetPoint(...)
    local a = { ... }
    self.points[#self.points + 1] = a
    if a[1] == "TOPLEFT" and a[3] == "BOTTOMLEFT" then self.left, self.top = a[4], a[5] end
  end
  function methods:ClearAllPoints() self.points = {} end
  function methods:GetLeft() local v = rawget(self, "left"); return type(v) == "number" and v or 100 end -- row.left est un texte
  function methods:GetTop() return rawget(self, "top") or 700 end
  function methods:GetEffectiveScale() return 1 end
  function methods:GetPoint() return "TOPLEFT", nil, "BOTTOMLEFT", 12, 34 end
  function methods:CreateFontString(_, layer, font) return newFrame("FontString", nil, self, layer, font) end
  function methods:SetFontString(fs) self.fs = fs end
  function methods:SetFontObject(font) self.font = font end
  function methods:SetJustifyH(j) self.justify = j end
  function methods:SetAllPoints(to) self.all = to or self.parent end
  function methods:SetTexture(t) self.texture = t end
  function methods:GetTexture() return self.texture end
  function methods:SetAlpha(a) self.alpha = a end
  function methods:SetFrameStrata(s) self.strata = s end
  function methods:SetScrollChild(c) self.scrollChild = c end
  function methods:SetThumbTexture(t) self.thumbTexture = t end
  function methods:SetMinMaxValues(a, b) self.min, self.max = a, b end
  function methods:SetScale(n) self.scale = n end
  function methods:GetScale() return self.scale or 1 end
  function methods:StartMoving() self.moving = true end
  function methods:SetChecked(v) self.checked = v and true or false end
  function methods:GetChecked() return self.checked end
  function methods:SetHeight(h) self.height = h end
  function methods:SetWidth(w) self.width = w end
  function methods:SetSize(w, h)
    self.width, self.height = w, h
    if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end
  end
  function methods:GetWidth() return self.width end
  function methods:GetHeight() return self.height end
  function methods:StartSizing(point) self.sizing = point end
  function methods:StopMovingOrSizing() self.sizing = false; self.moving = false end
  function methods:CreateTexture(_, layer) return newFrame("Texture", nil, self, layer) end
  function methods:SetColorTexture(r, g, b, a) self.color, self.texture = { r, g, b, a }, nil end
  function methods:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
  function methods:CreateMaskTexture() return newFrame("MaskTexture", nil, self, "MASK") end
  function methods:CreateLine(_, layer) return newFrame("Line", nil, self, layer) end
  function methods:GetName() return self.name end
  function methods:SetTextColor(r, g, b) self.textColor = { r, g, b } end
  function methods:CreateAnimationGroup() return newFrame("AnimationGroup") end
  function methods:CreateAnimation() return newFrame("Animation") end
  function methods:Play() self.playing = true; self.plays = (self.plays or 0) + 1 end
  function methods:Stop() self.playing = false end
  function methods:IsPlaying() return self.playing end
  function methods:SetValue(v)
    self.value = v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
  end
  function methods:GetValue() return self.value end
  return setmetatable(f, { __index = function(_, k) return methods[k] or (type(k) == "string" and k:match("^%u") and noop) or nil end })
end

local function itemLink(id)
  local it = W.items[id]
  return ("|cff%s|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(it and it.color or "ffffff", id, it and it.name or "?")
end

local function boot(opts)
  opts = opts or {}
  W = {
    t = opts.t or 1000000, items = opts.items or {}, ah = opts.ah or {}, units = {}, loot = {}, money = 0, frames = {},
    tickers = {}, afters = {}, free = { 16, 0, 0, 0, 0 }, forbidden = {}, chat = {}, sounds = 0,
    zone = "Les Maleterres", combat = false,
  }
  W.forbidden.COMBAT_LOG_EVENT_UNFILTERED = opts.forbidCLEU
  local G = _G
  G.GPHDB, G.GPHCharDB = opts.db, opts.charDB
  G.GoldFarmTool = nil
  G.issecretvalue = function(v) return v == SECRET end
  G.time = function() return W.t end
  G.GetServerTime = function() return W.t end
  G.date = os.date
  G.GetLocale = function() return opts.locale or "frFR" end
  G.GetTime = function() return W.t end
  G.CreateFont = function(name) return newFrame("Font", name) end
  G.CreateFrame = function(kind, name, parent)
    local f = newFrame(kind, name, parent); W.frames[#W.frames + 1] = f
    if name then G[name] = f end
    return f
  end
  G.UIParent = newFrame("Frame")
  G.BackdropTemplateMixin = {}
  G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) W.chat[#W.chat + 1] = m end }
  G.SlashCmdList = {}
  G.C_Timer = {
    NewTicker = function(d, fn) W.tickers[#W.tickers + 1] = { d = d, fn = fn }; return {} end,
    After = function(d, fn) W.afters[#W.afters + 1] = fn end,
  }
  G.GetMoney = function() return W.money end
  W.cursor = { 0, 0 }
  G.GetCursorPosition = function() return W.cursor[1], W.cursor[2] end
  G.GetRealZoneText = function() return W.zone end
  G.PlaySound = function() W.sounds = W.sounds + 1 end
  G.SOUNDKIT = { RAID_WARNING = 8959 }
  G.ERR_INV_FULL = "L'inventaire est plein."
  G.StaticPopupDialogs = {}
  G.StaticPopup_Show = function(name) G.StaticPopupDialogs[name].OnAccept() end
  -- Chaînes françaises du client
  G.LOOT_ITEM_SELF = "Vous recevez le butin : %s."
  G.LOOT_ITEM_SELF_MULTIPLE = "Vous recevez le butin : %sx%d."
  G.LOOT_ITEM = "%s reçoit le butin : %s."
  G.YOU_LOOT_MONEY = opts.youLootMoney or "Vous ramassez %s"
  G.LOOT_MONEY_SPLIT = "Votre part du butin : %s"
  G.GOLD_AMOUNT, G.SILVER_AMOUNT, G.COPPER_AMOUNT = "%d Or", "%d Argent", "%d Cuivre"
  G.COMBATLOG_XPGAIN_FIRSTPERSON = opts.xpFormat or "%s meurt, vous gagnez %d points d'expérience."
  -- Objets
  G.C_Item = {
    GetItemInfo = function(item)
      local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
      local it = W.items[id]
      if not it then return nil end
      return it.name, itemLink(id), it.quality or 1, it.ilvl or 10, 1, "Divers", "Divers", 20, "", 0, it.sell or 0, 15, 0, it.bind or 0
    end,
    GetItemInfoInstant = function(id)
      local it = W.items[id]
      if it then return id, "", "", "", 0, it.class or 15, 0 end
    end,
  }
  G.Auctionator = not opts.noAuctionator and {
    API = { v1 = {
      GetAuctionPriceByItemID = function(caller, id) assert(caller == "GoldFarmTool"); return W.ah[id] end,
      GetAuctionPriceByItemLink = function(caller, link) return W.ah[tonumber(link:match("item:(%d+)"))] end,
      GetAuctionAgeByItemID = function(caller, id) if W.ah[id] then return (W.ahAge or {})[id] or 0 end end,
      RegisterForDBUpdate = function(caller, fn) W.onAuctionatorScan = fn end,
    } },
  } or nil
  -- Sacs : W.bags[bag][slot] = itemId ; utiliser un objet = clic droit (accroché par l'addon)
  W.bags = {}
  G.C_Container = {
    GetContainerNumFreeSlots = function(bag) return W.free[bag + 1] or 0, 0 end,
    GetContainerNumSlots = function(bag) return W.bags[bag] and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot)
      local id = W.bags[bag] and W.bags[bag][slot]
      local x = W.bagExtra and W.bagExtra[bag .. ":" .. slot] or {}
      return id and { itemID = id, hyperlink = itemLink(id), stackCount = x.count or 1, isLocked = x.locked } or nil
    end,
    UseContainerItem = function(bag, slot) if W.onUse then W.onUse(bag, slot) end end,
  }
  G.hooksecurefunc = function(tbl, name, fn)
    if type(tbl) == "string" then tbl, name, fn = _G, tbl, name end
    local orig = tbl[name]
    tbl[name] = function(...) local r = orig(...); fn(...); return r end
  end
  G.IsFishingLoot = function() return W.fishing == true end
  W.spellNames = { [2366] = "Cueillette des herbes", [2575] = "Minage", [8613] = "Dépeçage",
                   [7620] = "Pêche", [3365] = "Ouverture" }
  G.C_Spell = { GetSpellName = function(id) return W.spellNames[id] end }
  G.GameTooltip = newFrame("GameTooltip")
  -- Unités : W.units[u] = { guid, name, dead, tapDenied, threat, combat, targetsUs }
  local function U(u) return W.units[u] end
  G.UnitGUID = function(u) return U(u) and U(u).guid end
  G.UnitName = function(u) return U(u) and U(u).name end
  G.UnitExists = function(u) return U(u) ~= nil end
  G.UnitIsDead = function(u) return U(u) and U(u).dead or false end
  G.UnitIsTapDenied = function(u) return U(u) and U(u).tapDenied or false end
  G.UnitThreatSituation = function(who, u) if who == "player" and U(u) then return U(u).threat end end
  G.UnitAffectingCombat = function(u) if u == "player" then return W.combat end return U(u) and U(u).combat or false end
  G.UnitIsUnit = function(a, b)
    local base = a:match("^(.-)target$")
    return b == "player" and base and U(base) and U(base).targetsUs or false
  end
  -- Fenêtre de butin : W.loot = { { sources = {guid, qté, ...}, id = itemId | nil, money = bool } }
  G.GetNumLootItems = function() return #W.loot end
  G.GetLootSourceInfo = function(slot) return table.unpack(W.loot[slot].sources) end
  G.GetLootSlotType = function(slot) return W.loot[slot].money and 2 or 1 end
  G.GetLootSlotLink = function(slot) return W.loot[slot].id and itemLink(W.loot[slot].id) end
  G.Enum = { LootSlotType = { Item = 1, Money = 2 } }
  -- Projet : Forever par défaut (journal de combat bloqué)
  G.WOW_PROJECT_CAMELOT = 99
  G.WOW_PROJECT_ID = opts.notForever and 1 or 99
  G.CombatLogGetCurrentEventInfo = function() return table.unpack(W.cleu or {}) end

  local ns = {}
  local toc = assert(io.open(ADDON_DIR .. "GoldFarmTool.toc", "r"))
  for line in toc:lines() do
    line = line:gsub("%s+$", "")
    if line:match("%.lua$") and not line:match("^#") then
      local chunk = assert(loadfile(ADDON_DIR .. line))
      chunk("GoldFarmTool", ns)
    end
  end
  toc:close()
  ns.now = function() return W.t end
  -- Les tests écrits avant le prix net comptent le prix HV brut ; opts.cut remet la taxe de l'HV.
  W.defaultCut = ns.Prices.CUT
  ns.Prices.CUT = opts.cut or 0
  W.eventFrame = W.frames[1]
  W.eventFrame.scripts.OnEvent(W.eventFrame, "ADDON_LOADED", "GoldFarmTool")
  return ns
end

local function fire(event, ...) W.eventFrame.scripts.OnEvent(W.eventFrame, event, ...) end
local function wait(sec) W.t = W.t + sec end
local function tick() for _, t in ipairs(W.tickers) do t.fn() end end
local function flushAfters() local a = W.afters; W.afters = {}; for _, fn in ipairs(a) do fn() end end
local function lootMsg(id, qty)
  return qty and ("Vous recevez le butin : %sx%d."):format(itemLink(id), qty) or ("Vous recevez le butin : %s."):format(itemLink(id))
end
local function mobGUID(n) return ("Creature-0-5250-0-10-%d-0000%04d"):format(100 + n, n) end

--------------------------------------------------------------------------------
-- Mini framework
--------------------------------------------------------------------------------
local passed, failed = 0, 0
-- lua run_tests.lua 2/4 : seulement le 2e quart des tests (quatre en même temps : plus rapide). Un mot : ceux qui le contiennent.
local part, parts = (arg and arg[1] or ""):match("^(%d+)/(%d+)$")
local word, count = not part and arg and arg[1], 0
local function test(name, fn)
  count = count + 1
  if part and count % tonumber(parts) ~= tonumber(part) % tonumber(parts) or word and not name:find(word, 1, true) then return end
  local ok, err = pcall(fn)
  if ok then passed = passed + 1; print("ok   " .. name)
  else failed = failed + 1; print("FAIL " .. name .. "\n     " .. tostring(err)) end
end
local function eq(a, b, msg)
  if a ~= b then error((msg or "") .. " attendu " .. tostring(b) .. ", obtenu " .. tostring(a), 2) end
end
local function plain(x) return (x:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function chatHas(s)
  for _, m in ipairs(W.chat) do if m:find(s, 1, true) then return true end end
  return false
end

--------------------------------------------------------------------------------
-- Lecture des messages
--------------------------------------------------------------------------------
test("butin : message simple et multiple (français)", function()
  local ns = boot()
  W.items[2589] = { name = "Étoffe de lin" }
  local link, qty = ns.Parse.ParseLoot(lootMsg(2589))
  eq(ns.ItemIdFromLink(link), 2589); eq(qty, 1)
  link, qty = ns.Parse.ParseLoot(lootMsg(2589, 3))
  eq(ns.ItemIdFromLink(link), 2589); eq(qty, 3)
  eq(ns.Parse.ParseLoot("Bob reçoit le butin : " .. itemLink(2589) .. "."), nil, "butin d'un autre joueur")
  eq(ns.Parse.ParseLoot(SECRET), nil)
end)

test("argent : seul, en groupe, avec point final, valeurs secrètes", function()
  local ns = boot()
  eq(ns.Parse.ParseMoney("Vous ramassez 1 Or, 2 Argent, 3 Cuivre"), 10203)
  eq(ns.Parse.ParseMoney("Vous ramassez 45 Cuivre"), 45)
  eq(ns.Parse.ParseMoney("Votre part du butin : 7 Argent, 12 Cuivre"), 712)
  eq(ns.Parse.ParseMoney("Bob ramasse 3 Or"), 0)
  eq(ns.Parse.ParseMoney(SECRET), 0)
  ns = boot({ youLootMoney = "Vous avez ramassé %s." })
  eq(ns.Parse.ParseMoney("Vous avez ramassé 2 Argent, 5 Cuivre."), 205)
end)

test("expérience : nom du monstre (avec bonus de repos, format positionnel)", function()
  local ns = boot()
  eq(ns.Parse.ParseXPKill("Loup des bois meurt, vous gagnez 120 points d'expérience."), "Loup des bois")
  eq(ns.Parse.ParseXPKill("Loup des bois meurt, vous gagnez 240 points d'expérience (+120 exp. bonus de repos)."), "Loup des bois")
  eq(ns.Parse.ParseXPKill("Vous gagnez 500 points d'expérience."), nil)
  ns = boot({ xpFormat = "%1$s meurt, vous gagnez %2$d points d'expérience." })
  eq(ns.Parse.ParseXPKill("Ours meurt, vous gagnez 5 points d'expérience."), "Ours")
end)

test("formatage de l'argent et du temps", function()
  local ns = boot()
  local plain = function(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  eq(plain(ns.FormatMoney(10203)), "1po 2pa 3pc")
  eq(plain(ns.FormatMoney(45)), "45pc")
  eq(plain(ns.FormatMoney(1234567, true)), "123po")
  eq(plain(ns.FormatMoney(10203, true)), "1po 2pa")
  eq(plain(ns.FormatMoney(3000)), "30pa", "pas de « 0pc » inutile")
  eq(plain(ns.FormatMoney(0)), "0pc")
  eq(ns.FormatTime(3725), "01:02:05")
end)

--------------------------------------------------------------------------------
-- Chrono et statistiques
--------------------------------------------------------------------------------
test("le chrono démarre au premier butin, la pause ignore kills et butin", function()
  local ns = boot()
  W.items[2589] = { name = "Étoffe de lin", sell = 13 }
  eq(ns.Session.State(), "stopped")
  fire("CHAT_MSG_MONEY", "Vous ramassez 50 Cuivre")
  eq(ns.Session.State(), "running"); eq(ns.Session.Get().money, 50)
  wait(100); ns.Session.Pause()
  fire("CHAT_MSG_MONEY", "Vous ramassez 50 Cuivre")
  fire("CHAT_MSG_LOOT", lootMsg(2589, 2))
  fire("CHAT_MSG_COMBAT_XP_GAIN", "Loup meurt, vous gagnez 10 points d'expérience.")
  eq(ns.Session.Get().money, 50); eq(ns.Session.Get().kills, 0)
  wait(500); eq(ns.Session.Elapsed(), 100, "pas de temps compté en pause")
  ns.Session.Start(); wait(50); eq(ns.Session.Elapsed(), 150)
end)

test("sans démarrage auto, rien n'est compté avant « Démarrer »", function()
  local ns = boot()
  ns.db.autoStart = false
  fire("CHAT_MSG_MONEY", "Vous ramassez 50 Cuivre")
  eq(ns.Session.Get().money, 0)
  ns.Commands.Handle("start")
  fire("CHAT_MSG_MONEY", "Vous ramassez 50 Cuivre")
  eq(ns.Session.Get().money, 50)
end)

test("or par heure, kills par heure, projection, valeur par kill", function()
  local ns = boot()
  W.items[4306] = { name = "Étoffe de soie", sell = 150 }
  W.ah[4306] = 1000
  ns.Session.Start()
  fire("CHAT_MSG_MONEY", "Vous ramassez 5 Or")            -- 50000
  fire("CHAT_MSG_LOOT", lootMsg(4306, 20))                 -- 20 x 10pa = 20000
  for i = 1, 10 do fire("CHAT_MSG_COMBAT_XP_GAIN", "Pillard meurt, vous gagnez 10 points d'expérience.") wait(5) end
  W.t = W.t - 50 + 1800                                    -- 30 min en tout
  local st = ns.Session.Stats()
  eq(st.money, 50000); eq(st.items, 20000); eq(st.total, 70000)
  eq(math.floor(st.gph), 140000); eq(math.floor(st.rawGph), 100000)
  eq(math.floor(st.kph), 20); eq(st.perKill, 7000); eq(math.floor(st.projection), 140000)
end)

--------------------------------------------------------------------------------
-- Détection des kills
--------------------------------------------------------------------------------
test("kill vu par les barres de vie : compté une seule fois, fusionné avec l'XP", function()
  local ns = boot()
  W.combat = true
  W.units.nameplate1 = { guid = mobGUID(1), name = "Sanglier", threat = 3, combat = true }
  fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  W.units.nameplate1.dead = true
  fire("UNIT_HEALTH", "nameplate1")
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
  tick()
  fire("CHAT_MSG_COMBAT_XP_GAIN", "Sanglier meurt, vous gagnez 40 points d'expérience.")
  eq(ns.Session.Get().kills, 1)
  eq(ns.Session.Get().mobs.Sanglier.n, 1)
  -- XP d'abord, mort vue ensuite
  W.units.target = { guid = mobGUID(2), name = "Sanglier", combat = true, targetsUs = true }
  fire("PLAYER_TARGET_CHANGED")
  fire("CHAT_MSG_COMBAT_XP_GAIN", "Sanglier meurt, vous gagnez 40 points d'expérience.")
  W.units.target.dead = true; wait(1)
  fire("UNIT_HEALTH", "target")
  eq(ns.Session.Get().kills, 2)
  eq(ns.Kills.sources.unit, 1); eq(ns.Kills.sources.xp, 1)
end)

test("monstre tué par un autre joueur ou jamais engagé : pas compté", function()
  local ns = boot()
  W.combat = true
  W.units.nameplate1 = { guid = mobGUID(1), name = "Loup", threat = 1, combat = true }
  tick()
  W.units.nameplate1.dead = true; W.units.nameplate1.tapDenied = true
  tick()
  W.units.nameplate2 = { guid = mobGUID(2), name = "Loup", dead = true }
  tick()
  eq(ns.Session.Get().kills, 0)
end)

test("deux monstres de même nom tués ensemble : deux kills", function()
  local ns = boot()
  W.combat = true
  W.units.nameplate1 = { guid = mobGUID(1), name = "Loup", threat = 1, combat = true }
  W.units.nameplate2 = { guid = mobGUID(2), name = "Loup", threat = 1, combat = true }
  tick()
  W.units.nameplate1.dead = true; W.units.nameplate2.dead = true
  tick()
  fire("CHAT_MSG_COMBAT_XP_GAIN", "Loup meurt, vous gagnez 10 points d'expérience.")
  fire("CHAT_MSG_COMBAT_XP_GAIN", "Loup meurt, vous gagnez 10 points d'expérience.")
  eq(ns.Session.Get().kills, 2)
end)

test("valeurs secrètes (restrictions Blizzard) : aucune erreur, aucun faux kill", function()
  local ns = boot()
  W.combat = true
  W.units.target = { guid = SECRET, name = SECRET, dead = true, threat = 1 }
  tick(); fire("UNIT_HEALTH", "target")
  W.loot = { { sources = { SECRET, 1 }, id = nil, money = true } }
  fire("LOOT_OPENED")
  eq(ns.Session.Get().kills, 0)
end)

test("cadavre fouillé : compte le kill (une fois), même si on le dépèce ensuite", function()
  local ns = boot()
  W.items[2318] = { name = "Cuir léger", sell = 15 }
  W.units.mouseover = { guid = mobGUID(7), name = "Lion des montagnes", dead = true }
  W.loot = { { sources = { mobGUID(7), 1 }, id = 2318 }, { sources = { mobGUID(7), 1 }, money = true } }
  fire("LOOT_READY"); fire("LOOT_OPENED")
  fire("CHAT_MSG_LOOT", lootMsg(2318, 2))
  fire("CHAT_MSG_MONEY", "Vous ramassez 30 Cuivre")
  fire("LOOT_CLOSED")
  -- dépeçage du même cadavre
  W.loot = { { sources = { mobGUID(7), 1 }, id = 2318 } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(2318)); fire("LOOT_CLOSED")
  local s = ns.Session.Get()
  eq(s.kills, 1); eq(ns.Kills.sources.loot, 1)
  local m = s.mobs["Lion des montagnes"]
  eq(m.n, 1); eq(m.money, 30); eq(m.loot[2318], 3)
  eq(s.items[2318].qty, 3); eq(s.items[2318].times, 2)
end)

test("XP puis fouille du cadavre au nom inconnu : un seul kill, nom retrouvé", function()
  local ns = boot()
  fire("CHAT_MSG_COMBAT_XP_GAIN", "Kobold mineur meurt, vous gagnez 30 points d'expérience.")
  wait(20)
  W.loot = { { sources = { mobGUID(3), 1 }, money = true } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_MONEY", "Vous ramassez 12 Cuivre"); fire("LOOT_CLOSED")
  local s = ns.Session.Get()
  eq(s.kills, 1); eq(s.mobs["Kobold mineur"].money, 12)
end)

test("butin de zone : plusieurs cadavres, attribution par objet", function()
  local ns = boot()
  W.items[1] = { name = "Croc", sell = 5 }
  W.items[2] = { name = "Plume", sell = 7 }
  ns.Kills.names[mobGUID(1)] = "Loup"
  ns.Kills.names[mobGUID(2)] = "Harpie"
  W.loot = { { sources = { mobGUID(1), 1 }, id = 1 }, { sources = { mobGUID(2), 1 }, id = 2 } }
  fire("LOOT_OPENED"); fire("LOOT_CLOSED")
  wait(1)
  fire("CHAT_MSG_LOOT", lootMsg(1)); fire("CHAT_MSG_LOOT", lootMsg(2))
  local s = ns.Session.Get()
  eq(s.kills, 2); eq(s.mobs.Loup.loot[1], 1); eq(s.mobs.Harpie.loot[2], 1)
  wait(10); fire("CHAT_MSG_LOOT", lootMsg(1))
  eq(s.mobs.Loup.loot[1], 1, "trop tard : plus attribué")
  eq(s.items[1].qty, 2)
end)

test("journal de combat : bloqué sur Forever (aucun enregistrement)", function()
  local ns = boot({ forbidCLEU = true })
  eq(ns.Kills.combatLogActive, false)
  eq(W.eventFrame.events.COMBAT_LOG_EVENT_UNFILTERED, nil)
end)

test("journal de combat hors Forever : PARTY_KILL compte, refus d'enregistrement toléré", function()
  local ns = boot({ notForever = true })
  eq(ns.Kills.combatLogActive, true)
  W.cleu = { 0, "PARTY_KILL", false, "Player-1", "Moi", 0x511, 0, mobGUID(9), "Gnoll", 0xa48 }
  fire("COMBAT_LOG_EVENT_UNFILTERED")
  fire("COMBAT_LOG_EVENT_UNFILTERED")
  eq(ns.Session.Get().kills, 1); eq(ns.Session.Get().mobs.Gnoll.n, 1)
  W.cleu = { 0, "UNIT_DIED", false, nil, nil, 0, 0, mobGUID(10), "Gnoll", 0xa48 }
  fire("COMBAT_LOG_EVENT_UNFILTERED")
  eq(ns.Session.Get().kills, 1, "mort d'un monstre jamais touché")
  W.cleu = { 0, "SWING_DAMAGE", false, "Pet-1", "Familier", 0x1111, 0, mobGUID(11), "Gnoll", 0xa48 }
  fire("COMBAT_LOG_EVENT_UNFILTERED")
  W.cleu = { 0, "UNIT_DIED", false, nil, nil, 0, 0, mobGUID(11), "Gnoll", 0xa48 }
  fire("COMBAT_LOG_EVENT_UNFILTERED")
  eq(ns.Session.Get().kills, 2)
  W.cleu = { 0, SECRET, false, SECRET, SECRET, SECRET, 0, SECRET, SECRET, 0 }
  fire("COMBAT_LOG_EVENT_UNFILTERED")
  ns = boot({ notForever = true, forbidCLEU = true })
  eq(ns.Kills.combatLogActive, false)
end)

--------------------------------------------------------------------------------
-- Prix
--------------------------------------------------------------------------------
test("prix : HV si plus cher que le vendeur, sinon vendeur ; gris et liés = vendeur", function()
  local ns = boot()
  W.items[10] = { name = "Soie", sell = 150 }; W.ah[10] = 1000
  W.items[11] = { name = "Bracelet gris", sell = 300, quality = 0 }; W.ah[11] = 5000
  W.items[12] = { name = "Bottes liées", sell = 800, bind = 1 }; W.ah[12] = 9000
  W.items[13] = { name = "Bouts", sell = 500 }; W.ah[13] = 100
  W.items[14] = { name = "Objet de quête", sell = 0 }
  ns.Session.Start()
  for _, id in ipairs({ 10, 11, 12, 13, 14 }) do fire("CHAT_MSG_LOOT", lootMsg(id)) end
  local items = ns.Session.Get().items
  local function v(id) return (ns.Prices.UnitValue(items[id])) end
  eq(v(10), 1000); eq(v(11), 300); eq(v(12), 800); eq(v(13), 500); eq(v(14), 0)
  eq(ns.Session.ItemList()[1].entry.id, 10, "objet le plus rentable en tête")
  ns.Commands.Handle("prix vendeur"); eq(v(10), 150)
  eq(ns.Session.ItemList()[1].entry.id, 12)
  ns.Commands.Handle("prix hv"); eq(v(13), 100); eq(v(14), 0)
end)

test("sans Auctionator : prix vendeur", function()
  local ns = boot({ noAuctionator = true })
  W.items[10] = { name = "Soie", sell = 150 }
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(10, 4))
  eq(ns.Session.Stats().items, 600)
  assert(ns.Prices.ModeText():find("vendeur"))
end)

test("prix inconnu au ramassage (objet pas en cache) : récupéré plus tard", function()
  local ns = boot()
  ns.Session.Start()
  W.items[20] = nil
  fire("CHAT_MSG_LOOT", "Vous recevez le butin : |cffffffff|Hitem:20::|h[Rubis]|h|r.")
  eq(ns.Session.Stats().items, 0)
  W.items[20] = { name = "Rubis", sell = 2500 }
  for _ = 1, 30 do tick() end
  eq(ns.Session.Stats().items, 2500)
end)

--------------------------------------------------------------------------------
-- Historique, sauvegarde, alertes
--------------------------------------------------------------------------------
test("reset : la session part dans l'historique, record sur les runs de 10 min et plus", function()
  local ns = boot()
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 10 Or"); wait(3600)
  ns.Commands.Handle("reset")
  eq(#ns.char.history, 1); eq(ns.char.history[1].total, 100000); eq(math.floor(ns.char.history[1].gph), 100000)
  eq(ns.char.history[1].zone, "Les Maleterres")
  eq(ns.Session.State(), "stopped")
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 5 Or"); wait(60)
  ns.Session.Reset()
  eq(#ns.char.history, 2)
  eq(ns.Session.Best().total, 100000, "le run d'1 min ne compte pas pour le record")
  ns.Session.Reset()
  eq(#ns.char.history, 2, "session vide : pas enregistrée")
  ns.Commands.Handle("historique")
  assert(chatHas("record"))
end)

test("SavedVariables : réglages par défaut, session et historique survivent au /reload", function()
  local ns = boot()
  eq(GPHDB.priceMode, "auto"); eq(GPHDB.goalMinutes, 60)
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 3 Or"); wait(600)
  fire("PLAYER_LOGOUT")
  local db, charDB = GPHDB, GPHCharDB
  eq(charDB.session.running, false); eq(charDB.session.resumeOnLogin, true)
  -- 2 heures hors ligne : pas comptées
  W.t = W.t + 7200
  local t0 = W.t
  ns = boot({ db = db, charDB = charDB, t = t0 })
  eq(ns.Session.State(), "running")
  eq(ns.Session.Elapsed(), 600); eq(ns.Session.Get().money, 30000)
end)

test("alerte sacs presque pleins : une fois, réarmée après avoir vidé", function()
  local ns = boot()
  W.free = { 2, 0, 0, 0, 0 }
  fire("BAG_UPDATE_DELAYED"); fire("BAG_UPDATE_DELAYED")
  eq(W.sounds, 1); assert(chatHas("place(s)"))
  W.free = { 10, 0, 0, 0, 0 }; fire("BAG_UPDATE_DELAYED")
  W.free = { 0, 0, 0, 0, 0 }; fire("BAG_UPDATE_DELAYED")
  eq(W.sounds, 2); assert(chatHas("PLEINS"))
end)

test("alerte fin de run (objectif 60 min) une seule fois", function()
  local ns = boot()
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or")
  wait(3599); tick(); eq(W.sounds, 0)
  wait(2); tick(); tick(); eq(W.sounds, 1)
  assert(chatHas("run de 60 min"))
  ns.Commands.Handle("objectif 30"); eq(ns.db.goalMinutes, 30); ns.UI.Refresh(); eq(ns.UI.tiles[4].label.text, "En 30 min")
end)

--------------------------------------------------------------------------------
-- Fenêtre et commandes
--------------------------------------------------------------------------------
test("fenêtre : tous les onglets s'affichent, boutons et commandes sans erreur", function()
  local ns = boot()
  W.items[10] = { name = "Soie", sell = 150 }
  W.combat = true
  W.units.target = { guid = mobGUID(1), name = "Bandit", threat = 1, combat = true }
  tick(); W.units.target.dead = true; tick()
  fire("CHAT_MSG_LOOT", lootMsg(10, 3)); fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or, 5 Cuivre")
  wait(120); flushAfters()
  local UI = ns.UI
  assert(UI.frame and UI.frame:IsShown())
  assert(UI.timer.text == "00:02:00", tostring(UI.timer.text))
  eq(UI.tiles[4].label.text, "Kills"); assert(plain(UI.tiles[4].value.text):find("^1 · 30 / h"), UI.tiles[4].value.text)
  eq(plain(UI.bottomScroll.rows[2].left.text), "1× Bandit"); eq(plain(UI.lootScroll.rows[1].left.text), "3× Soie")
  eq(plain(UI.totalCard.value.text), "1po 4pa"); eq(plain(UI.gphCard.value.text), "31po 36pa")
  UI.lootScroll.rows[1].scripts.OnEnter(UI.lootScroll.rows[1]); UI.lootScroll.rows[1].scripts.OnClick(UI.lootScroll.rows[1])
  UI.tabs.history.scripts.OnClick(); assert(UI.histScroll.text.text:find("Aucune session"))
  UI.startBtn.scripts.OnClick(); eq(ns.Session.State(), "paused"); UI.Refresh(); eq(UI.startBtn.text, "Démarrer")
  UI.resetBtn.scripts.OnClick(); eq(#ns.char.history, 1)
  UI.tabs.history.scripts.OnClick(); eq(UI.histRows[1].left.text, "Les Maleterres"); eq(UI.histRows[1].sign.text, "–")
  UI.frame.scripts.OnDragStart(UI.frame); UI.frame.scripts.OnDragStop(UI.frame)
  eq(ns.db.point[1], "TOPLEFT")
  for _, c in ipairs({ "", "", "stats", "pause", "start", "auto", "auto", "son", "son", "lock", "lock",
                       "echelle 1.2", "sacs 4", "prix auto", "journal", "debug", "aide", "historique" }) do
    SlashCmdList.GOLDFARMTOOL(c)
  end
  eq(ns.db.bagAlert, 4); eq(ns.db.scale, 1.2)
  eq(SLASH_GOLDFARMTOOL1, "/gft"); eq(SLASH_GOLDFARMTOOL2, "/goldfarm")
end)

test("« objets ramassés » : cache / affiche la liste, la fenêtre change de taille, sauvegardé", function()
  local ns = boot()
  local UI = ns.UI
  eq(UI.lootCheck.sign.text, "–"); eq(UI.lootScroll.shown, true)
  local before = UI.bottomScroll.height
  UI.lootCheck.scripts.OnClick(UI.lootCheck); eq(UI.lootCheck.sign.text, "+")
  eq(ns.db.showLoot, false); eq(UI.lootScroll.shown, false)
  assert(UI.bottomScroll.height > before, "la liste du bas prend la place libérée")
  local db = GPHDB
  ns = boot({ db = db })
  eq(ns.UI.lootCheck.sign.text, "+"); eq(ns.UI.lootScroll.shown, false)
  ns.Commands.Handle("butin")
  eq(ns.db.showLoot, true); eq(ns.UI.lootScroll.shown, true)
end)

test("lignes Net HDV et Vente PNJ, détail HV / PNJ par objet", function()
  local ns = boot()
  W.items[10] = { name = "Soie", sell = 150 }; W.ah[10] = 1000           -- HV possible
  W.items[11] = { name = "Bracelet gris", sell = 300, quality = 0 }      -- gris
  W.items[12] = { name = "Bottes liées", sell = 800, bind = 1 }; W.ah[12] = 9000
  W.items[13] = { name = "Gemme sans prix", sell = 50 }                  -- pas de prix HV
  ns.Session.Start()
  fire("CHAT_MSG_LOOT", lootMsg(10, 3)); fire("CHAT_MSG_LOOT", lootMsg(11))
  fire("CHAT_MSG_LOOT", lootMsg(12)); fire("CHAT_MSG_LOOT", lootMsg(13, 2))
  wait(3600)
  local st = ns.Session.Stats()
  eq(st.ahSale, 3000, "seule la soie part à l'HV")
  eq(st.vendorSale, 450 + 300 + 800 + 100)
  eq(st.ahBound, 2); eq(st.ahMissing, 1)
  eq(math.floor(st.vendorGph), 1650)
  eq(st.items, 3000 + 300 + 800 + 100, "total estimé = meilleur prix de chaque objet")
  ns.UI.Refresh()
  local t = ns.UI.tiles
  eq(t[2].label.text, "Net HDV"); eq(plain(t[2].value.text), "30pa")
  eq(t[3].label.text, "Vente PNJ"); eq(plain(t[3].value.text), "16pa 50pc")
  local loot = {}
  for _, r in ipairs(ns.UI.LootRows()) do loot[plain(r.left)] = plain(r.middle) .. " " .. plain(r.right) end
  eq(loot["3× Soie"], "30pa 4pa 50pc"); eq(loot["1× Bottes liées"], "- 8pa")
end)

--------------------------------------------------------------------------------
-- Métiers de récolte
--------------------------------------------------------------------------------
local BOBBER = "GameObject-0-5250-0-10-35591-0000000001"
local function fishCatch(itemId, qty)
  W.fishing = true
  W.loot = { { sources = { BOBBER, 1 }, id = itemId } }
  fire("LOOT_READY"); fire("LOOT_OPENED")
  fire("CHAT_MSG_LOOT", lootMsg(itemId, qty))
  fire("LOOT_CLOSED")
  W.fishing = false
  wait(20)
end

test("pêche : prises comptées (une par fenêtre), aucun kill, poissons attribués à la pêche", function()
  local ns = boot()
  W.items[13758] = { name = "Rougeoyant cru", sell = 4 }; W.ah[13758] = 60
  W.items[13760] = { name = "Saumon-soleil cru", sell = 4 }
  for _ = 1, 8 do fishCatch(13758) end
  fishCatch(13760, 2)
  local s = ns.Session.Get()
  eq(s.cats.fishing.n, 9, "9 prises"); eq(s.kills, 0)
  eq(s.cats.fishing.loot[13758], 8); eq(s.cats.fishing.loot[13760], 2)
  local cats = ns.Session.CatList()
  eq(cats[1].key, "fishing"); eq(cats[1].total, 8 * 60 + 2 * 4)
  local a = ns.UI.ActivityTile(); eq(a[1], "Prises"); assert(a[2]:find("^9"), a[2])
end)

test("malle cerclée de mithril pêchée puis ouverte : contenu compté, malle pas comptée deux fois", function()
  local ns = boot()
  local TRUNK = 13875
  W.items[TRUNK] = { name = "Malle cerclée de mithril", sell = 0 }; W.ah[TRUNK] = 5000
  W.items[7910] = { name = "Saphir étoilé", sell = 1000 }; W.ah[7910] = 30000
  fishCatch(TRUNK); fishCatch(TRUNK)
  eq(ns.Session.Stats().items, 10000, "2 malles non ouvertes valent leur prix HV")
  -- clic droit sur la malle dans les sacs, puis fenêtre de butin de la malle
  W.bags[0] = { [3] = TRUNK }
  C_Container.UseContainerItem(0, 3)
  W.loot = { { sources = { "Item-5250-0-400000000ABCDEF", 1 }, id = 7910 },
             { sources = { "Item-5250-0-400000000ABCDEF", 1 }, money = true } }
  fire("LOOT_OPENED")
  fire("CHAT_MSG_LOOT", lootMsg(7910)); fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or, 50 Argent")
  fire("LOOT_CLOSED")
  local s = ns.Session.Get()
  eq(s.items[TRUNK].opened, 1); eq(s.kills, 0)
  eq(s.cats.container.n, 1)
  local box = s.containers["Malle cerclée de mithril"]
  eq(box.n, 1); eq(box.money, 15000); eq(box.loot[7910], 1)
  local st = ns.Session.Stats()
  eq(st.items, 5000 + 30000, "1 malle restante + le saphir")
  eq(st.money, 15000)
  local txt = ""
  for _, r in ipairs(ns.UI.SourceRows()) do txt = txt .. plain(r.left) .. "\n" end
  assert(txt:find("Malles ouvertes", 1, true) and txt:find("1× Malle cerclée de mithril", 1, true), txt)
  assert(txt:find("Pêche", 1, true), txt)
end)

test("désenchantement : l'objet détruit sort du butin, ses éclats le remplacent (pas de double comptage)", function()
  local ns = boot()
  local GRIP, SHARD, OLD = 9512, 11178, 1234
  W.items[GRIP] = { name = "Poigne de Jumanza", sell = 1, class = 4 }; W.ah[GRIP] = 4800
  W.items[SHARD] = { name = "Gros éclat irradiant", sell = 1 }; W.ah[SHARD] = 18900
  W.items[OLD] = { name = "Épée rouillée", sell = 1 }; W.ah[OLD] = 500
  W.loot = { { sources = { mobGUID(7), 1 }, id = GRIP } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(GRIP)); fire("LOOT_CLOSED"); wait(10)
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(GRIP)); fire("LOOT_CLOSED"); wait(10)
  eq(ns.Session.Stats().items, 2 * 4800, "2 poignes ramassées")
  -- 1er : sort lancé sur l'objet (le jeu donne son nom), fenêtre de butin de l'objet
  W.bags[0] = { [1] = GRIP }
  C_Container.UseContainerItem(0, 1)
  fire("UNIT_SPELLCAST_SENT", "player", "Poigne de Jumanza", "Cast-1", 13262); wait(3)
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 13262)
  W.loot = { { sources = { "Item-5250-0-400000000ABCDEF", 1 }, id = SHARD } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(SHARD)); fire("LOOT_CLOSED")
  local s = ns.Session.Get()
  eq(s.items[GRIP].opened, 1); eq(s.cats.disenchant.n, 1); eq(s.cats.container, nil, "pas une malle")
  eq(ns.Session.Stats().items, 4800 + 18900, "1 poigne + 1 éclat")
  eq(s.destroyed["Poigne de Jumanza"].loot[SHARD], 1)
  -- 2e : sans nom de cible ni fenêtre de butin (butin direct) : l'objet cliqué suffit
  wait(10); C_Container.UseContainerItem(0, 1)
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 13262); wait(1)
  fire("CHAT_MSG_LOOT", lootMsg(SHARD))
  eq(s.items[GRIP].opened, 2); eq(s.cats.disenchant.n, 2)
  eq(ns.Session.Stats().items, 2 * 18900, "plus de poignes, 2 éclats")
  local loot, src = "", ""
  for _, r in ipairs(ns.UI.LootRows()) do loot = loot .. plain(r.left) .. "\n" end
  for _, r in ipairs(ns.UI.SourceRows()) do src = src .. plain(r.left) .. "\n" end
  assert(not loot:find("Jumanza", 1, true) and loot:find("2× Gros éclat irradiant", 1, true), loot)
  assert(src:find("Désenchantement", 1, true) and src:find("2× Poigne de Jumanza", 1, true), src)
  local dun = ""
  for _, r in ipairs(ns.UI.DisenchantRows(ns.UI.LootRows(true))) do dun = dun .. plain(r.left) .. "\n" end
  assert(dun:find("Gros éclat irradiant\nDésenchantement\n2× Poigne de Jumanza", 1, true), "onglet Donjon : " .. dun)
  -- 3e : objet qui n'a pas été ramassé pendant la session : ses éclats ne comptent pas
  wait(10)
  fire("UNIT_SPELLCAST_SENT", "player", "Épée rouillée", "Cast-3", 13262)
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 13262)
  W.loot = { { sources = { "Item-5250-0-400000000ABCDEF", 1 }, id = SHARD } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(SHARD)); fire("LOOT_CLOSED")
  eq(s.items[SHARD].qty, 2, "éclat d'un objet hors session ignoré"); eq(s.cats.disenchant.n, 2)
  -- butin normal juste après : compté normalement
  wait(10); W.loot = { { sources = { mobGUID(8), 1 }, id = OLD } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(OLD)); fire("LOOT_CLOSED")
  eq(s.items[OLD].qty, 1); eq(s.cats.mobs.loot[OLD], 1)
end)

test("désenchantement pas reconnu par le sort : arme ou armure « ouverte » = désenchantée, anciennes sessions corrigées", function()
  local GRIP, SHARD, TRUNK = 18083, 11178, 13875
  local function items()
    return { [GRIP] = { name = "Poignes de Jumanza", sell = 4898, class = 4 },
             [SHARD] = { name = "Gros éclat irradiant", sell = 1 },
             [TRUNK] = { name = "Malle cerclée de mithril", sell = 0, class = 15 } }
  end
  -- session sauvegardée par la 1.1.0 : poignes rangées dans les malles ouvertes
  local old = { run = { created = 1, elapsed = 600, running = false, money = 0, kills = 3, mobs = {},
    items = { [GRIP] = { id = GRIP, name = "Poignes de Jumanza", link = "x", qty = 2, times = 2, opened = 2 },
              [SHARD] = { id = SHARD, name = "Gros éclat irradiant", link = "x", qty = 2, times = 2 },
              [TRUNK] = { id = TRUNK, name = "Malle cerclée de mithril", link = "x", qty = 1, times = 1, opened = 1 } },
    containers = { ["Poignes de Jumanza"] = { n = 2, money = 0, loot = { [SHARD] = 2 } },
                   ["Malle cerclée de mithril"] = { n = 1, money = 500, loot = {} } },
    cats = { container = { n = 3, money = 500, loot = { [SHARD] = 2 } } } }, history = {} }
  local ns = boot({ charDB = old, items = items(), ah = { [SHARD] = 18999 } })
  local s = ns.Session.In("dungeon", ns.Session.Get)
  eq(s.destroyed["Poignes de Jumanza"].n, 2); eq(s.destroyed["Poignes de Jumanza"].loot[SHARD], 2)
  eq(s.containers["Poignes de Jumanza"], nil); eq(s.containers["Malle cerclée de mithril"].n, 1, "vraie malle gardée")
  eq(s.cats.disenchant.n, 2); eq(s.cats.container.n, 1); eq(s.cats.container.loot[SHARD], nil)
  -- nouveau désenchantement sans sort reconnu : objet cliqué + fenêtre de butin de l'objet
  ns = boot({ items = items(), ah = { [SHARD] = 18999 } })
  W.loot = { { sources = { mobGUID(7), 1 }, id = GRIP } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(GRIP)); fire("LOOT_CLOSED"); wait(10)
  W.bags[0] = { [1] = GRIP }; C_Container.UseContainerItem(0, 1)
  W.loot = { { sources = { "Item-5250-0-400000000ABCDEF", 1 }, id = SHARD } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(SHARD)); fire("LOOT_CLOSED")
  s = ns.Session.Get()
  eq(s.items[GRIP].opened, 1); eq(s.cats.disenchant.n, 1); eq(s.cats.container, nil)
  eq(s.destroyed["Poignes de Jumanza"].loot[SHARD], 1)
end)

test("herboristerie et minage (sort reconnu par numéro ou par nom), objets au sol", function()
  local ns = boot()
  W.items[3820] = { name = "Étouffante", sell = 10 }
  W.items[2772] = { name = "Minerai de fer", sell = 150 }
  W.items[5] = { name = "Bijou", sell = 99 }
  local HERB = "GameObject-0-5250-0-10-1617-0000000001"
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2366)
  W.loot = { { sources = { HERB, 1 }, id = 3820 } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(3820, 2)); fire("LOOT_CLOSED"); wait(10)
  W.spellNames[999999] = "Minage"   -- rang inconnu : reconnu par son nom
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 999999)
  W.loot = { { sources = { "GameObject-0-5250-0-10-1735-0000000002", 1 }, id = 2772 } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(2772, 3)); fire("LOOT_CLOSED"); wait(10)
  fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3", 2366) -- sort d'un autre joueur : ignoré
  W.loot = { { sources = { "GameObject-0-5250-0-10-2843-0000000003", 1 }, id = 5 } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(5)); fire("LOOT_CLOSED")
  local c = ns.Session.Get().cats
  eq(c.herb.n, 1); eq(c.herb.loot[3820], 2)
  eq(c.mining.n, 1); eq(c.mining.loot[2772], 3)
  eq(c.chest.n, 1); eq(c.chest.loot[5], 1)
end)

test("dépeçage : pas de kill en plus (même sur un monstre tué par un autre)", function()
  local ns = boot()
  W.items[2318] = { name = "Cuir léger", sell = 15 }
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 8613)
  W.loot = { { sources = { mobGUID(40), 1 }, id = 2318 } }
  fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(2318, 2)); fire("LOOT_CLOSED")
  local s = ns.Session.Get()
  eq(s.kills, 0); eq(s.cats.skinning.n, 1); eq(s.cats.skinning.loot[2318], 2)
  eq(next(s.mobs), nil)
end)

test("ancienne session sauvegardée (sans activités) : relue sans erreur", function()
  local old = { session = { created = 1, elapsed = 50, running = false, money = 10, kills = 1,
    mobs = { Loup = { n = 1, money = 10, loot = {} } }, items = {} }, history = {} }
  local ns = boot({ charDB = old })
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 5 Cuivre")
  eq(ns.Session.Get().cats.other.money, 5)
  ns.UI.SetSize("normal"); ns.db.tab = "sources"; ns.UI.Refresh()
end)

test("fenêtre : redimensionnée en tirant ses bords, compacte si très basse, taille sauvegardée", function()
  local ns = boot()
  local UI = ns.UI
  local f = UI.frame
  eq(f.width, 340); eq(f.height, 560)
  for _, pt in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    assert(UI.edges[pt], "bord " .. pt)
  end
  -- glisser = appuyer sur un bord, bouger la souris (OnUpdate), relâcher
  local function drag(edge, dx, dy)
    local e = UI.edges[edge]
    W.cursor = { 500, 500 }
    e.scripts.OnMouseDown(e, "LeftButton")
    if f.scripts.OnUpdate then f.scripts.OnUpdate(f) end
    W.cursor = { 500 + dx, 500 + dy }
    if f.scripts.OnUpdate then f.scripts.OnUpdate(f) end
    e.scripts.OnMouseUp(e)
  end
  -- simple clic sur le coin : la fenêtre ne bouge pas d'un pixel (bug « s'agrandit d'un coup »)
  local e = UI.edges.BOTTOMRIGHT
  e.scripts.OnEnter(e); e.scripts.OnLeave(e)
  drag("BOTTOMRIGHT", 0, 0)
  eq(f.width, 340); eq(f.height, 560); eq(f.left, 100); eq(f.top, 700)
  eq(f.scripts.OnUpdate, nil, "plus de suivi après relâchement")
  -- coin bas droit vers le haut-gauche : RÉDUIT, le coin haut-gauche reste en place
  drag("BOTTOMRIGHT", -40, 100)
  eq(f.width, 300); eq(f.height, 460); eq(f.left, 100); eq(f.top, 700)
  eq(ns.db.width, 300); eq(ns.db.height, 460)
  -- bord du bas vers le bas : agrandit
  drag("BOTTOM", 0, -340)
  eq(f.height, 800); eq(f.width, 300)
  assert(UI.bottomScroll.height > 200, "la liste du bas grandit")
  -- coin bas droit : plus large
  drag("BOTTOMRIGHT", 200, 0)
  eq(ns.db.width, 500); eq(UI.stats.width, 476); eq(#UI.tiles, 5)
  -- bord gauche : le bord droit reste fixe
  drag("LEFT", 50, 0)
  eq(f.width, 450); eq(f.left, 150)
  -- bord du haut vers le bas : le bas reste fixe
  drag("TOP", 0, -100)
  eq(f.height, 700); eq(f.top, 600)
  -- limites : jamais plus petit que le minimum
  drag("BOTTOMRIGHT", -1000, 1000)
  eq(f.width, UI.MIN_W); eq(f.height, UI.MIN_H)
  drag("BOTTOMRIGHT", 200, 0)
  eq(UI.stats.shown, false); eq(UI.lootScroll.shown, false); eq(UI.mini.shown, true)
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 2 Or"); wait(60); UI.Refresh()
  assert(UI.mini.text:find("/ h", 1, true), UI.mini.text)
  -- verrouillé : on ne peut plus tirer
  ns.db.locked = true; local w0 = f.width; drag("BOTTOMRIGHT", 100, -100); eq(f.width, w0); ns.db.locked = false
  -- taille gardée après /reload ; ancien réglage « taille » converti
  local db = GPHDB
  ns = boot({ db = db })
  eq(ns.UI.frame.width, 500); eq(ns.UI.frame.height, 80)
  ns.Commands.Handle("normal"); eq(ns.UI.frame.height, 560); eq(ns.UI.stats.shown, true)
  ns.UI.tabs.sources.scripts.OnClick()
  assert(ns.UI.bottomScroll.text.text:find("Aucune récolte"), ns.UI.bottomScroll.text.text)
  ns = boot({ db = { size = "grand" } })
  eq(ns.UI.frame.width, 470); eq(ns.db.size, nil)
end)

test("fenêtre réduite à n'importe quelle hauteur : rien ne dépasse, les blocs disparaissent dans l'ordre", function()
  local ns = boot()
  local UI, f = ns.UI, ns.UI.frame
  ns.Session.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 2 Or"); wait(60); UI.Refresh()
  local seen = {}
  for _, showLoot in ipairs({ true, false }) do
    UI.SetShowLoot(showLoot)
    for h = 80, 900, 5 do
      f:SetSize(340, h); UI.Refresh()
      assert(UI.used <= h - 6, ("hauteur %d : contenu jusqu'à %d"):format(h, UI.used))
      seen[UI.mode] = true
      local tabsShown = UI.tabs.mobs.shown
      eq(tabsShown, UI.bottomScroll.shown, "onglets et liste ensemble")
      if UI.mode == "compact" then eq(UI.stats.shown, false); eq(UI.mini.shown, true) end
      if UI.mode == "stats" then eq(UI.lootCheck.shown, false); eq(tabsShown, false) end
      if UI.mode == "full" then
        eq(tabsShown, true); eq(UI.lootCheck.shown, true); eq(UI.lootScroll.shown, showLoot)
      end
    end
  end
  for _, m in ipairs({ "compact", "stats", "loot", "tabs", "full" }) do assert(seen[m], "mode jamais vu : " .. m) end
  -- l'écran de la capture : ~330 px de haut, case cochée -> case + liste du butin, pas d'onglets qui dépassent
  UI.SetShowLoot(true); f:SetSize(340, 300); UI.Refresh()
  eq(UI.mode, "loot"); eq(UI.tabs.mobs.shown, false)
end)

test("fond : ardoise sombre sans bordure, opacité réglable (curseur, boutons, commande), sauvegardée", function()
  local ns = boot()
  local UI = ns.UI
  eq(UI.bg.color[4], 0.75, "opacité par défaut")
  local sky = ns.Theme.Scene("modern").sky; assert(sky[1][3] > sky[2][3] and sky[1][3] < 0.35, "ardoise, plus claire en haut, mais sombre")
  -- clic droit sur la fenêtre : options
  UI.frame.scripts.OnMouseUp(UI.frame, "RightButton")
  assert(UI.options and UI.options.shown, "options ouvertes")
  UI.slider:SetValue(40); eq(ns.db.bgAlpha, 0.4); eq(UI.bg.color[4], 0.4)
  eq(UI.sliderValue.text, "40 %")
  UI.optClear.scripts.OnClick(); eq(UI.bg.color[4], 0); eq(UI.slider.value, 0)
  UI.optBlack.scripts.OnClick(); eq(UI.bg.color[4], 1); eq(UI.slider.value, 100)
  UI.gear.scripts.OnClick(); eq(UI.options.shown, false)
  ns.Commands.Handle("fond 30"); eq(ns.db.bgAlpha, 0.3)
  ns.Commands.Handle("fond transparent"); eq(ns.db.bgAlpha, 0)
  ns.Commands.Handle("fond noir"); eq(ns.db.bgAlpha, 1)
  ns.Commands.Handle("fond 250"); eq(ns.db.bgAlpha, 1, "borné à 100 %")
  ns.Commands.Handle("options"); eq(UI.options.shown, true)
  ns.Commands.Handle("fond 20")
  local db = GPHDB
  ns = boot({ db = db })
  eq(ns.UI.bg.color[4], 0.2)
end)

test("onglets plats : partagent la largeur, ne dépassent jamais, l'actif est souligné", function()
  local ns = boot()
  local UI, f = ns.UI, ns.UI.frame
  for w = UI.MIN_W, UI.MAX_W, 10 do
    f:SetSize(w, 600); UI.Refresh()
    assert(UI.tabsRight <= w - 10, ("largeur %d : onglets jusqu'à %d"):format(w, UI.tabsRight))
    assert(UI.tabs.mobs.width >= 66, "onglet trop étroit") -- 4 onglets ; le plus long mot fait 62 pixels
  end
  UI.tabs.sources.scripts.OnClick()
  eq(UI.tabs.sources.active, true); eq(UI.tabs.mobs.active, false); eq(UI.tabs.history.active, false)
  eq(UI.tabs.sources.pill.shown, true); eq(UI.tabs.mobs.pill.shown, false) -- Moderne : pastille
  UI.SetTheme("holo"); eq(UI.tabs.sources.pill.shown, false)
  eq(UI.tabs.sources.line.shown, true); eq(UI.tabs.mobs.line.shown, false) -- Obsidienne : trait
end)

-- Historique réel du joueur (06/12/2026), réduit aux champs utiles
local function realHistory()
  return { history = {
    { zone = "Azshara", date = 1796521493, duration = 5309, total = 2524674, gph = 1711965.8, kills = 2,
      counts = { fishing = 80, mobs = 2, container = 28 }, topItem = "[Recette]" },
    { zone = "Orgrimmar", date = 1796520075, duration = 105, total = 92635, gph = 3176057.1, kills = 0 },
    { zone = "Gangrebois (Felwood)", date = 1796514865, duration = 3605, total = 2100868, gph = 2097954.2, kills = 37 },
    { zone = "Azshara", date = 1796511583, duration = 3251, total = 168907, gph = 187039.4, kills = 0, counts = {} },
  } }
end

test("historique par zone : regroupé, trié par or / heure, zones trop courtes à la fin", function()
  local ns = boot({ charDB = realHistory() })
  local z = ns.Session.ZoneList()
  eq(#z, 3)
  eq(z[1].name, "Gangrebois (Felwood)"); eq(z[2].name, "Azshara"); eq(z[3].name, "Orgrimmar")
  eq(#z[2].sessions, 2); eq(math.floor(z[2].gph), math.floor((2524674 + 168907) * 3600 / (5309 + 3251)))
  eq(z[2].best.total, 2524674); eq(z[3].reliable, false); eq(z[3].best, nil)
end)

test("historique : cliquer une zone déplie ses sessions, recliquer replie, choix sauvegardé", function()
  local ns = boot({ charDB = realHistory() })
  local UI = ns.UI
  local function shown()
    local out = {}
    for _, r in ipairs(UI.histRows) do if r.shown then out[#out + 1] = r end end
    return out
  end
  local function click(name)
    for _, r in ipairs(shown()) do
      if r.data.kind == "zone" and r.data.zone.name == name then r.scripts.OnClick(r); return end
    end
    error("zone absente : " .. name)
  end
  W.zone = "Azshara"
  UI.tabs.history.scripts.OnClick()
  eq(UI.histScroll.shown, true); eq(UI.bottomScroll.shown, false); eq(UI.lootScroll.shown, false)
  eq(#shown(), 5, "3 zones + 2 sessions de la zone où je suis")
  eq(shown()[2].data.open, true); eq(shown()[3].middle.text, "1 h 28"); eq(shown()[4].middle.text, "54 min")
  click("Orgrimmar"); eq(#shown(), 4); eq(shown()[3].data.open, true); eq(shown()[4].middle.text, "1 min")
  click("Orgrimmar"); eq(#shown(), 3, "tout replié")
  UI.onTick(); eq(#shown(), 3, "reste replié")
  click("Gangrebois (Felwood)")
  for _, r in ipairs(shown()) do r.scripts.OnEnter(r); r.scripts.OnLeave(r) end
  shown()[2].scripts.OnClick(shown()[2]); eq(#shown(), 4, "cliquer une session ne replie rien")
  ns = boot({ db = GPHDB, charDB = GPHCharDB }); UI = ns.UI
  eq(UI.histScroll.shown, true); eq(shown()[1].data.open, true); eq(#shown(), 4)
  UI.tabs.mobs.scripts.OnClick()
  eq(UI.histScroll.shown, false); eq(UI.bottomScroll.shown, true); eq(UI.lootScroll.shown, true)
end)

test("historique : la croix supprime une zone ou une session, seulement après confirmation", function()
  local ns = boot({ charDB = realHistory() })
  local UI = ns.UI
  W.zone = "Azshara"; UI.tabs.history.scripts.OnClick()
  local function cross(kind, name)
    for _, r in ipairs(UI.histRows) do
      if r.shown and r.data.kind == kind and (kind == "session" or r.data.zone.name == name) then
        r.del.scripts.OnEnter(r.del); r.del.scripts.OnClick(r.del); r.del.scripts.OnLeave(r.del); return
      end
    end
    error("ligne absente")
  end
  local accept, asked = _G.StaticPopup_Show, nil
  _G.StaticPopup_Show = function(_, label) asked = label end
  cross("zone", "Orgrimmar"); eq(asked, "Orgrimmar (1 session)"); eq(#ns.char.history, 4, "pas confirmé : rien supprimé")
  _G.StaticPopup_Show = accept
  cross("zone", "Orgrimmar"); eq(#ns.char.history, 3); eq(#ns.Session.ZoneList(), 2)
  cross("session"); eq(#ns.char.history, 2, "une seule session d'Azshara"); eq(#ns.Session.ZoneList(), 2)
  cross("zone", "Azshara"); cross("zone", "Gangrebois (Felwood)"); eq(#ns.char.history, 0)
  assert(UI.histScroll.text.text:find("Aucune session", 1, true))
end)

test("historique : ne dépasse jamais de la fenêtre", function()
  local ns = boot({ charDB = realHistory() })
  ns.UI.tabs.history.scripts.OnClick()
  for h = 80, 900, 5 do
    ns.UI.frame:SetSize(300, h); ns.UI.Refresh()
    assert(ns.UI.used <= h - 6, "hauteur " .. h)
  end
end)

test("session rangée dans la zone farmée, pas dans la ville où le chrono a démarré", function()
  local ns = boot()
  W.items[13758] = { name = "Poisson", sell = 4 }
  W.zone = "Orgrimmar"; ns.Session.Start()
  W.zone = "Azshara"; fishCatch(13758); fishCatch(13758)
  W.zone = "Orgrimmar"; for _ = 1, 5 do ns.Session.AddAction("container", "Malle") end
  eq(ns.Session.Reset().zone, "Azshara")
  W.zone = "Orgrimmar"; ns.Session.Start(); ns.Session.AddAction("container", "Malle"); wait(90)
  eq(ns.Session.Reset().zone, "Orgrimmar", "rien farmé : zone de départ")
end)

--------------------------------------------------------------------------------
-- Remous élémentaires
--------------------------------------------------------------------------------
local function poolSetup(charDB, db)
  local ns = boot({ charDB = charDB, db = db })
  W.items[7080] = { name = "Essence d'eau", sell = 400 }
  W.items[7070] = { name = "Eau élémentaire", sell = 100 }
  W.items[13758] = { name = "Poisson", sell = 4 }
  W.pos = { 3000, -5000, 1 }
  _G.UnitPosition = function() if W.pos then return W.pos[1], W.pos[2], 0, W.pos[3] end end
  _G.Minimap = newFrame("Minimap"); _G.Minimap.width, _G.Minimap.height = 200, 200
  _G.Minimap.GetFrameLevel = function() return 1 end
  _G.C_Minimap = { GetViewRadius = function() return 200 end }
  _G.GetCVar = function() return W.rotate and "1" or "0" end
  _G.GetPlayerFacing = function() return W.facing end
  _G.GetMinimapShape = function() return W.shape or "ROUND" end
  return ns
end
local function poolCatch(object, itemId, noWindow)
  W.fishing = true
  W.loot = { { sources = { ("GameObject-0-5250-1-10-%d-0000000001"):format(object), 1 }, id = not noWindow and itemId or nil } }
  fire("LOOT_READY"); fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(itemId)); fire("LOOT_CLOSED")
  W.fishing = false
  wait(20)
end
local function near(a, b, msg) assert(math.abs(a - b) < 0.01, (msg or "") .. " attendu " .. b .. ", obtenu " .. a) end

test("remous : reconnu par l'objet ou par le butin, jamais en pleine eau ni sur un autre remous", function()
  local ns = poolSetup()
  poolCatch(35591, 13758); eq(#ns.char.pools, 0, "pleine eau")
  poolCatch(180712, 7070); eq(#ns.char.pools, 0, "autre remous")
  W.loot = { { sources = { mobGUID(1), 1 }, id = 7080 } }
  fire("LOOT_READY"); fire("CHAT_MSG_LOOT", lootMsg(7080)); fire("LOOT_CLOSED"); wait(20)
  eq(#ns.char.pools, 0, "essence sur un élémentaire")
  poolCatch(180753, 13758); eq(#ns.char.pools, 1, "objet remous")
  W.pos = { 3000, -5500, 1 }; poolCatch(35591, 7080); eq(#ns.char.pools, 2, "essence pêchée")
  W.pos = { 3000, -6000, 1 }; poolCatch(35591, 7070, true); eq(#ns.char.pools, 3, "par le chat")
  eq(ns.Loot.lastInfo.fishing, true); ns.Commands.Handle("debug")
end)

test("remous : chaque prise relance le minuteur, 70 min puis OK, effacé après 3 h", function()
  local ns = poolSetup()
  poolCatch(180753, 7080); W.pos = { 3010, -5010, 1 }; poolCatch(180753, 7070)
  eq(#ns.char.pools, 1, "même remous"); eq(ns.char.pools[1].north, 3010)
  eq(ns.db.poolDelays, nil, "prise suivante, pas un retour")
  ns.Pools.Draw(); eq(ns.Pools.pins[1].text.text, "70m"); eq(ns.Pools.frame.shown, true)
  wait(69 * 60 + 10); ns.Pools.Draw(); eq(ns.Pools.pins[1].text.text, "30s")
  wait(30); ns.Pools.Draw(); eq(ns.Pools.pins[1].text.text, "OK"); eq(W.sounds, 0, "pas de son")
  local saved = ns.char
  ns = poolSetup(saved); ns.Pools.Refresh(); eq(#ns.char.pools, 1, "gardé après /reload")
  W.t = ns.char.pools[1].t + 3 * 3600 + 1; ns.Pools.Refresh()
  eq(#ns.char.pools, 0); eq(ns.Pools.pins[1].shown, false); eq(ns.Pools.frame.shown, false)
end)

test("remous : délai réel mesuré, sauf après un changement de layer (icône grisée)", function()
  local ns = poolSetup()
  poolCatch(180753, 7080); wait(45 * 60 - 20); poolCatch(180753, 7080)
  eq(#ns.db.poolDelays, 1); eq(ns.db.poolDelays[1], 2700)
  fire("SHARD_TRANSFER"); eq(ns.char.pools[1].moved, true); eq(ns.Pools.pins[1].text.textColor[1], 0.6)
  wait(3000); poolCatch(180753, 7080)
  eq(#ns.db.poolDelays, 1, "autre layer : pas mesuré"); eq(ns.char.pools[1].moved, nil)
  ns.Commands.Handle("remous 45"); eq(ns.db.poolMinutes, 45)
  assert(W.chat[#W.chat]:find("le plus rapide 45 min", 1, true), W.chat[#W.chat])
  ns.Commands.Handle("remous 0"); eq(ns.Pools.pins[1].shown, false)
end)

test("remous : position sur la minicarte, bord, rotation, instance, clic droit", function()
  local ns = poolSetup()
  poolCatch(180753, 7080)
  local function at() ns.Pools.Draw(); local p = ns.Pools.pins[1].points[1]; return p[4], p[5] end
  local x, y = at(); near(x, 0); near(y, 0)
  W.pos = { 2900, -5000, 1 }; x, y = at(); near(x, 0); near(y, 50, "remous au nord = en haut")
  W.pos = { 3000, -4900, 1 }; x, y = at(); near(x, 50, "remous à l'est = à droite"); near(y, 0)
  W.rotate, W.facing = true, -math.pi / 2; x, y = at(); near(x, 0); near(y, 50, "face à l'est = devant")
  W.rotate = false
  W.pos = { 2000, -5000, 1 }; x, y = at(); near(x, 0); near(y, 90, "loin = au bord")
  W.pos = { 2000, -4000, 1 }; W.shape = "SQUARE"; x, y = at(); near(x, 90); near(y, 90, "coin carré")
  W.pos = { 0, -5000, 1 }; ns.Pools.Draw(); eq(ns.Pools.pins[1].shown, false, "trop loin")
  W.pos = { 3000, -5000, 0 }; ns.Pools.Draw(); eq(ns.Pools.pins[1].shown, false, "autre continent")
  W.pos = nil; ns.Pools.Draw(); eq(ns.Pools.pins[1].shown, false, "instance")
  W.pos = { 3000, -5000, 1 }; ns.Pools.Draw()
  local pin = ns.Pools.pins[1]; eq(pin.shown, true); pin.scripts.OnEnter(pin)
  pin.scripts.OnMouseUp(pin, "LeftButton"); eq(#ns.char.pools, 1)
  pin.scripts.OnMouseUp(pin, "RightButton"); eq(#ns.char.pools, 0); eq(pin.shown, false)
end)

test("remous : affichés sur la carte (M) de la zone, clic droit = effacé partout", function()
  local ns = poolSetup()
  -- Fausse carte : zone 1447 = carré de 2000 m (nord 4000 à 2000, ouest -4000 à -6000) ; 1414 = continent.
  _G.CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
  _G.C_Map = {
    GetMapInfo = function(id) return { mapType = id == 1414 and 2 or 3 } end,
    GetMapPosFromWorldPos = function(continent, p, id)
      if continent ~= 1 then return nil end
      if id == 1448 then return id, _G.CreateVector2D(1.4, 0.2) end
      return id, _G.CreateVector2D((-4000 - p.y) / 2000, (4000 - p.x) / 2000)
    end,
  }
  local canvas, id = newFrame("Canvas"), 1447
  canvas.width, canvas.height = 1000, 600
  canvas.GetScale = function() return 2 end
  local map = newFrame("WorldMap"); map.shown = false
  map.GetCanvas = function() return canvas end
  map.GetMapID = function() return id end
  _G.WorldMapFrame = map
  W.pos = { 3500, -5000, 1 }; poolCatch(180753, 7080)
  W.pos = { 2500, -5500, 1 }; poolCatch(180753, 7080)
  eq(#ns.Pools.mapPins, 0, "carte fermée")
  map.shown = true; W.pos = { 0, 0, 0 }; ns.Pools.Draw()
  local a, b = ns.Pools.mapPins[1], ns.Pools.mapPins[2]
  eq(a.shown, true); eq(b.shown, true); eq(ns.Pools.pins[1].shown, false, "autre continent : minicarte vide")
  near(a.points[1][4], 1000); near(a.points[1][5], -300); near(b.points[1][4], 1500); near(b.points[1][5], -900)
  eq(a.text.text, "70m")
  id = 1414; ns.Pools.Draw(); eq(a.shown, false, "continent")
  id = 1448; ns.Pools.Draw(); eq(a.shown, false, "zone voisine")
  id = 1447; ns.Pools.Draw(); eq(a.shown, true); a.scripts.OnEnter(a)
  a.scripts.OnMouseUp(a, "RightButton"); eq(#ns.char.pools, 1); eq(a.shown, true, "reste l'autre remous"); eq(b.shown, false)
  a.scripts.OnMouseUp(a, "RightButton"); eq(#ns.char.pools, 0); eq(a.shown, false); eq(ns.Pools.frame.shown, false)
  _G.WorldMapFrame, _G.C_Map = nil, nil
end)

test("annuler : à zéro, rien dans l'historique, ne redémarre qu'avec Démarrer", function()
  local ns = boot()
  local UI, S = ns.UI, ns.Session
  local function kill() S.AddKill("Loup"); S.AddMoney(500, "Loup") end
  kill(); eq(S.State(), "running", "démarrage auto"); wait(120)
  local asked, accept = 0, _G.StaticPopup_Show
  _G.StaticPopup_Show = function() asked = asked + 1 end
  UI.cancelBtn.scripts.OnClick(); eq(asked, 0, "session courte : sans question")
  eq(S.State(), "stopped"); eq(S.Elapsed(), 0); eq(#ns.char.history, 0)
  kill(); wait(300); eq(S.State(), "stopped", "les kills ne relancent pas"); eq(S.Get().kills, 0); eq(S.Get().money, 0)
  UI.Refresh(); assert(UI.state.text:find("arrêté", 1, true))
  ns = boot({ charDB = ns.char }); UI, S = ns.UI, ns.Session
  kill(); eq(S.State(), "stopped", "toujours arrêté après /reload")
  UI.startBtn.scripts.OnClick(); kill(); eq(S.Get().kills, 1); eq(S.Get().created, ns.now(), "date du vrai début")
  UI.Refresh(); eq(UI.state.text, "")
  wait(700)
  accept, _G.StaticPopup_Show = _G.StaticPopup_Show, function() asked = asked + 1 end
  UI.cancelBtn.scripts.OnClick(); eq(asked, 1, "10 min : question"); eq(S.Get().kills, 1, "pas confirmé : gardé")
  _G.StaticPopup_Show = accept
  ns.Commands.Handle("annuler"); eq(S.Get().kills, 0); eq(#ns.char.history, 0)
  UI.startBtn.scripts.OnClick(); kill(); S.Reset(); eq(#ns.char.history, 1)
  kill(); eq(S.State(), "running", "après Reset : démarrage auto comme avant")
end)

--------------------------------------------------------------------------------
-- Donjons
--------------------------------------------------------------------------------
local function dungeonSetup(opts)
  opts = opts or {}
  _G.SetPortraitTextureFromCreatureDisplayID = function(t, id) W.faces = (W.faces or 0) + 1; t.texture = not W.noFace and "RT" .. id or nil end
  _G.GetMinimapZoneText = function() return W.room end
  _G.GetLocale = function() return "frFR" end
  _G.IsInInstance = function() if W.inst then return true, W.inst.kind or "party" end return false, "none" end
  _G.GetInstanceInfo = function() if W.inst then return W.inst.name, "party", 1, "", 5, 0, false, W.inst.map end end
  _G.UnitIsDeadOrGhost = function() return W.ghost == true end
  _G.InCombatLockdown = function() return W.lockdown == true end
  _G.INSTANCE_RESET_SUCCESS = "%s a été réinitialisé."
  local ns = boot({ charDB = opts.charDB, db = opts.db, noAuctionator = opts.noAuctionator })
  W.items[10660] = { name = "Masque", sell = 100 } -- loot de Theka
  return ns
end
local ZF = { name = "Zul'Farrak", map = 209 }
local function go(inst) W.inst = inst; fire("PLAYER_ENTERING_WORLD") end
local function bossKill(id, name) fire("ENCOUNTER_END", id, name, 1, 5, 1); fire("BOSS_KILL", id, name) end

test("donjon en anglais sur un client français : nom, portraits, loots, liste et historique en anglais", function()
  local ns = dungeonSetup({ db = { lang = "en" } })
  local S, D, UI = ns.Session, ns.Dungeon, ns.UI
  UI.frame:SetSize(321, 347)
  go({ name = "Mortemines", map = 36 }); fire("PLAYER_REGEN_DISABLED"); wait(60)
  local first = D.List().bosses[1]
  bossKill(first.id, D.BossName(first.boss)); UI.Layout(); UI.Refresh()
  eq(UI.stats.place.text, "Deadmines")
  local function french(list, where)
    for _, f in ipairs(list) do
      local t = type(f.text) == "string" and f.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if t and t ~= "Français" then assert(not t:find("[\195]"), where .. " : " .. t) end
    end
  end
  for _, c in ipairs(UI.cells) do if c.entry and c.scripts and c.scripts.OnEnter then c.scripts.OnEnter(c) end end
  french(W.frames, "fenêtre"); french(W.tooltipLines or {}, "infobulle")
  UI.ToggleBossLoot(first); french(W.frames, "loots")
  UI.arrow.scripts.OnClick()
  for _, r in ipairs(UI.dungeons.data) do if r.key == "TheDeadmines" then r.click() end end
  for _, r in ipairs(UI.dungeons.data) do assert(not tostring(r.left):find("[\195]"), tostring(r.left)) end
  french(W.frames, "liste des donjons")
  go(nil); UI.DoReset(); UI.SetView("dungeon"); UI.Refresh(); french(W.frames, "historique")
  eq(ns.char.history[1].zone, "Mortemines", "enregistré tel que le jeu le donne")
  eq(ns.ZoneText(ns.char.history[1].zone), "Deadmines")
end)

test("donjon : entrée = onglet Donjon et farm en pause, chrono au premier combat, arrêté dehors", function()
  local ns = dungeonSetup()
  local S, D, UI = ns.Session, ns.Dungeon, ns.UI
  fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or"); wait(100)
  go(ZF)
  eq(UI.View(), "dungeon"); eq(S.In("farm", S.State), "paused"); eq(S.State(), "stopped", "on attend le groupe")
  wait(300); fire("PLAYER_REGEN_DISABLED"); eq(S.State(), "running"); wait(60)
  fire("CHAT_MSG_MONEY", "Votre part du butin : 2 Or")
  eq(S.Get().money, 20000); eq(S.In("farm", S.Get).money, 10000, "argent séparé"); eq(S.In("farm", S.Elapsed), 100)
  bossKill(596, "Theka le Martyr"); local n, m = D.Progress(); eq(n, 1); eq(m, 7, "sans rares ni facultatifs")
  eq(D.Killed("Theka the Martyr").at, 60)
  fire("ENCOUNTER_END", 595, "Antu’sul", 1, 5, 0); eq(D.Progress(), 1, "échec")
  go(nil)
  eq(UI.View(), "dungeon", "reste sur Donjon"); eq(S.State(), "paused", "arrêté en sortant"); eq(S.In("farm", S.State), "paused")
  wait(500); eq(S.Elapsed(), 60, "dehors ne compte pas"); eq(D.RunTime(), 60)
  fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or"); eq(S.In("dungeon", S.Get).money, 20000, "rien dehors"); eq(S.In("farm", S.Get).money, 10000)
  go(ZF); eq(S.State(), "paused", "attend le combat"); eq(D.Progress(), 1)
  fire("PLAYER_REGEN_DISABLED"); eq(S.State(), "running"); wait(40); eq(D.RunTime(), 100, "retour dans le même run")
  eq(#ns.char.history, 0)
  -- dehors : Démarrer à la main, un seul chrono à la fois
  go(nil); eq(S.In("dungeon", S.State), "paused"); wait(100)
  UI.startBtn.scripts.OnClick(); eq(S.In("dungeon", S.State), "running"); eq(S.In("dungeon", S.Elapsed), 100)
  UI.SetView("farm"); UI.startBtn.scripts.OnClick(); eq(S.In("farm", S.State), "running"); eq(S.In("dungeon", S.State), "paused"); eq(S.Mode(), "farm")
  UI.SetView("dungeon"); UI.startBtn.scripts.OnClick(); eq(S.In("farm", S.State), "paused"); eq(S.Mode(), "dungeon")
end)

test("donjon : option chrono dès l'entrée, arrêté en sortant, farm relancé à la main entre deux runs", function()
  local ns = dungeonSetup()
  local S, D, UI = ns.Session, ns.Dungeon, ns.UI
  eq(ns.db.dungeonStart, "combat")
  UI.CreateOptions(); local b = UI.dungeonStartBtn
  eq(b.text, "Au 1er combat"); b.scripts.OnClick(b); eq(ns.db.dungeonStart, "enter"); eq(b.text, "À l'entrée")
  go(ZF); eq(S.State(), "running", "dès l'entrée"); wait(100); bossKill(596, "Theka")
  go(nil); eq(S.State(), "paused"); eq(S.Elapsed(), 100); wait(300)
  go(ZF); eq(S.State(), "running", "repart au retour"); eq(S.Elapsed(), 100); wait(50); eq(D.RunTime(), 150); eq(D.Progress(), 1)
  -- démarrage auto coupé : rien ne démarre seul
  go(nil); ns.db.autoStart = false; go(ZF); eq(S.State(), "paused"); ns.db.autoStart = true
  -- entre deux runs, Démarrer sur l'onglet Farming : le farm reprend la main dehors
  go(nil); UI.SetView("farm"); UI.startBtn.scripts.OnClick()
  eq(S.Mode(), "farm"); eq(S.In("farm", S.State), "running"); eq(S.In("dungeon", S.State), "paused")
  fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or"); eq(S.In("farm", S.Get).money, 10000); eq(S.In("dungeon", S.Get).money, 0)
  go(ZF); eq(S.Mode(), "dungeon"); eq(S.In("farm", S.State), "paused"); eq(S.State(), "running")
  -- Manuel : rien ne démarre seul, ni l'entrée, ni le combat, ni le butin
  b.scripts.OnClick(b); eq(ns.db.dungeonStart, "manual"); eq(b.text, "Manuel")
  go(nil); UI.SetView("dungeon"); UI.resetOnlyBtn.scripts.OnClick(); eq(S.In("dungeon", S.State), "stopped")
  go({ name = "Stratholme", map = 329 }); eq(S.State(), "stopped", "pas à l'entrée")
  fire("PLAYER_REGEN_DISABLED"); W.units.party2 = { combat = true }; UI.onTick(); W.units.party2 = nil
  fire("CHAT_MSG_MONEY", "Votre part du butin : 2 Argent"); eq(S.State(), "stopped", "ni au combat ni au butin")
  UI.startBtn.scripts.OnClick(); eq(S.State(), "running", "Démarrer à la main"); wait(30)
  go(nil); eq(S.State(), "paused", "arrêté en sortant"); go({ name = "Stratholme", map = 329 })
  fire("PLAYER_REGEN_DISABLED"); eq(S.State(), "paused"); UI.startBtn.scripts.OnClick(); eq(S.State(), "running")
  go(nil); UI.resetOnlyBtn.scripts.OnClick(); W.chat = {}; UI.startBtn.scripts.OnClick(); assert(chatHas("entre dans un donjon, puis clique sur Démarrer."))
  -- en anglais
  UI.SetLang("en"); eq(b.text, "Manual"); b.scripts.OnClick(b); eq(b.text, "1st fight"); eq(ns.db.dungeonStart, "combat")
  b.scripts.OnClick(b); eq(b.text, "On entry")
end)

test("resets : la pastille du donjon en cours est verte, jusqu'à son reset", function()
  local ns = dungeonSetup()
  local UI, D, T = ns.UI, ns.Dungeon, ns.Theme
  _G.ResetInstances = function() fire("CHAT_MSG_SYSTEM", "Zul'Farrak a été réinitialisé.") end
  UI.SetView("dungeon")
  local function colors() UI.DrawResets(); local out = {}
    for i, c in ipairs(UI.resetBar.slots) do out[i] = c.fill.color[2] == T.green[2] and c.fill.color[1] == T.green[1] and "g" or "v" end
    return table.concat(out) end
  eq(colors(), "vvvvv", "aucun donjon")
  go(ZF); eq(colors(), "vvvvg", "en cours : la place qu'il prendra"); eq(D.CurrentEntry().name, "Zul'Farrak")
  go(nil); eq(colors(), "vvvvg", "dehors, pas encore réinitialisé")
  UI.resetBar.scripts.OnEnter(UI.resetBar)
  UI.resetBar.scripts.OnMouseUp(UI.resetBar, "LeftButton"); eq(colors(), "vvvvv", "réinitialisé : place prise, plus en cours")
  go(ZF); eq(colors(), "vvvgv", "nouvelle instance : à côté de la place prise")
  _G.ResetInstances = nil
end)

test("resets : groupe dissous, le jeu ne répond rien : la place du donjon compte quand même", function()
  local ns = dungeonSetup()
  local S, D, UI = ns.Session, ns.Dungeon, ns.UI
  local n = 0
  _G.ResetInstances = function() n = n + 1 end -- aucun message
  go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(700); bossKill(600, "Ukorz"); wait(10); go(nil)
  UI.SetView("dungeon"); wait(600); UI.resetBtn.scripts.OnClick()
  eq(n, 1); eq(#ns.char.history, 1, "session enregistrée"); eq(D.ResetsLeft(), 5, "on attend la réponse du jeu")
  wait(3); flushAfters(); eq(D.ResetsLeft(), 4, "place prise"); eq(D.CurrentEntry(), nil, "plus de pastille verte")
  local _, waits = D.Resets(); eq(waits[1], 3597, "1 h à partir du clic")
  assert(chatHas("4 resets restants sur 5")); eq(ns.char.instance, nil)
  UI.resetBtn.scripts.OnClick(); flushAfters(); eq(n, 1, "rien d'autre à réinitialiser"); eq(D.ResetsLeft(), 4)
  -- retourné dedans avant la fin de l'attente : rien n'est compté
  go(ZF); wait(400); go(nil); UI.resetBar.scripts.OnMouseUp(UI.resetBar, "LeftButton")
  if n == 1 then _G.StaticPopupDialogs.GPH_RESETGAME.OnAccept() end
  eq(n, 2); go(ZF); flushAfters(); eq(D.ResetsLeft(), 4); assert(D.CurrentEntry())
  _G.ResetInstances = nil
end)

test("donjon : mort et fantôme = même run, dernier boss = temps, réinitialisation = historique", function()
  local ns = dungeonSetup()
  local S, D, UI = ns.Session, ns.Dungeon, ns.UI
  go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(100)
  W.ghost = true; go(nil); eq(UI.View(), "dungeon"); wait(100); eq(S.Elapsed(), 200, "le chrono continue")
  go(ZF); W.ghost = false; fire("PLAYER_UNGHOST"); eq(S.Elapsed(), 200)
  bossKill(596, "Theka"); bossKill(595, "Antu"); wait(400); bossKill(600, "Ukorz"); eq(S.Get().clear, 600)
  wait(100); go(nil)
  fire("CHAT_MSG_SYSTEM", "Scholomance a été réinitialisé."); eq(#ns.char.history, 0, "autre donjon")
  fire("CHAT_MSG_SYSTEM", SECRET)
  fire("CHAT_MSG_SYSTEM", "Zul’Farrak a été réinitialisé."); eq(#ns.char.history, 0, "la session continue"); eq(S.State(), "paused")
  local r = S.Get().runs[1]
  eq(#S.Get().runs, 1); eq(r.zone, "Zul'Farrak"); eq(r.bosses, 3); eq(r.total, 7); eq(r.clear, 600); eq(r.time, 700)
  assert(chatHas("run 1 terminé : Zul'Farrak, 3 boss en 00:11:40"))
  wait(50); go(ZF); eq(D.Progress(), 0); eq(S.Elapsed(), 700, "dehors ne compte pas"); eq(D.RunTime(), 0)
  fire("PLAYER_REGEN_DISABLED"); wait(400); bossKill(600, "Ukorz"); eq(S.Get().clear, 400, "temps de ce run"); eq(D.Killed("Chief Ukorz Sandscalp").at, 400)
  UI.Refresh(); eq(plain(UI.stats.count.text), "Run 2 · 6:40 · 1 / 7 boss"); assert(plain(UI.RunRows()[2].right) == "11:40 · 3 boss")
  -- 2e run fini, Reset à la main dehors avant la réinitialisation : les deux runs sont enregistrés
  wait(100); go(nil); wait(30); UI.resetBtn.scripts.OnClick()
  local h = ns.char.history[1]
  eq(#ns.char.history, 1); eq(h.dungeon, true); eq(h.zone, "Zul'Farrak"); eq(#h.runs, 2); eq(h.runs[2].time, 500); eq(h.bosses, 4); eq(h.clear, 400); eq(h.duration, 1200)
  eq(S.In("dungeon", S.State), "stopped"); local n, t = S.Runs(h); eq(n, 2); eq(t, 1200)
  fire("CHAT_MSG_SYSTEM", "Zul’Farrak a été réinitialisé."); eq(S.In("dungeon", S.Get).runs, nil); eq(#ns.char.history, 1)
  eq(#S.In("farm", S.ZoneList), 0, "pas dans l'historique Farming"); eq(#S.In("dungeon", S.ZoneList), 1)
  ns.UI.SetView("dungeon"); ns.UI.Refresh()
  eq(ns.char.instance, nil); eq(D.Name(), "Zul'Farrak"); eq(plain(UI.stats.count.text), "", "session finie : propre")
  eq(UI.stats.place.text, "Aucun donjon en cours"); for _, c in ipairs(UI.cells) do eq(c.shown, false) end
  ns.UI.dungeonTabs.history.scripts.OnClick()
  for i = 1, 2 do ns.UI.histRows[i].scripts.OnEnter(ns.UI.histRows[i]) end
end)

test("donjon : nouvelle instance sans message, découverte quand un boss meurt une 2e fois", function()
  local ns = dungeonSetup()
  local S, D = ns.Session, ns.Dungeon
  go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(600); bossKill(596, "Theka"); wait(100); go(nil); wait(300)
  go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(150); bossKill(595, "Antu"); wait(50); bossKill(596, "Theka")
  eq(#S.Get().runs, 1); eq(S.Get().runs[1].time, 700); eq(S.Get().runs[1].bosses, 1); eq(D.RunTime(), 200); eq(S.Elapsed(), 900); eq(D.Progress(), 2, "Antu'sul était déjà du nouveau run")
  eq(D.Killed("Antu'sul").at, 150)
  wait(50); go(nil); wait(1900); tick(); eq(#S.Get().runs, 2, "30 min dehors : run fini"); eq(S.Get().runs[2].time, 250); eq(ns.char.instance, nil); eq(S.State(), "paused", "chrono arrêté, session gardée")
  go(ZF); wait(60); go(nil); wait(1900); tick(); eq(#S.Get().runs, 2, "aller-retour sans boss : pas un run")
  -- rien en cours : la sortie revient au farm
  ns.UI.resetBtn.scripts.OnClick(); go(ZF); go(nil); eq(ns.UI.View(), "farm")
end)

test("donjon : /reload en plein run, Reset et Annuler remettent les boss vivants", function()
  local ns = dungeonSetup()
  go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(100); bossKill(596, "Theka"); fire("PLAYER_LOGOUT")
  local t, saved, db = W.t, ns.char, ns.db
  ns = dungeonSetup({ charDB = saved, db = db }); W.t = t + 10; W.inst = ZF
  for _, m in ipairs({ "farm", "dungeon" }) do local s = ns.Session.In(m, ns.Session.Get); if s.running then s.runStart = W.t end end
  fire("PLAYER_ENTERING_WORLD")
  eq(ns.Session.State(), "running"); eq(ns.Session.Elapsed(), 100); eq(ns.Dungeon.Progress(), 1); eq(ns.UI.View(), "dungeon")
  wait(700); ns.UI.resetBtn.scripts.OnClick(); eq(#ns.char.history, 1); eq(ns.Session.State(), "stopped"); eq(ns.Dungeon.Progress(), 0)
  wait(5); fire("PLAYER_REGEN_DISABLED"); wait(50); bossKill(595, "Antu"); bossKill(600, "Ukorz")
  eq(ns.Session.Get().clear, nil, "run coupé par un Reset : pas de temps de donjon")
  ns.UI.cancelBtn.scripts.OnClick(); eq(ns.Dungeon.Progress(), 0); eq(ns.Session.State(), "stopped"); fire("PLAYER_REGEN_DISABLED"); eq(ns.Session.State(), "running", "annulé : repart au combat")
  ns.UI.SetView("farm"); ns.UI.startBtn.scripts.OnClick(); eq(ns.Session.In("farm", ns.Session.State), "stopped", "pas de farm en donjon")
end)

test("donjon : chrono au premier combat même après un Annuler, une pause ou une entrée ratée", function()
  local ns = dungeonSetup()
  local S, UI = ns.Session, ns.UI
  local function state() return S.In("dungeon", S.State) end
  -- Annuler dehors, puis nouveau donjon : le premier combat lance le chrono
  UI.SetView("dungeon"); UI.cancelBtn.scripts.OnClick(); eq(S.In("dungeon", S.Get).hold, true)
  go({ name = "Stratholme", map = 329 }); eq(state(), "stopped")
  fire("PLAYER_REGEN_DISABLED"); eq(state(), "running", "Annuler d'avant le donjon")
  -- pause à la main en plein donjon : le combat suivant relance
  wait(30); UI.startBtn.scripts.OnClick(); eq(state(), "paused"); wait(60)
  fire("PLAYER_REGEN_DISABLED"); eq(state(), "running", "reprise au combat")
  -- Annuler dans le donjon : remis à zéro, repart au combat suivant
  UI.cancelBtn.scripts.OnClick(); eq(state(), "stopped"); fire("PLAYER_REGEN_DISABLED"); eq(state(), "running")
  -- ... ou au premier butin
  UI.cancelBtn.scripts.OnClick(); fire("CHAT_MSG_MONEY", "Votre part du butin : 2 Argent"); eq(state(), "running")
  -- ... ou quand le groupe se bat sans moi (le tank tire)
  UI.cancelBtn.scripts.OnClick(); UI.onTick(); eq(state(), "stopped")
  W.units.party2 = { combat = true }; UI.onTick(); eq(state(), "running", "groupe en combat"); W.units.party2 = nil
  -- Démarrer dehors après un Annuler : le prochain donjon redémarre bien
  go(nil); UI.cancelBtn.scripts.OnClick(); UI.SetView("dungeon"); UI.startBtn.scripts.OnClick()
  eq(state(), "stopped"); eq(S.In("dungeon", S.Get).hold, nil)
  -- entrée que les événements n'ont pas signalée (même donjon, pas de PLAYER_ENTERING_WORLD)
  wait(2000); W.inst = { name = "Stratholme", map = 329 }
  fire("PLAYER_REGEN_DISABLED"); eq(ns.char.inDungeon, true); eq(state(), "running", "rattrapée au combat")
  go(nil); wait(2000); W.inst = { name = "Scholomance", map = 289 }
  for _ = 1, 3 do UI.onTick() end
  eq(ns.char.inDungeon, true, "rattrapée par le minuteur"); eq(ns.Dungeon.Instance().name, "Scholomance")
  -- /gft etat : tout sur quelques lignes
  W.chat = {}; UI.cancelBtn.scripts.OnClick(); go(nil); ns.Commands.Handle("etat")
  local out = table.concat(W.chat, "\n")
  assert(out:find("version 2.1.0", 1, true) and out:find("dehors", 1, true) and out:find("chrono Donjon : arrêté (bloqué par Annuler)", 1, true)
    and out:find("démarrage auto", 1, true), out)
end)

test("donjon : rares par butin, portrait argenté et niveau ; kills par PARTY_KILL sans doublon", function()
  local ns = dungeonSetup()
  local S, D = ns.Session, ns.Dungeon
  go(ZF); fire("PARTY_KILL", SECRET, SECRET); fire("PARTY_KILL", SECRET, SECRET); eq(S.Get().kills, 2); eq(S.State(), "running")
  _G.UnitClassification = function(u) return W.units[u] and W.units[u].class end
  _G.UnitLevel = function(u) return W.units[u] and W.units[u].level end
  W.units.target = { name = SECRET, guid = SECRET, class = "elite", level = 46 }; fire("PLAYER_TARGET_CHANGED"); eq(next(D.spotted), nil)
  W.units.nameplate1 = { name = SECRET, guid = SECRET, class = "rareelite", level = 45 }; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  eq(D.spotted.Zerillis, true); eq(D.spotted["Sandarr Dunereaver"], true); eq(D.spotted.Dustwraith, nil, "niveau 46")
  ns.UI.Refresh(); assert(ns.UI.bossPane.info.text:find("Rare repéré", 1, true))
  W.units.nameplate1.dead = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); eq(D.Killed("Zerillis"), nil, "deux possibles : on attend le butin")
  W.items[9001] = { name = "Masque", sell = 100 }
  W.loot = { { sources = { "Creature-0-5250-209-77-10082-00001234", 1 }, id = 9001 } }
  fire("LOOT_READY"); fire("CHAT_MSG_LOOT", lootMsg(9001)); fire("LOOT_CLOSED")
  eq(S.Get().kills, 2, "cadavre déjà compté"); assert(D.Killed("Zerillis")); eq(D.Progress(), 0, "un rare ne compte pas dans x / y")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); eq(D.Killed("Sandarr Dunereaver"), nil, "revoir le cadavre ne tue pas l'autre")
  W.units.target = { class = "rareelite", level = 46, dead = true }; fire("PLAYER_TARGET_CHANGED"); assert(D.Killed("Dustwraith"), "seul rare de ce niveau")
  W.units.target = { class = SECRET, level = SECRET }; fire("PLAYER_TARGET_CHANGED")
  -- Timmy : boss normal au portrait argenté, même niveau que le rare Krân
  go(nil); W.room = "Allée du marché"; go({ name = "Stratholme", map = 329 })
  W.units.target = { class = "rareelite", level = 58 }; fire("PLAYER_TARGET_CHANGED"); eq(D.spotted.Skul, true, "doute : on signale le rare")
  fire("ENCOUNTER_START", 474, "Timmy"); bossKill(474, "Timmy le Cruel"); eq(D.spotted.Skul, nil, "c'était Timmy")
  W.units.target.dead = true; fire("UNIT_HEALTH", "target"); fire("PLAYER_TARGET_CHANGED"); eq(D.Killed("Skul"), nil, "corps de Timmy")
  W.units.target = { class = "rareelite", level = 58 }; fire("PLAYER_TARGET_CHANGED"); eq(D.spotted.Skul, true)
end)

test("donjon : rares du même niveau (Pierre-du-pic) : butin du groupe, dés, XP, clic sur le portrait, molette", function()
  local ns = dungeonSetup()
  local D, UI = ns.Dungeon, ns.UI
  _G.UnitClassification = function(u) return W.units[u] and W.units[u].class end
  _G.UnitLevel = function(u) return W.units[u] and W.units[u].level end
  _G.GetLootRollItemLink = function(id) return id == 5 and "|Hitem:13282::|h[x]|h" or SECRET end
  local LORD, MAGUS, BUTCHER = "Spirestone Battle Lord", "Spirestone Lord Magus", "Spirestone Butcher"
  local function fresh()
    go(nil); fire("CHAT_MSG_SYSTEM", "Pic Rochenoire a été réinitialisé."); W.units = {}
    W.room = "Mok'Doom"; go({ name = "Pic Rochenoire", map = 229 }); UI.SetSize("normal"); eq(D.Killed(LORD), nil)
  end
  fresh()
  W.units.target = { name = SECRET, guid = SECRET, class = "rareelite", level = 58, dead = true }; fire("PLAYER_TARGET_CHANGED")
  eq(D.Killed(LORD), nil); eq(D.Killed(MAGUS), nil); UI.Refresh(); assert(UI.bossPane.info.text:find("Rare mort", 1, true) or UI.stats.place.text:find("Rare mort", 1, true))
  fire("CHAT_MSG_LOOT", "Bob reçoit le butin : |cff0070dd|Hitem:13284::|h[Jambières]|h|r."); assert(D.Killed(LORD), "butin d'un autre joueur"); eq(D.Killed(MAGUS), nil); eq(D.unsure, nil)
  fire("PLAYER_TARGET_CHANGED"); eq(D.Killed(MAGUS), nil, "cadavre revu"); eq(D.unsure, nil)
  fire("START_LOOT_ROLL", 6); eq(D.Killed(MAGUS), nil); fire("START_LOOT_ROLL", 5); assert(D.Killed(MAGUS), "dés")
  fire("CHAT_MSG_LOOT", "Bob reçoit le butin : |Hitem:226404::|h[partagé]|h."); fire("CHAT_MSG_LOOT", SECRET); eq(D.Progress(), 0, "objet commun : rien")
  fresh(); fire("CHAT_MSG_COMBAT_XP_GAIN", "Seigneur de guerre Pierre-du-pic meurt, vous gagnez 500 points d'expérience."); assert(D.Killed(LORD)); eq(D.Killed(MAGUS), nil)
  -- clic gauche : sur le corps, puis sur un rare vivant qui meurt ensuite
  fresh()
  local function btn(id) for _, b in ipairs(UI.targets) do if b.entry and b.entry.id == id then return b end end end
  W.units.target = { name = SECRET, dead = true }; btn(LORD).scripts.PostClick(btn(LORD), "LeftButton", false); flushAfters(); assert(D.Killed(LORD), "clic sur le corps")
  W.units.target = { name = SECRET }; btn(MAGUS).scripts.PostClick(btn(MAGUS), "LeftButton", false); flushAfters(); eq(D.Killed(MAGUS), nil)
  W.units.target.dead = true; fire("UNIT_HEALTH", "target"); assert(D.Killed(MAGUS))
  -- molette, même en combat
  W.lockdown = true; local b = btn(BUTCHER)
  b.scripts.PostClick(b, "MiddleButton", false); assert(D.Killed(BUTCHER)); b.scripts.PostClick(b, "MiddleButton", false); eq(D.Killed(BUTCHER), nil); W.lockdown = false
end)

test("donjon : Reset réinitialise aussi le jeu, Reset GPH non, la barre des resets garde le chrono", function()
  local ns = dungeonSetup()
  local S, D, UI = ns.Session, ns.Dungeon, ns.UI
  local n, silent = 0, false
  _G.ResetInstances = function() n = n + 1; if not silent then fire("CHAT_MSG_SYSTEM", "Zul'Farrak a été réinitialisé.") end end
  _G.IsInGroup = function() return W.group end
  _G.UnitIsGroupLeader = function() return W.leader end
  local bar = UI.resetBar
  local function click() bar.scripts.OnMouseUp(bar, "LeftButton") end
  local function run() go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(400); bossKill(600, "Ukorz"); wait(10) end
  UI.SetView("dungeon"); click(); eq(n, 0, "rien à réinitialiser")
  run(); click(); eq(n, 0); assert(chatHas("sors d'abord")); go(nil)
  W.group = true; click(); eq(n, 0); assert(chatHas("chef du groupe")); W.leader = true
  click(); eq(n, 1); eq(S.State(), "paused", "arrêté dehors, session gardée"); eq(#S.Get().runs, 1); eq(D.Progress(), 0)
  click(); eq(n, 1, "déjà réinitialisé")
  run(); go(nil); UI.resetOnlyBtn.scripts.OnClick(); eq(n, 1, "GPH seul"); eq(#ns.char.history, 1); eq(#ns.char.history[1].runs, 2)
  UI.resetBtn.scripts.OnClick(); eq(n, 2); eq(ns.char.instance, nil)
  run(); go(nil); UI.resetBtn.scripts.OnClick(); eq(n, 3); eq(#ns.char.history, 2); eq(S.In("dungeon", S.State), "stopped")
  flushAfters(); assert(not chatHas("n'a pas été réinitialisé"))
  -- quelqu'un est encore dedans : le jeu refuse, la place n'est pas prise
  silent = true; _G.INSTANCE_RESET_FAILED = "Impossible de réinitialiser %s. Des joueurs sont encore dans l'instance."
  run(); go(nil); click(); fire("CHAT_MSG_SYSTEM", "Impossible de réinitialiser Zul'Farrak. Des joueurs sont encore dans l'instance.")
  eq(n, 4); flushAfters(); assert(chatHas("n'a pas été réinitialisé"), "refus du jeu"); assert(D.CurrentEntry(), "toujours en cours")
  _G.INSTANCE_RESET_FAILED = nil
  UI.resetBtn.scripts.OnEnter(UI.resetBtn); bar.scripts.OnEnter(bar)
  UI.SetView("farm"); UI.Refresh(); eq(UI.resetOnlyBtn.shown, false); UI.resetBtn.scripts.OnClick(); eq(n, 4, "onglet Farming : jamais")
  _G.ResetInstances, _G.IsInGroup = nil, nil
end)

test("donjon : ailes reconnues par la salle ou le premier boss, arène comptée une fois, combats à plusieurs", function()
  local ns = dungeonSetup()
  local D = ns.Dungeon
  local SPIRE, SM = { name = "Pic Rochenoire", map = 229 }, { name = "Monastère écarlate", map = 189 }
  go(SPIRE); eq(#D.Keys(), 2); eq(D.Name(), "Pic Rochenoire")
  fire("PLAYER_REGEN_DISABLED"); wait(10); bossKill(267, "Omokk"); eq(#D.Keys(), 1); eq(D.Name(), "Pic Rochenoire - inférieur")
  W.room = "Hall de Blackhand"; tick(); eq(D.Name(), "Pic Rochenoire - inférieur", "entrée des deux ailes : ne change rien")
  W.room = "La colonie"; tick(); eq(D.Name(), "Pic Rochenoire - supérieur"); eq(#ns.char.history, 0, "même run")
  go(nil); wait(2000); W.room = "Hall de Blackhand"; go(SPIRE); eq(#D.Keys(), 2, "nouveau run, aile pas encore connue")
  W.room = "Cité de Hordemar"; tick(); eq(D.Name(), "Pic Rochenoire - inférieur")
  go(nil); W.room = "Cloître du veneur"; go(SM); eq(D.Name(), "Monastère écarlate - Bibliothèque")
  fire("PLAYER_REGEN_DISABLED"); wait(400); bossKill(447, "Doan"); go(nil); wait(30)
  local n = #(ns.Session.Get().runs or {})
  W.room = "Chapelle des Croisés"; go(SM); tick(); eq(#ns.Session.Get().runs, n + 1, "autre porte = autre run"); eq(D.Progress(), 0)
  fire("PLAYER_REGEN_DISABLED"); bossKill(450, "Whitemane"); eq(D.Progress(), 2, "Mograine et Whitemane")
  go(nil); W.room = nil; go({ name = "Profondeurs", map = 230 }); bossKill(230, "Cercle de la loi"); eq(D.Progress(), 1)
  assert(D.Killed("Ring of Law")); W.loot = { { sources = { "Creature-0-5250-230-77-9027-00001234", 1 }, id = 10 } }
  fire("LOOT_READY"); fire("LOOT_CLOSED"); eq(D.Progress(), 1); eq(D.RunBosses(), 1, "arène : un seul boss")
  -- donjon absent de Data.lua : compté quand même
  go(nil); go({ name = "Nouveau donjon", map = 9999 }); fire("PLAYER_REGEN_DISABLED"); bossKill(99999, "Inconnu"); ns.UI.Refresh()
  eq(D.RunBosses(), 1); assert(ns.UI.bossPane.info.text:find("le run est compté", 1, true))
  -- sauvegarde d'une ancienne version (clé de Dungeon Journal)
  ns.char.instance.map, ns.char.instance.key = 189, "Scarlet Monastery: Library"; eq(#D.Keys(), 4); ns.UI.Refresh(); eq(D.Name(), "Nouveau donjon")
end)

test("donjon : données complètes et cohérentes", function()
  local ns = boot()
  local n = 0; for _, d in ipairs(ns.DUNGEONS) do if not d.raid then n = n + 1 end end; eq(n, 35); eq(#ns.DUNGEONS, 36)
  for _, d in ipairs(ns.DUNGEONS) do
    local names, rooms = {}, d.rooms
    for _, b in ipairs(d.bosses) do
      assert(not names[b[1]], d.key .. " doublon " .. b[1]); names[b[1]] = true
      assert(b.chest or b.npcs[1] or b.e, b[1]); assert(b.i or d.raid, b[1]); assert(b.chest or b.d or b.npcs[1], b[1])
      assert(#("/cleartarget\n/targetexact " .. ns.Bosses.Name(b) .. "\n/click [harm,nodead]GPHMark\n/targetlasttarget [noexists,combat]") <= 255)
    end
    assert(names[d.final], d.key)
    for _, o in ipairs(ns.Bosses.byMap[d.map]) do
      if o ~= d then for r in pairs(rooms or {}) do assert(not (o.rooms and o.rooms[r]), "salle dans deux ailes : " .. r) end end
    end
  end
end)

test("donjon : portrait absent des données demandé au jeu, puis gardé ; raid d'Onyxia", function()
  local ns = dungeonSetup()
  local UI, D, real, asked, display = ns.UI, ns.Dungeon, _G.CreateFrame, 0, 0
  _G.CreateFrame = function(kind, ...)
    local f = real(kind, ...)
    if kind == "PlayerModel" then f.SetCreature = function(_, id) asked = asked + 1; eq(id, 261316) end; f.GetDisplayInfo = function() return display end end
    return f
  end
  local function face() for _, c in ipairs(UI.cells) do if c.entry and c.entry.id == "Magmatus" then return c.face.texture end end end
  go({ name = "Hall of Thanes", map = 3065 }); UI.SetSize("normal"); UI.Refresh(); assert(face():find("Skull", 1, true))
  display = 142833; UI.Refresh(); eq(face(), "RT142833"); eq(asked, 1); eq(ns.db.faces[261316], 142833)
  _G.CreateFrame = real
  go(nil); ns.char.instance = nil; go({ name = "Repaire d'Onyxia", map = 249, kind = "raid" }); UI.Refresh()
  eq(#D.List().bosses, 1); fire("PLAYER_REGEN_DISABLED"); bossKill(1084, "Onyxia"); eq(D.RunBosses(), 1); assert(D.Killed("Onyxia"))
end)

test("donjon : noms dans les autres langues demandés au jeu, une seule fois", function()
  local ns = dungeonSetup()
  _G.GetLocale = function() return "deDE" end
  local asked = 0
  _G.RETRIEVING_DATA = "Abruf"
  _G.C_TooltipInfo = { GetHyperlink = function(l)
    asked = asked + 1
    local npc = l:match("0%-(%d+)%-0000000000$")
    return { lines = { { leftText = asked % 3 == 0 and "Abruf" or asked % 5 == 0 and SECRET or "DE" .. npc } } }
  end }
  for _ = 1, 200 do ns.UI.onTick() end
  local b = ns.Bosses.byKey["Zul'Farrak"].bosses[1]
  eq(ns.Bosses.Name(b), "DE8127"); eq(ns.Bosses.learnDone, true)
  go(ZF); fire("ENCOUNTER_END", SECRET, "DE8127", 1, 5, 1); assert(ns.Dungeon.Killed("Antu'sul"), "reconnu par son nom")
  _G.C_TooltipInfo = nil; _G.GetLocale = function() return "frFR" end
end)

test("donjon : portraits, clic gauche = cibler, clic droit = loots, rien de sécurisé touché en combat", function()
  local ns = dungeonSetup()
  local UI, S = ns.UI, ns.Session
  go(ZF); UI.SetSize("normal")
  eq(UI.cells[1].entry.id, "Sandarr Dunereaver", "rares en premier"); eq(#UI.cells, 14); eq(#UI.targets, 14); eq(UI.cells[1].face.texture, "RT9291"); eq(UI.targetsShown, true)
  eq(UI.usedGrid[4], true, "noms affichés"); eq(UI.cells[2].name.text, "Ame en peine poudreuse")
  local m = UI.targets[2].attr.macrotext1
  assert(m:find("/targetexact Ame en peine poudreuse\n", 1, true) and m:find("/click [harm,nodead]GPHMark\n", 1, true) and #m <= 255, m)
  assert(not UI.targets[5].attr.macrotext1:find("GPHMark", 1, true), "boss normal : pas de marque")
  -- clic gauche : chrono + résultat
  UI.targets[1].scripts.PostClick(UI.targets[1], "LeftButton", false); flushAfters()
  eq(S.State(), "stopped", "cibler ne lance pas le chrono"); assert(UI.bossPane.info.text:find("pas à portée", 1, true))
  W.units.target = { name = SECRET, guid = SECRET }
  UI.targets[1].scripts.PostClick(UI.targets[1], "LeftButton", false); flushAfters()
  assert(UI.bossPane.info.text:find("trouvé", 1, true)); eq(UI.cells[1].ring.color[2], 1)
  -- clic droit : loots
  W.ah[10660] = 5000
  UI.targets[5].scripts.OnEnter(UI.targets[5])
  UI.targets[5].scripts.PostClick(UI.targets[5], "RightButton", false)
  local f = UI.lootFrame
  eq(f.shown, true); eq(f.title.text, "Theka le Martyr"); assert(f.rows[1].left.text:find("Masque", 1, true)); assert(f.rows[1].right.text:find("HV", 1, true))
  assert(f.rows[2].left.text:find("Objet 274638", 1, true), "en attendant le jeu")
  f.rows[1].scripts.OnEnter(f.rows[1]); f.rows[1].scripts.OnClick(f.rows[1])
  UI.targets[5].scripts.PostClick(UI.targets[5], "RightButton", false); eq(f.shown, false, "2e clic droit : ferme")
  -- combat : fenêtre immobile, boutons intacts
  W.lockdown = true; UI.frame.moving = false
  UI.frame.scripts.OnDragStart(UI.frame); eq(UI.frame.moving, false); UI.StartResize("RIGHT"); eq(UI.resizing, nil)
  bossKill(596, "Theka"); UI.Refresh(); eq(UI.cells[5].dead, true); eq(UI.cells[1].dead, false)
  UI.SetView("farm"); UI.SetView("dungeon"); UI.Layout(); UI.Hide(); UI.Show()
  W.lockdown = false; fire("PLAYER_REGEN_ENABLED"); eq(UI.targetsShown, true)
  UI.SetView("farm"); eq(UI.targetsShown, false); eq(UI.targetRoot.shown, false)
end)

test("donjon : boss mort en noir et blanc avec croix, taille des portraits, fond des loots", function()
  local ns = dungeonSetup()
  local UI = ns.UI
  go(ZF); UI.SetSize("normal"); eq(UI.usedGrid[3], 28, "taille de base")
  local c = UI.cells[5]
  local function watch(t) t.SetDesaturated = function(self, v) self.grey = v end; return t end
  watch(c.face); UI.Refresh()
  eq(c.face.grey, false); eq(c.top.shown, false)
  bossKill(596, "Theka"); UI.Refresh()
  eq(c.face.grey, true); eq(c.top.shown, true)
  -- portrait pas encore chargé : crâne, puis nouvel essai chaque seconde
  W.noFace = true; UI.SetView("farm"); for _, x in ipairs(UI.cells) do x.faceOK = false end; UI.SetView("dungeon")
  assert(c.face.texture:find("Skull", 1, true)); W.noFace = nil; UI.Refresh(); eq(c.face.texture, "RT6696")
  local n = W.faces; UI.Refresh(); eq(W.faces, n, "pas redessiné pour rien")
  UI.ToggleOptions(); eq(UI.portraitSlider.value, 28)
  UI.portraitSlider:SetValue(20); eq(ns.db.portraitSize, 20); eq(c.ring.width, 20); eq(UI.targets[5].height, c.height)
  UI.portraitSlider:SetValue(50); eq(c.ring.width, 50)
  W.lockdown = true; UI.portraitSlider:SetValue(30); eq(c.ring.width, 50, "en combat : attend")
  W.lockdown = false; fire("PLAYER_REGEN_ENABLED"); eq(c.ring.width, 30)
  UI.SetBgAlpha(0); UI.ToggleBossLoot(c.entry); eq(UI.lootFrame.bg.color[4], 0, "transparent")
  eq(ns.Theme.flags, "OUTLINE", "lettres avec contour sans fond")
  UI.SetBgAlpha(0.5); eq(UI.lootFrame.bg.color[4], 0.5); eq(ns.Theme.flags, "")
  -- taille générale : au relâchement, le coin haut gauche ne bouge pas à l'écran ; en combat, après
  UI.frame.left, UI.frame.top = 100, 700
  UI.scaleSlider:SetValue(125); eq(UI.frame.scale, 1); UI.scaleSlider.scripts.OnMouseUp()
  eq(UI.frame.scale, 1.25); eq(UI.frame.left * 1.25, 100.0); eq(UI.frame.top * 1.25, 700.0); eq(UI.lootFrame.scale, 1.25)
  W.lockdown = true; ns.Commands.Handle("echelle 0.8"); eq(UI.frame.scale, 1.25)
  W.lockdown = false; fire("PLAYER_REGEN_ENABLED"); eq(UI.frame.scale, 0.8); eq(UI.targetRoot.scale, 0.8)
end)

test("donjon : beaucoup de boss = taille des portraits fixe, molette, jamais hors de la fenêtre ; onglets et mode compact", function()
  local ns = dungeonSetup()
  local UI = ns.UI
  go({ name = "Profondeurs de Rochenoire", map = 230 }); UI.SetSize("normal")
  eq(#UI.cells, 29); eq(UI.usedGrid[4], nil, "sans les noms")
  for _, h in ipairs({ 639, 400, 300, 220, 120, 80 }) do
    UI.frame:SetSize(300, h); UI.Refresh()
    if UI.bossPane.shown then
      eq(UI.cells[1].ring.width, 28, "taille fixe à " .. h)
      -- à la molette, chaque boss finit par être visible
      local seen, any = {}, false
      for _ = 1, 40 do
        for i, c in ipairs(UI.cells) do if c.shown and c.entry then seen[i], any = true, true end end
        UI.bossPane.scripts.OnMouseWheel(UI.bossPane, -1)
      end
      if any then for i = 1, 29 do assert(seen[i], "boss " .. i .. " invisible à " .. h) end
      else assert(UI.bossPane.info.text:find("Agrandis", 1, true)) end
      for _ = 1, 40 do UI.bossPane.scripts.OnMouseWheel(UI.bossPane, 1) end
      eq(UI.bossTop, 1)
      for _, c in ipairs(UI.cells) do
        if c.shown and c.entry then assert(-c.points[1][3] + c.height <= UI.bossPane.height + 2, "déborde à " .. h) end
      end
    end
    assert(UI.used <= h, "hauteur " .. h .. " : " .. UI.used)
  end
  UI.frame:SetSize(300, 639)
  for _, k in ipairs({ "loot", "history", "bosses" }) do UI.dungeonTabs[k].scripts.OnClick(); eq(UI.DungeonTab(), k); eq(UI.bossPane.shown, k == "bosses") end
  eq(#UI.tileData, 6, "toujours 6 valeurs"); eq(UI.stats.count.text, "0 / 15 boss")
  for _, c in ipairs({ "farming", "donjon", "debug" }) do ns.Commands.Handle(c) end
end)

test("resets : fait par le deuxième compte pendant que le principal est déconnecté", function()
  local LBRS = { name = "Pic Rochenoire", map = 229 }
  local RESET = "Pic Rochenoire a été réinitialisé."
  _G.INSTANCE_RESET_SUCCESS = "%s a été réinitialisé."
  -- Le principal : déconnecté dedans, reconnecté devant l'entrée.
  local ns = boot(); go(LBRS); fire("PLAYER_REGEN_DISABLED"); wait(700); fire("PLAYER_LOGOUT")
  local function relog(sec, inst) W.inst = inst; ns = boot({ db = ns.db, charDB = ns.char, t = W.t + sec }); W.inst = inst; fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD", true, false) end
  local saved = ns.char
  relog(60, nil)
  eq(ns.char, saved, "même personnage"); eq(ns.Dungeon.ResetsLeft(), 4, "place prise"); eq(ns.Dungeon.Instance(), nil, "run fini")
  eq(#ns.Session.In("dungeon", ns.Session.Get).runs, 1); eq(ns.Dungeon.CurrentEntry(), nil)
  go(LBRS); eq(#ns.char.entries, 2, "instance neuve"); eq(ns.Dungeon.ResetsLeft(), 4)
  -- Reconnecté dedans, /reload, ou plus de 30 min : rien n'est compté.
  fire("PLAYER_LOGOUT"); relog(60, LBRS); eq(ns.Dungeon.ResetsLeft(), 4); eq(#ns.char.entries, 2)
  go(nil); eq(ns.Dungeon.ResetsLeft(), 4, "simple sortie")
  go(LBRS); fire("PLAYER_LOGOUT"); relog(1900, nil); eq(ns.Dungeon.ResetsLeft(), 4, "le jeu l'a réinitialisé seul")
  -- Le mage : jamais entré, chef du groupe.
  ns = boot(); local group, leader = true, true
  _G.IsInGroup, _G.UnitIsGroupLeader = function() return group end, function() return leader end
  eq(ns.Dungeon.ResetsLeft(), 5); fire("CHAT_MSG_SYSTEM", RESET); eq(ns.Dungeon.ResetsLeft(), 4); eq(ns.Dungeon.ResetList()[1].name, "Pic Rochenoire")
  ns.UI.Refresh(); wait(600); fire("CHAT_MSG_SYSTEM", RESET); eq(ns.Dungeon.ResetsLeft(), 3)
  fire("CHAT_MSG_SYSTEM", "Kim a rejoint le groupe."); eq(ns.Dungeon.ResetsLeft(), 3)
  leader = false; wait(600); fire("CHAT_MSG_SYSTEM", RESET); eq(ns.Dungeon.ResetsLeft(), 3, "pas chef, jamais entré : ne le concerne pas")
  wait(2401); eq(ns.Dungeon.ResetsLeft(), 4, "rendue une heure après")
  _G.IsInGroup, _G.UnitIsGroupLeader = nil, nil
end)

test("resets : même copie ou non, par la salle, le boss ou le message du deuxième compte", function()
  local LBRS = { name = "Pic Rochenoire", map = 229 }
  _G.INSTANCE_RESET_SUCCESS = "%s a été réinitialisé."
  local sub, ns = "Antre d'Halycon", nil
  _G.GetMinimapZoneText = function() return sub end
  _G.GetSubZoneText = function() return sub end
  local function relog(sec, login, after)
    fire("PLAYER_LOGOUT"); if after then sub = after end
    ns = boot({ db = ns.db, charDB = ns.char, t = W.t + sec }); W.inst = LBRS; fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD", login, not login)
  end
  local function corpse(copy) ns.Dungeon.OnLootSource(("Creature-0-5250-229-%d-99999-0000000001"):format(copy)) end
  local function start() sub = "Antre d'Halycon"; ns = boot(); go(LBRS); fire("PLAYER_REGEN_DISABLED"); corpse(25741); wait(600); bossKill(275, "Overlord Wyrmthalak"); wait(20) end
  local function left() return ns.Dungeon.ResetsLeft() end
  start(); relog(15, true, "Entrée"); eq(left(), 4, "autre salle"); eq(#ns.char.entries, 2)
  corpse(39009); wait(60); bossKill(275, "Overlord Wyrmthalak"); eq(left(), 4, "une seule fois")
  -- Même salle, même copie : rien. Un /reload non plus. Nom de salle pas encore là : on attend.
  start(); relog(15, true); corpse(39009); corpse(8911653); eq(left(), 5, "numéros de copie brouillés par le jeu"); eq(#ns.char.entries, 1)
  relog(3, false, "Entrée"); ns.Dungeon.Sync(); eq(left(), 5, "/reload")
  start(); relog(15, true, ""); eq(left(), 5); sub = "Entrée"; wait(1); ns.Dungeon.Sync(); eq(left(), 4, "nom arrivé après")
  start(); relog(15, true, ""); wait(5); ns.Dungeon.Sync(); sub = "Entrée"; ns.Dungeon.Sync(); eq(left(), 5, "trop tard : on a pu marcher")
  -- Un /reload après la reconnexion ne décale pas l'heure du reset.
  start(); relog(15, true); local back = W.t; wait(120); relog(3, false); wait(60); bossKill(275, "Overlord Wyrmthalak"); eq(left(), 4); eq(ns.char.entries[1].resetAt, back)
  start(); relog(15, true); wait(300); bossKill(275, "Overlord Wyrmthalak"); eq(left(), 4, "boss qui remeurt")
  -- Le deuxième compte répond à la question du druide.
  local sent = {}
  _G.C_ChatInfo = { SendAddonMessage = function(_, m, ch) sent[#sent + 1] = m .. "@" .. ch end, RegisterAddonMessagePrefix = noop }
  _G.IsInGroup, _G.UnitIsGroupLeader = function() return true end, function() return true end
  ns = boot(); fire("CHAT_MSG_SYSTEM", "Pic Rochenoire a été réinitialisé."); wait(12); fire("CHAT_MSG_ADDON", "GFTRESET", "Q", "PARTY", "X"); eq(sent[1], "R|0|Pic Rochenoire@PARTY", "annoncé tout de suite"); eq(sent[2], "R|12|Pic Rochenoire@PARTY")
  sent = {}; start(); relog(30, true); eq(sent[1], "Q@PARTY", "dès la connexion"); flushAfters(); wait(5)
  fire("CHAT_MSG_ADDON", "GFTRESET", "R|2000|Pic Rochenoire", "PARTY"); fire("CHAT_MSG_ADDON", "GFTRESET", "R|20|Zul'Farrak", "PARTY"); fire("CHAT_MSG_ADDON", "AUTRE", "R|20|Pic Rochenoire", "PARTY"); fire("CHAT_MSG_ADDON", "GFTRESET", "R|20|Pic Rochenoire", "WHISPER"); eq(left(), 5)
  fire("CHAT_MSG_ADDON", "GFTRESET", "R|20|Pic Rochenoire", "PARTY"); fire("CHAT_MSG_ADDON", "GFTRESET", "R|20|Pic Rochenoire", "PARTY"); eq(left(), 4); eq(#ns.char.entries, 2)
  eq(ns.char.entries[1].resetAt, W.t - 20, "heure exacte du mage")
  -- Déjà vu par la salle : le message donne l'heure exacte, et on arrête de demander.
  start(); relog(50, true, "Entrée"); eq(left(), 4); sent = {}; wait(1); fire("CHAT_MSG_ADDON", "GFTRESET", "R|31|Pic Rochenoire", "PARTY")
  eq(left(), 4); eq(ns.char.entries[1].resetAt, W.t - 31); flushAfters(); eq(#sent, 0)
  -- Deux inconnus groupés après leurs donjons : le reset de l'un ne touche pas l'autre, même donjon ou pas.
  ns = boot(); fire("PLAYER_ENTERING_WORLD", true, false); fire("CHAT_MSG_ADDON", "GFTRESET", "R|20|Pic Rochenoire", "PARTY"); eq(left(), 5, "jamais entré")
  sub = "Entrée"; start(); go(nil); wait(60); go(LBRS); wait(30); fire("CHAT_MSG_ADDON", "GFTRESET", "R|60|Pic Rochenoire", "PARTY"); eq(left(), 5, "sorti et revenu, rien demandé")
  -- Sorti à pied sans se déconnecter : le mage réinitialise, le druide dehors le compte aussitôt.
  local party = { party1 = "Shintzel", party2 = "Kim" }
  local function duo()
    start(); local oldName = _G.UnitName
    _G.UnitName = function(u) if u:match("^party") then return party[u] end return oldName(u) end
  end
  local function R(sec, who, name) fire("CHAT_MSG_ADDON", "GFTRESET", ("R|%d|%s"):format(sec, name or "Pic Rochenoire"), "PARTY", who) end
  duo(); go(nil); wait(20); R(0, "Shintzel-Sandwich"); eq(left(), 4); eq(ns.Dungeon.Instance(), nil, "run fini"); eq(#ns.Session.In("dungeon", ns.Session.Get).runs, 1)
  eq(ns.char.entries[1].resetAt, W.t); R(0, "Shintzel-Sandwich"); eq(left(), 4, "une seule fois")
  go(LBRS); eq(#ns.char.entries, 2, "instance neuve"); eq(left(), 4); wait(60); R(0, "Shintzel"); eq(left(), 4, "dedans : pas de reset possible")
  -- Message manqué (écran de chargement) : redemandé en rentrant.
  duo(); go(nil); wait(60); go(LBRS); wait(2); R(30, "Shintzel"); eq(left(), 4); eq(ns.char.entries[1].resetAt, W.t - 30)
  -- Un inconnu invité après le run réinitialise le même donjon : rien. Autre donjon : rien. Nom pas encore reçu : on accepte.
  duo(); go(nil); party = { party1 = "Bob" }; wait(20); R(0, "Bob-Lennon"); eq(ns.char.entries[1].with.Kim, true); eq(left(), 5, "inconnu"); R(0, "Shintzel", "Zul'Farrak"); eq(left(), 5)
  party = { party1 = "Inconnu" }; duo(); go(nil); wait(20); R(0, "Shintzel"); eq(left(), 4)
  _G.C_ChatInfo, _G.IsInGroup, _G.UnitIsGroupLeader = nil, nil, nil
  _G.GetMinimapZoneText, _G.GetSubZoneText = nil, nil
end)

test("donjon : 5 resets par heure tous donjons confondus ; entrer ne coûte rien ; refus du jeu", function()
  local ns = dungeonSetup()
  local D, UI = ns.Dungeon, ns.UI
  _G.TRANSFER_ABORT_TOO_MANY_INSTANCES = "Vous êtes entré dans trop d'instances récemment."
  local RESET = "Zul'Farrak a été réinitialisé."
  UI.SetView("dungeon"); eq(D.ResetsLeft(), 5); UI.resetBar.scripts.OnEnter(UI.resetBar)
  go(ZF); eq(D.ResetsLeft(), 5, "entrer dans un donjon neuf ne coûte rien"); wait(300)
  go(nil); wait(60); go(ZF); eq(D.ResetsLeft(), 5, "retour dans la même instance"); wait(240)
  ns = boot({ charDB = ns.char, db = ns.db, t = W.t }); D, UI = ns.Dungeon, ns.UI; go(ZF); eq(D.ResetsLeft(), 5, "/reload")
  go(nil); fire("CHAT_MSG_SYSTEM", RESET); assert(chatHas("4 resets restants sur 5, tous de retour dans 60 min")); eq(D.ResetsLeft(), 4)
  -- un autre donjon puise dans les mêmes 5 resets
  go({ name = "Pic Rochenoire", map = 229 }); eq(D.ResetsLeft(), 4); wait(600); go(nil)
  fire("CHAT_MSG_SYSTEM", "Pic Rochenoire a été réinitialisé."); eq(D.ResetsLeft(), 3, "tous donjons confondus")
  for i = 1, 3 do go(ZF); wait(600); go(nil); fire("CHAT_MSG_SYSTEM", RESET); eq(D.ResetsLeft(), 3 - i) end
  assert(chatHas("plus aucun reset, prochain dans 20 min")) -- 1er reset il y a 40 min
  UI.SetView("dungeon"); UI.onTick()
  eq(UI.resetBar.shown, true); eq(plain(UI.resetBar.label.text), "Resets 0 / 5"); eq(UI.resetBar.slots[1].text.text, "20:00"); eq(UI.resetBar.slots[5].text.text, "60:00")
  -- au survol : quel donjon a pris chaque place
  local lines = {}
  local G = _G.GameTooltip
  G.AddLine = function(_, t) lines[#lines + 1] = plain(t) end
  G.AddDoubleLine = function(_, l, r) lines[#lines + 1] = plain(l) .. " = " .. plain(r) end
  UI.resetBar.scripts.OnEnter(UI.resetBar)
  local all = table.concat(lines, "\n")
  assert(all:find("Zul'Farrak = libre dans 20:00", 1, true), all); assert(all:find("Pic Rochenoire = libre dans 30:00", 1, true), all)
  assert(all:find("tous donjons confondus", 1, true), all)
  G.AddLine, G.AddDoubleLine = nil, nil
  wait(1201); UI.onTick(); eq(D.ResetsLeft(), 1); assert(chatHas("un reset de donjon est de nouveau disponible.")); eq(UI.resetBar.slots[1].text.text, "")
  -- le jeu refuse alors qu'on croyait avoir une place : 0 pendant 10 min, ou jusqu'à la prochaine entrée acceptée
  fire("UI_ERROR_MESSAGE", 1, TRANSFER_ABORT_TOO_MANY_INSTANCES); eq(D.ResetsLeft(), 0); UI.onTick(); UI.resetBar.scripts.OnEnter(UI.resetBar)
  wait(601); eq(D.ResetsLeft(), 2, "10 min plus tard : refus oublié, et une 2e place revenue")
  fire("CHAT_MSG_SYSTEM", TRANSFER_ABORT_TOO_MANY_INSTANCES); eq(D.ResetsLeft(), 0)
  go(ZF); eq(D.ResetsLeft(), 2, "entrée acceptée")
  fire("UI_ERROR_MESSAGE", 1, SECRET); go(nil)
  go({ name = "Coeur du Magma", map = 409, kind = "raid" }); eq(D.Resets().map, 209, "raid : pas compté"); go(nil)
end)

test("donjon : la journée du 14/12 (4 resets de LBRS, BRD accepté, reset de BRD, BRD refusé)", function()
  local ns = dungeonSetup()
  local D, UI = ns.Dungeon, ns.UI
  local LBRS, BRD = { name = "Pic Rochenoire", map = 229 }, { name = "Profondeurs de Rochenoire", map = 230 }
  UI.SetView("dungeon")
  for _ = 1, 4 do go(LBRS); wait(480); go(nil); fire("CHAT_MSG_SYSTEM", "Pic Rochenoire a été réinitialisé."); wait(6) end
  eq(D.ResetsLeft(), 1)
  go(LBRS); wait(480); go(nil) -- 5e LBRS, pas de reset
  go(BRD); eq(D.ResetsLeft(), 1, "BRD accepté : entrer ne coûte rien"); wait(660); go(nil)
  fire("CHAT_MSG_SYSTEM", "Profondeurs de Rochenoire a été réinitialisé."); eq(D.ResetsLeft(), 0, "BRD refusé ensuite")
  UI.SetView("dungeon"); UI.onTick(); eq(plain(UI.resetBar.label.text), "Resets 0 / 5")
  -- 30 min dehors : le jeu réinitialise seul le 5e LBRS, ça ne prend pas de place
  wait(1800); local before = #D.ResetList(); go(LBRS); eq(#D.ResetList(), before, "réinitialisé seul : pas compté"); go(nil)
  wait(3600); eq(D.ResetsLeft(), 5)
  -- une entrée commencée et jamais quittée (déconnexion dedans) ne bloque rien
  ns.char.entries[#ns.char.entries + 1] = { map = 2974, name = "Repaire des Noiregueules", t = W.t - 20 * 3600 }
  eq(D.ResetsLeft(), 5)
end)

-- Heures réelles de la soirée du 30/12 (journal de combat) : sorties du raid, entrée refusée, entrée acceptée.
local RAID = { name = "Les profondeurs des Saisons", map = 3052, kind = "raid" }
test("raid : la soirée du 30/12, 5 resets en une heure, refus à 00:31, retour à 00:34", function()
  local ns = dungeonSetup()
  local D, UI = ns.Dungeon, ns.UI
  local RESET = RAID.name .. " a été réinitialisé."
  local function at(h, m, s) W.t = 1000000 + ((h - 23) % 24) * 3600 + m * 60 + s end
  UI.SetView("dungeon")
  at(23, 0, 0); go(RAID); eq(D.ResetsLeft(), 5, "entrer ne coûte rien")
  for i, x in ipairs({ { 23, 19, 25 }, { 23, 33, 33 }, { 23, 44, 47 }, { 23, 59, 59 }, { 0, 17, 6 }, { 0, 31, 3 } }) do
    at(x[1], x[2], x[3]); go(nil); fire("CHAT_MSG_SYSTEM", RESET)
    eq(D.ResetsLeft(), i <= 5 and 5 - i or 0, "reset " .. i) -- le 1er (23:19) revient à 00:19
    if i < 6 then wait(10); go(RAID) end
  end
  eq(D.ResetsLeft(), 0, "plus de reset avant même le refus du jeu"); UI.onTick(); eq(plain(UI.resetBar.label.text), "Resets 0 / 5")
  assert(chatHas("Les profondeurs des Saisons réinitialisé : plus aucun reset, prochain dans 3 min"))
  eq(D.ResetList()[1].name, RAID.name); UI.resetBar.scripts.OnEnter(UI.resetBar)
  at(0, 34, 1); eq(D.ResetsLeft(), 1, "1 h après le reset de 23:33"); go(RAID); eq(D.ResetsLeft(), 1)
  -- donjons et raids dans le même compte
  wait(600); go(nil); go({ name = "Zul'Farrak", map = 209 }); wait(300); go(nil); fire("CHAT_MSG_SYSTEM", "Zul'Farrak a été réinitialisé.")
  eq(#D.ResetList(), 4, "23:59, 00:17, 00:31 et Zul'Farrak")
end)

test("raid : bouton Reset du jeu, raid verrouillé par un boss mort, reset pas confirmé", function()
  local ns = dungeonSetup()
  local D = ns.Dungeon
  local asked = 0
  _G.ResetInstances = function() asked = asked + 1 end
  go(RAID); wait(60); eq(D.CanResetGame(), false, "dedans"); go(nil)
  eq(D.CurrentEntry().map, 3052); eq(D.ResetGame(), true); fire("CHAT_MSG_SYSTEM", RAID.name .. " a été réinitialisé."); flushAfters()
  eq(asked, 1); eq(D.ResetsLeft(), 4)
  go(RAID); wait(60); go(nil); D.ResetGame(); flushAfters(); eq(D.ResetsLeft(), 4, "pas annoncé par le jeu : pas compté")
  -- Onyxia : boss mort, plus rien à réinitialiser
  go({ name = "Repaire d'Onyxia", map = 249, kind = "raid" }); bossKill(1084, "Onyxia"); wait(60); go(nil)
  assert((D.CurrentEntry() or {}).map ~= 249); eq(D.ResetsLeft(), 4)
  _G.ResetInstances = nil
end)

--------------------------------------------------------------------------------
-- Échanges et partage
--------------------------------------------------------------------------------
-- them / me : { { id, n }, ... } ; opts = { gold (reçu), pay (donné), how = "done" | "cancel" | "silent" | "early" }
local function trade(who, them, me, o)
  o = o or {}
  W.trade = { who = who, Target = them or {}, Player = me or {}, gold = o.gold or 0, pay = o.pay or 0 }
  local base = _G.UnitName
  _G.UnitName = function(u) if u == "NPC" then return W.trade and W.trade.who end return base(u) end
  _G.UnitInParty = function() return W.trade ~= nil and W.party == W.trade.who end
  _G.UnitInRaid = function() end
  for _, k in ipairs({ "Target", "Player" }) do
    _G["GetTrade" .. k .. "ItemInfo"] = function(i) local x = W.trade[k][i]; if x then return W.items[x[1]].name, "icon", x[2] end end
    _G["GetTrade" .. k .. "ItemLink"] = function(i) local x = W.trade[k][i]; return x and itemLink(x[1]) end
  end
  _G.GetTargetTradeMoney = function() return W.trade.gold end
  _G.GetPlayerTradeMoney = function() return W.trade.pay end
  _G.ERR_TRADE_COMPLETE, _G.ERR_TRADE_CANCELLED = "Échange terminé.", "Échange annulé."
  fire("TRADE_SHOW"); fire("TRADE_TARGET_ITEM_CHANGED", 1); fire("TRADE_ACCEPT_UPDATE", 0, 1); fire("TRADE_ACCEPT_UPDATE", 1, 1)
  W.trade.Target, W.trade.Player, W.trade.gold, W.trade.pay = {}, {}, 0, 0 -- la fenêtre se vide avant de se fermer
  fire("TRADE_TARGET_ITEM_CHANGED", 1); fire("TRADE_MONEY_CHANGED")
  if o.how == "early" then fire("UI_INFO_MESSAGE", 1, "Échange terminé.") end
  if o.how == "cancel" then fire("UI_ERROR_MESSAGE", 1, "Échange annulé.") end
  fire("TRADE_CLOSED"); fire("TRADE_CLOSED")
  if not o.how then fire("UI_INFO_MESSAGE", 1, "Échange terminé.") end
  flushAfters()
  _G.UnitName, W.trade = base, nil
end
local function tradeSetup()
  local ns = dungeonSetup()
  W.items[7080] = { name = "Essence d'eau", sell = 400, quality = 2 }; W.ah[7080] = 25000
  W.items[13816] = { name = "Epée longue fine", sell = 10000, quality = 0 }
  W.items[13444] = { name = "Potion de mana majeure", sell = 500, class = 0 }; W.ah[13444] = 20000
  W.items[8079] = { name = "Eau de cristal", sell = 0, class = 0 }
  W.party = "Bob"
  go(RAID); fire("PLAYER_REGEN_DISABLED"); wait(600)
  return ns
end
local function shareRow(ns, start)
  for _, r in ipairs(ns.UI.WithShare({})) do if plain(r.left):find(start, 1, true) then return r end end
end

test("échange : tout le butin du collègue, essences rendues, reste payé ; chacun paie ses consommables", function()
  local ns = tradeSetup()
  local S, Tr, UI = ns.Session, ns.Trade, ns.UI
  fire("CHAT_MSG_LOOT", lootMsg(7080, 40)); fire("CHAT_MSG_LOOT", lootMsg(13816, 2)) -- 100po + 2po
  S.In("dungeon", ns.Supplies.Put, 13444, 1) -- 2po de conso
  go(nil); eq(S.In("dungeon", S.State), "paused"); eq(#UI.WithShare({}), 0, "pas d'échange : rien de plus à l'écran")
  wait(120); trade("Bob", { { 7080, 20 }, { 7080, 12 }, { 13816, 3 } }, {}) -- 80po + 3po, dehors, chrono arrêté
  local st = S.Stats()
  eq(st.gained, 1850000); eq(st.total, 1830000); eq(S.Get().items[7080].qty, 72)
  local share, who = Tr.Share()
  eq(share.pot, 1850000); eq(share.parts, 2); eq(share.part, 925000); eq(who[1].due, 925000); eq(share.net, 905000, "ses consos à lui, les tiennes à toi")
  local said = plain(table.concat(W.chat, "\n")); assert(said:find("échange avec Bob compté : reçu 83po, donné 0pc.", 1, true) and said:find("reste 92po 50pa à donner à Bob", 1, true), said)
  -- je lui rends 10 essences : le total à partager ne bouge pas, son reste baisse
  trade("Bob", {}, { { 7080, 10 } }, { how = "early" })
  share, who = Tr.Share()
  eq(S.Kept(S.Get().items[7080]), 62); eq(S.Stats().gained, 1600000); eq(share.pot, 1850000); eq(who[1].gave, 250000); eq(who[1].due, 675000)
  UI.SetView("dungeon"); UI.dungeonTabs.loot.scripts.OnClick(); UI.Refresh()
  eq(plain(UI.bottomScroll.rows[1].left.text), "Partage avec Bob"); eq(plain(UI.bottomScroll.rows[1].right.text), "reste 67po 50pa")
  eq(plain(shareRow(ns, "Déjà donné").right), "25po"); eq(plain(shareRow(ns, "Ton gain").right), "90po 50pa")
  -- et le reste en or : le net devient le vrai gain
  trade("Bob", {}, {}, { pay = 675000, how = "silent" })
  eq(select(2, Tr.Share())[1].due, 0); eq(S.Stats().total, 905000); eq(plain(UI.WithShare({})[1].right), "payé")
  for _, r in ipairs(UI.WithShare({})) do if r.tip then r.tip(_G.GameTooltip) end end
  UI.ShowTrade(S.Get().trades[1]); eq(plain(UI.detail.rows[1].left.text), "Reçu"); UI.HideDetail()
  -- gardé après /reload, puis dans l'historique
  ns = boot({ charDB = ns.char, db = ns.db, t = W.t, items = W.items, ah = W.ah }); S, UI = ns.Session, ns.UI
  eq(#S.In("dungeon", S.Get).trades, 3)
  S.In("dungeon", S.Reset)
  local h = ns.char.history[1]
  eq(h.total, 905000); eq(h.trades[1].who, "Bob"); eq(h.trades[1].gaveMoney, 675000); eq(h.trades[1].got[1].n, 32); eq(h.share.part, 925000)
  local txt = {}
  for _, r in ipairs(UI.SessionRows(h)) do txt[#txt + 1] = plain(r.left) .. "=" .. plain(r.right or "") end
  txt = table.concat(txt, "\n")
  assert(txt:find("Reçu de Bob=83po", 1, true) and txt:find("Donné à Bob=92po 50pa", 1, true) and txt:find("Part de chacun (÷ 2)=92po 50pa", 1, true), txt)
end)

test("échange : ce qui ne compte pas (annulé, hors groupe, potion, eau de mage, trop tard), croix et payé à la main", function()
  local ns = tradeSetup()
  local S, Tr, UI = ns.Session, ns.Trade, ns.UI
  fire("CHAT_MSG_LOOT", lootMsg(7080, 4)) -- 10po
  local function none(why) eq(S.Get().trades, nil, why); eq(S.Stats().gained, 100000, why) end
  trade("Bob", { { 7080, 4 } }, {}, { how = "cancel" }); none("annulé")
  trade("Inconnu", { { 7080, 4 } }, {}); none("hors du groupe"); eq(ns.char.lastTrade.why, "pas dans ton groupe")
  trade("Bob", {}, { { 13444, 5 } }); none("potion donnée au soigneur"); ns.Commands.Handle("debug")
  trade("Bob", { { 8079, 20 } }, {}); none("eau de mage")
  -- donner plus que ce qui vient du farm : seul le farm est retiré
  trade("Bob", {}, { { 7080, 10 } }); eq(S.Get().items[7080].given, 4); eq(S.Stats().gained, 0)
  eq(Tr.Share().pot, 100000); eq(select(2, Tr.Share())[1].due, -50000); eq(plain(UI.WithShare({})[1].right), "trop donné 5po")
  -- croix : plus compté, puis compté de nouveau
  local function cross() local rows = UI.WithShare({}); for i = #rows, 1, -1 do if rows[i].del then rows[i].del(); return end end end
  cross(); eq(S.Stats().gained, 100000); eq(Tr.Share(), nil); eq(plain(UI.WithShare({})[1].left), "Échanges"); eq(UI.WithShare({})[2].right, "pas compté")
  cross(); eq(S.Stats().gained, 0); cross()
  -- objet que je n'avais pas, reçu puis exclu puis remis
  trade("Bob", { { 13816, 1 } }, {}, { gold = 100000 }); eq(S.Stats().gained, 210000); eq(S.Stats().trade, 100000)
  cross(); eq(S.Get().items[13816], nil); cross(); eq(S.Get().items[13816].qty, 1); eq(S.Stats().gained, 210000)
  local r = shareRow(ns, "Reste à donner à Bob"); eq(plain(r.right), "10po 50pa"); r.click()
  eq(select(2, Tr.Share())[1].due, 0); eq(S.Stats().gained, 105000); eq(Tr.Share().pot, 210000)
  UI.WithShare({})[1].click(); eq(#UI.WithShare({}), 1, "replié"); UI.WithShare({})[1].click()
  -- groupe dissous à la sortie : encore un collègue, pendant une heure
  W.units.party1 = { name = "Zoe" }; fire("GROUP_ROSTER_UPDATE"); W.units.party1, W.party = nil, nil; fire("GROUP_ROSTER_UPDATE")
  go(nil); wait(600); trade("Zoe", { { 7080, 2 } }, {}); eq(Tr.Share().parts, 3, "à trois"); eq(plain(UI.WithShare({})[1].left), "Partage à 3")
  wait(3601); trade("Zoe", { { 7080, 2 } }, {}); eq(#S.Get().trades, 4, "plus d'une heure après : pas compté")
end)

test("échange : PL (or seulement) = pourboire sans partage, farm à 2 = partage, et le choix à la main", function()
  local ns = tradeSetup()
  local S, Tr, UI = ns.Session, ns.Trade, ns.UI
  W.items[12930] = { name = "Roseau de ronce", sell = 10000, quality = 3 }
  fire("CHAT_MSG_LOOT", lootMsg(7080, 40)); fire("CHAT_MSG_LOOT", lootMsg(12930, 1)) -- 100po + 1po
  -- l'objet du boss d'abord, le pourboire ensuite : jamais de partage
  trade("Bob", {}, { { 12930, 1 } }); eq(Tr.Share(), nil, "un seul objet donné"); eq(plain(UI.WithShare({})[1].left), "Échanges")
  trade("Bob", {}, {}, { gold = 1250000 })
  eq(Tr.Share(), nil); eq(S.Stats().gained, 2250000, "pourboire compté en entier, bijou parti")
  local said = plain(table.concat(W.chat, "\n"))
  assert(said:find("Bob te paie en or : pourboire, pas de partage.", 1, true) and not said:find("à donner à Bob", 1, true), said)
  local head = UI.WithShare({})[1]; eq(plain(head.left), "Pourboires"); eq(plain(head.right), "+125po"); head.tip(_G.GameTooltip)
  eq(shareRow(ns, "À partager"), nil)
  -- un vrai partenaire en plus : à deux, pas à trois ; ce que le client a eu n'est pas à partager
  W.party = "Zoe"; trade("Zoe", { { 7080, 4 } }, {})
  local share, who, clients = Tr.Share()
  eq(share.parts, 2); eq(who[1].who, "Zoe"); eq(clients[1].who, "Bob"); eq(share.pot, 2350000)
  -- GFT se trompe : dans un sens, puis dans l'autre
  local r = shareRow(ns, "PL de Zoe ?"); r.tip(_G.GameTooltip); r.click(); eq(Tr.Share(), nil); eq(S.Stats().gained, 2350000)
  UI.SetView("dungeon"); UI.ShowTrade(S.Get().trades[2])
  local b; for _, x in ipairs(UI.detail.rows) do if x.left and plain(x.left.text or "") == "Farm ensemble ?" then b = x end end
  assert(b, "choix dans le détail de l'échange"); UI.HideDetail()
  Tr.SetDeal("Bob", "share"); eq(Tr.Share().parts, 2); eq(Tr.Share().pot, 2360000, "le bijou donné revient dans le total")
  Tr.SetDeal("Bob", "tip")
  -- gardé après /reload ; historique sans partage
  ns = boot({ charDB = ns.char, db = ns.db, t = W.t, items = W.items, ah = W.ah }); S, UI = ns.Session, ns.UI
  S.In("dungeon", function() eq(ns.Trade.Share(), nil) end)
  S.In("dungeon", S.Reset)
  local h = ns.char.history[1]
  eq(h.share, nil); eq(#h.trades, 2); eq(h.trades[1].gotMoney, 1250000)
  local txt = {}
  for _, x in ipairs(UI.SessionRows(h)) do txt[#txt + 1] = plain(x.left) .. "=" .. plain(x.right or "") end
  txt = table.concat(txt, "\n")
  assert(txt:find("Reçu de Bob=125po", 1, true) and not txt:find("Part de chacun", 1, true) and not txt:find("Reste à donner", 1, true), txt)
  eq(S.In("dungeon", S.Get).deals, nil, "choix oublié au Reset")
end)

--------------------------------------------------------------------------------
-- Prix de l'HV relevés par GPH
--------------------------------------------------------------------------------
test("HV sans Auctionator : prix relevés à l'ouverture, pendant les recherches, gardés après /reload", function()
  local ns = boot({ noAuctionator = true })
  W.items[10] = { name = "Soie", sell = 150 }; W.items[11] = { name = "Pierre", sell = 5 }
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(10, 2))
  assert(ns.UI.SaleTiles(ns.Session.Stats())[2][2]:find("sans prix", 1, true))
  ns.Commands.Handle("scan"); assert(chatHas("ouvre d'abord"))
  local auctions, asked = {}, 0
  for i = 1, 1200 do auctions[i] = { 11, 1, 900 } end
  auctions[3] = { 10, 20, 20000 }; auctions[1100] = { 10, 5, 4500 }; auctions[7] = { 10, 1, 0 }; auctions[8] = { SECRET, SECRET, SECRET }
  _G.C_AuctionHouse = {
    ReplicateItems = function() asked = asked + 1 end,
    GetNumReplicateItems = function() return #auctions end,
    GetReplicateItemInfo = function(i)
      local a = auctions[i + 1]
      return "x", 1, a[2], 1, true, 1, "", 0, 0, a[3], 0, false, "", "", "", 0, a[1], false
    end,
    GetBrowseResults = function() return { { itemKey = { itemID = 11 }, minPrice = 700 }, { itemKey = { itemID = 11 }, minPrice = 650 }, { itemKey = { itemID = 12 }, minPrice = 0 } } end,
  }
  fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 1)
  fire("REPLICATE_ITEM_LIST_UPDATE"); fire("REPLICATE_ITEM_LIST_UPDATE")
  for _ = 1, 5 do flushAfters() end
  assert(chatHas("2 objets")); eq(ns.Prices.AuctionPrice(10), 900); eq(ns.Session.Stats().items, 1800, "butin réévalué")
  fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"); eq(ns.Prices.AuctionPrice(11), 650); eq(ns.Prices.AuctionPrice(12), nil)
  fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", { { itemKey = { itemID = 12 }, minPrice = 40 } }); eq(ns.Prices.AuctionPrice(12), 40)
  fire("AUCTION_HOUSE_CLOSED"); fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 1, "15 min entre deux lectures")
  ns.Commands.Handle("scan"); assert(chatHas("dans 15 min"))
  -- fermé trop tôt : rien d'écrasé
  wait(901); ns.Commands.Handle("scan"); eq(asked, 2); fire("REPLICATE_ITEM_LIST_UPDATE"); fire("AUCTION_HOUSE_CLOSED")
  for _ = 1, 5 do flushAfters() end
  assert(chatHas("fermé trop tôt")); eq(ns.Prices.AuctionPrice(11), 650)
  ns.Commands.Handle("scan auto"); eq(ns.db.autoScan, false)
  ns = boot({ noAuctionator = true, db = ns.db, t = W.t + 5000 }); eq(ns.Prices.AuctionPrice(10), 900)
  fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 2, "lecture auto coupée")
  ns.db.autoScan = true; ns = boot({ db = ns.db, t = W.t }); W.ah[10] = 1000; eq(ns.Prices.AuctionPrice(10), 1000, "Auctionator d'abord")
  fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 2, "Auctionator lit déjà l'HV")
  _G.C_AuctionHouse = nil
end)

test("HV : source des prix au choix (Auctionator / GFT), et GFT scanne si Auctionator ne le fait pas", function()
  local ns = boot()
  local UI, Pr = ns.UI, ns.Prices
  local asked = 0
  _G.C_AuctionHouse = { ReplicateItems = function() asked = asked + 1 end, GetNumReplicateItems = function() return 0 end,
    GetBrowseResults = function() return { { itemKey = { itemID = 10 }, minPrice = 700 } } end }
  local function visit() fire("AUCTION_HOUSE_SHOW"); flushAfters(); fire("AUCTION_HOUSE_CLOSED"); wait(901) end
  W.items[10] = { name = "Soie", sell = 150 }; W.ah[10] = 1000
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(10, 1))
  -- d'origine : Auctionator, pris tout seul
  eq(Pr.Source(), "auctionator"); eq(Pr.AuctionPrice(10), 1000)
  visit(); eq(asked, 0, "réglage d'Auctionator inconnu : on le laisse faire")
  local conf = { auto = true, rep = false }
  _G.Auctionator.Config = { Options = { AUTOSCAN = "auto", REPLICATE_SCAN = "rep" }, Get = function(k) return conf[k] end }
  visit(); eq(asked, 0, "Auctionator scanne tout seul")
  conf.auto = false; visit(); eq(asked, 1, "scan d'Auctionator coupé : GFT s'en charge")
  conf.rep = true; visit(); eq(asked, 1, "lecture complète laissée à Auctionator")
  conf.rep = false; ns.db.autoScan = false; visit(); eq(asked, 1, "bouton Auto coupé"); ns.db.autoScan = true
  _G.Auctionator.Config.Get = function() error("boom") end; visit(); eq(asked, 1, "Auctionator en panne")
  -- choix GFT : ses prix seulement, le butin suit, et il scanne même si Auctionator scanne aussi
  conf.auto = true; _G.Auctionator.Config.Get = function(k) return conf[k] end
  fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"); eq(Pr.AuctionPrice(10), 1000, "même jour : Auctionator")
  UI.ToggleOptions(); UI.sourceBtns.gft.scripts.OnClick()
  eq(ns.db.ahSource, "gft"); eq(Pr.Source(), "gft"); eq(Pr.AuctionPrice(10), 700); eq(ns.Session.Stats().items, 700)
  visit(); eq(asked, 2, "GFT scanne lui-même")
  UI.sourceBtns.auctionator.scripts.OnEnter(UI.sourceBtns.auctionator)
  UI.sourceBtns.auctionator.scripts.OnClick(); eq(Pr.Source(), "auctionator"); eq(ns.Session.Stats().items, 1000)
  -- sans Auctionator : GFT, et le bouton l'explique
  ns = boot({ noAuctionator = true, db = ns.db, t = W.t }); eq(ns.Prices.Source(), "gft")
  ns.UI.ToggleOptions(); ns.UI.sourceBtns.auctionator.scripts.OnClick(); assert(chatHas("pas installé")); eq(ns.db.ahSource, "auctionator")
  eq(ns.Prices.AuctionPrice(10), 700)
  _G.C_AuctionHouse = nil
end)

test("HV : scan lancé par un autre addon lu aussi, scan refusé non compté", function()
  local auctions, asked = { { 10, 2, 1800 } }, 0
  _G.C_AuctionHouse = {
    ReplicateItems = function() asked = asked + 1 end,
    GetNumReplicateItems = function() return #auctions end,
    GetReplicateItemInfo = function(i) local a = auctions[i + 1]; return "x", 1, a[2], 1, true, 1, "", 0, 0, a[3], 0, false, "", "", "", 0, a[1], false end,
  }
  local ns = boot({ noAuctionator = true })
  local Pr, other = ns.Prices, _G.C_AuctionHouse
  local function flush() for _ = 1, 3 do flushAfters() end end
  W.items[10] = { name = "Soie", sell = 150 }
  -- loin de l'HV : rien à lire
  fire("REPLICATE_ITEM_LIST_UPDATE"); eq(Pr.AuctionPrice(10), nil)
  -- un autre addon demande le scan à l'ouverture : GFT n'en demande pas un second et lit la liste, une seule fois
  fire("AUCTION_HOUSE_SHOW"); other.ReplicateItems(); eq(asked, 1); flush(); eq(asked, 1, "pas de second scan")
  ns.Commands.Handle("scan"); eq(asked, 1); assert(chatHas("un autre addon scanne")); assert(Pr.ScanText():find("en cours", 1, true))
  fire("REPLICATE_ITEM_LIST_UPDATE"); flush(); eq(Pr.AuctionPrice(10), 900); assert(chatHas("scan d'un autre addon"))
  auctions[1][3] = 1000; fire("REPLICATE_ITEM_LIST_UPDATE"); flush(); eq(Pr.AuctionPrice(10), 900, "même liste annoncée deux fois")
  eq(math.ceil(Pr.ScanWait() / 60), 15, "le scan permis est utilisé"); fire("AUCTION_HOUSE_CLOSED")
  -- refusé par le jeu : pas compté comme fait, nouvel essai après 5 min
  wait(901); local before = ns.db.scanAt
  fire("AUCTION_HOUSE_SHOW"); flush(); eq(asked, 2); fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
  assert(chatHas("scan refusé")); eq(ns.db.scanAt, before); eq(Pr.ScanWait(), 300); eq(Pr.scan, nil)
  fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED"); eq(Pr.ScanWait(), 300)
  -- la liste arrive quand même : lue
  wait(70); fire("REPLICATE_ITEM_LIST_UPDATE"); flush(); eq(Pr.AuctionPrice(10), 500); fire("AUCTION_HOUSE_CLOSED")
  -- aucune réponse en 3 min : pareil qu'un refus
  wait(901); before = ns.db.scanAt; fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 3)
  wait(200); flushAfters(); eq(Pr.scan, nil); eq(ns.db.scanAt, before)
  fire("AUCTION_HOUSE_CLOSED"); wait(301)
  -- HV fermé avant la réponse : pas compté non plus
  fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 4); fire("AUCTION_HOUSE_CLOSED"); assert(chatHas("fermé trop tôt")); eq(ns.db.scanAt, before)
  _G.C_AuctionHouse = nil
end)

test("HV : bouton Scanner dans les options, sans autre addon", function()
  local ns = boot({ noAuctionator = true })
  local UI = ns.UI
  W.items[10] = { name = "Soie", sell = 150 }
  local auctions, asked = { { 10, 2, 1800 } }, 0
  _G.C_AuctionHouse = {
    ReplicateItems = function() asked = asked + 1 end,
    GetNumReplicateItems = function() return #auctions end,
    GetReplicateItemInfo = function(i) local a = auctions[i + 1]; return "x", 1, a[2], 1, true, 1, "", 0, 0, a[3], 0, false, "", "", "", 0, a[1], false end,
  }
  ns.db.autoScan = false
  UI.ToggleOptions(); assert(UI.scanBtn.shown ~= false and UI.autoScanBtn)
  UI.scanBtn.scripts.OnClick(); assert(chatHas("ouvre d'abord")); eq(asked, 0)
  assert(UI.scanBtn.scripts.OnEnter); UI.scanBtn.scripts.OnEnter(UI.scanBtn)
  fire("AUCTION_HOUSE_SHOW"); flushAfters(); eq(asked, 0, "auto coupé")
  UI.scanBtn.scripts.OnClick(); eq(asked, 1); fire("REPLICATE_ITEM_LIST_UPDATE"); for _ = 1, 3 do flushAfters() end
  eq(ns.Prices.AuctionPrice(10), 900); assert(ns.Prices.ScanText():find("1 prix", 1, true) and ns.Prices.ScanText():find("15 min", 1, true), ns.Prices.ScanText())
  UI.scanBtn.scripts.OnClick(); assert(chatHas("prochaine lecture possible")); eq(asked, 1)
  UI.autoScanBtn.scripts.OnClick(); eq(ns.db.autoScan, true)
  fire("AUCTION_HOUSE_CLOSED"); _G.C_AuctionHouse = nil
end)

test("prix : règles par qualité dans les options, en-têtes HV / PNJ cliquables", function()
  local ns = boot()
  local Pr, UI = ns.Prices, ns.UI
  W.items[20] = { name = "Cuir léger", sell = 50, class = 7 }
  W.items[21] = { name = "Épée courte", sell = 400, class = 2 }
  W.items[22] = { name = "Bottes vertes", sell = 500, class = 4, quality = 2 }
  W.ah[20], W.ah[21], W.ah[22] = 300, 1000, 3000
  local function value(id) local e = { id = id }; Pr.Refresh(e); return (Pr.UnitValue(e)) end
  eq(Pr.Group({ id = 20, quality = 1 }), "mats"); eq(Pr.Group({ id = 21, quality = 1 }), "white"); eq(Pr.Group({ id = 22, quality = 2 }), "green")
  eq(value(20), 300); eq(value(21), 1000); eq(value(22), 3000)
  UI.Create(); UI.ToggleOptions()
  UI.ruleBtns.white.scripts.OnClick(); eq(ns.db.priceRules.white, "ah")
  UI.ruleBtns.white.scripts.OnClick(); eq(ns.db.priceRules.white, "vendor"); eq(value(21), 400, "équipement blanc au PNJ")
  UI.modeBtns.vendor.scripts.OnClick(); eq(ns.db.priceMode, "vendor")
  UI.ruleBtns.mats.scripts.OnClick(); eq(value(20), 300, "matériaux à l'HV malgré le mode PNJ"); eq(value(22), 500)
  UI.ruleBtns.white.scripts.OnClick(); eq(ns.db.priceRules.white, nil, "retour à Défaut")
  -- en-têtes de la liste du butin
  UI.lootCheck.hvBtn.scripts.OnClick(); eq(ns.db.priceMode, "ah"); eq(value(22), 3000)
  UI.lootCheck.hvBtn.scripts.OnClick(); eq(ns.db.priceMode, "auto")
  UI.lootCheck.pnjBtn.scripts.OnClick(); eq(ns.db.priceMode, "vendor"); assert(UI.modeBtns.vendor.tinted)
end)

test("à l'écran : fil de butin, chronos de combat et de récolte, minicarte, options", function()
  _G.Minimap = _G.Minimap or (function() local m = _G.CreateFrame("Frame"); m:SetSize(140, 140); return m end)()
  local clock = 1000
  -- annonce de butin du jeu (cadre « objet obtenu »)
  local toast = _G.CreateFrame("Frame")
  _G.LootAlertSystem = { alertFramePool = { EnumerateActive = function() local done; return function() if not done then done = true; return toast end end end } }
  _G.LootAlertSystem.ShowAlert = function() toast:Show() end
  local ns = boot()
  _G.GetTime = function() return clock end
  local H, UI, S = ns.Hud, ns.UI, ns.Session
  local function tick(dt) clock = clock + dt; H.clock.scripts.OnUpdate(H.clock) end
  W.items[30] = { name = "Cuir léger", sell = 50 }
  W.items[31] = { name = "Lin", sell = 10 }
  W.ah[30] = 300
  S.Start()
  fire("CHAT_MSG_LOOT", lootMsg(30, 2)); eq(#H.feed, 1); eq(H.feedFrame.rows[1].shown, true)
  -- colonnes HV et PNJ : prix totaux de ce qui est ramassé, la retenue en doré
  local r1 = H.feedFrame.rows[1]
  eq(plain(r1.hv.text), "6pa"); eq(plain(r1.pnj.text), "1pa"); eq(r1.hv.textColor[1], ns.Theme.gold[1]); eq(H.feedFrame.head.shown, true)
  -- l'annonce du jeu est masquée tant que le fil est actif
  _G.LootAlertSystem:ShowAlert(); eq(toast.shown, false, "annonce du jeu masquée")
  ns.Commands.Handle("fil jeu"); eq(ns.db.hideToasts, false); _G.LootAlertSystem:ShowAlert(); eq(toast.shown, true); ns.Commands.Handle("fil jeu")
  assert(H.feedFrame.rows[1].text.text:find("2× ", 1, true) and H.feedFrame.rows[1].text.text:find("Cuir léger", 1, true), H.feedFrame.rows[1].text.text)
  fire("CHAT_MSG_LOOT", lootMsg(31, 1)); fire("CHAT_MSG_LOOT", lootMsg(30, 1))
  eq(#H.feed, 2, "même objet : une seule ligne"); assert(H.feed[1].text:find("3× ", 1, true), H.feed[1].text)
  S.AddMoney(250); eq(H.feed[1].key, "money"); S.AddMoney(250); eq(H.feed[1].copper, 500); eq(#H.feed, 3)
  tick(4); eq(#H.feed, 3); tick(3); eq(#H.feed, 0, "effacé après la durée + le fondu"); eq(H.feedFrame.rows[1].shown, false)
  ns.Commands.Handle("fil"); eq(ns.db.feed, false); S.AddMoney(100); eq(#H.feed, 0); ns.Commands.Handle("fil")
  -- chronos : coupés par défaut
  fire("PLAYER_REGEN_DISABLED"); eq(H.combat.state, nil)
  ns.Commands.Handle("chrono combat"); ns.Commands.Handle("chrono recolte"); eq(ns.db.combatTimer, true); eq(ns.db.gatherTimer, true)
  fire("PLAYER_REGEN_DISABLED"); tick(12.3456); eq(H.combat.text.text, "00:12.345"); eq(H.combat.shown, true)
  fire("PLAYER_REGEN_ENABLED"); tick(1); eq(H.combat.text.text, "00:12.345", "temps figé à la sortie"); tick(5); eq(H.combat.shown, false)
  fire("UNIT_SPELLCAST_START", "player", "x", 8613); tick(1.5); eq(H.gather.text.text, "00:01.500")
  fire("UNIT_SPELLCAST_STOP", "player"); tick(10); eq(H.gather.shown, false)
  fire("UNIT_SPELLCAST_START", "player", "x", 133); eq(H.gather.state, nil, "autre sort : rien")
  -- placer : cadres visibles, glisser, position gardée
  ns.Commands.Handle("placer"); eq(H.editing, true); eq(H.combat.edit.shown, true); assert(#H.feed > 0)
  H.feedFrame.GetCenter = function() return 900, 500 end; _G.UIParent.GetCenter = function() return 800, 400 end
  H.feedFrame.edit.scripts.OnDragStop(); eq(ns.db.hudPos.feed[2], 100); eq(ns.db.hudPos.feed[3], 100)
  ns.Commands.Handle("placer"); eq(H.editing, nil); eq(#H.feed, 0); eq(H.combat.shown, false)
  -- minicarte
  eq(H.mapButton.shown, true); ns.Commands.Handle("minicarte"); eq(H.mapButton.shown, false); ns.Commands.Handle("minicarte"); eq(H.mapButton.shown, true)
  H.mapButton.scripts.OnClick(H.mapButton, "RightButton"); eq(UI.options.shown, true)
  _G.Minimap.shown = false; H.PlaceMinimapButton(); eq(H.mapButton.shown, true, "minicarte cachée par un autre addon : bouton libre")
  eq(H.mapButton.points[1][2], _G.UIParent); _G.Minimap.shown = true
  -- options : second volet
  eq(UI.hudBtns.feed.text, "On"); UI.hudBtns.feed.scripts.OnClick(); eq(ns.db.feed, false); eq(UI.hudBtns.feed.text, "Off")
  UI.feedTimeBtn.scripts.OnClick(); eq(ns.db.feedTime, 8); UI.placeBtn.scripts.OnClick(); eq(H.editing, true); UI.placeBtn.scripts.OnClick()
  assert(H.settingsPanel); _G.GetTime = function() return W.t end; _G.LootAlertSystem = nil
end)

test("HV avec Auctionator : le prix le plus récent gagne, mis à jour au scan, vieux prix en gris", function()
  local ns = boot()
  local SHARD = 11178
  W.items[SHARD] = { name = "Gros éclat irradiant", sell = 1 }
  W.ah[SHARD] = 18999; W.ahAge = { [SHARD] = 1 } -- scan complet d'hier
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(SHARD, 2))
  eq(ns.Session.Stats().items, 2 * 18999)
  -- recherche à l'HV aujourd'hui : GFT voit 1 po 55, plus récent qu'Auctionator
  _G.C_AuctionHouse = { GetBrowseResults = function() return { { itemKey = { itemID = SHARD }, minPrice = 15595 } } end }
  fire("AUCTION_HOUSE_SHOW"); fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  local p, age = ns.Prices.AuctionPrice(SHARD); eq(p, 15595); eq(age, 0)
  -- Auctionator rescanne aujourd'hui : même jour, Auctionator ; la session suit tout de suite
  W.ah[SHARD], W.ahAge[SHARD] = 13972, 0; W.onAuctionatorScan()
  eq(ns.Prices.AuctionPrice(SHARD), 13972); eq(ns.Session.Stats().items, 2 * 13972)
  -- trois jours plus tard, sans rien revoir : prix en gris dans la liste
  wait(3 * 86400); W.ahAge[SHARD] = 3; ns.Session.RefreshPrices()
  local row = ns.UI.LootRows()[1]
  assert(row.middle:find("|cff", 1, true) and not row.middle:find("|cffffd700", 1, true), row.middle)
  eq(ns.Session.Get().items[SHARD].ahAge, 3)
  _G.C_AuctionHouse = nil
end)

test("donjon : un rare trouvé scintille jusqu'à sa mort, même aperçu parmi plusieurs candidats", function()
  local ns = dungeonSetup()
  local UI, D = ns.UI, ns.Dungeon
  _G.UnitClassification = function(u) return W.units[u] and W.units[u].class end
  _G.UnitLevel = function(u) return W.units[u] and W.units[u].level end
  go(ZF); UI.SetSize("normal")
  local function shines(id) UI.Refresh(); for _, c in ipairs(UI.cells) do if c.entry and c.entry.id == id then return c.pulse.playing == true, c.pulse.plays end end end
  eq(shines("Zerillis"), false)
  W.units.target = { class = "rareelite", level = 45, name = SECRET, guid = SECRET }; fire("PLAYER_TARGET_CHANGED")
  eq(shines("Zerillis"), true); eq(shines("Sandarr Dunereaver"), true); eq(shines("Dustwraith"), false); eq(shines("Antu'sul"), false)
  eq(select(2, shines("Zerillis")), 1, "pas relancé à chaque dessin")
  W.lockdown = true; D.MarkKilled("Zerillis"); eq(shines("Zerillis"), false, "mort, même en combat"); eq(shines("Sandarr Dunereaver"), false, "ce n'était pas lui"); W.lockdown = false
  D.found.Dustwraith = true; eq(shines("Dustwraith"), true); D.Revive(); eq(shines("Dustwraith"), false)
end)

-- Chaque rare de chaque donjon, vu de toutes les façons, dans toutes les conditions.
test("donjon : tous les rares scintillent quand on les croise, et passent morts", function()
  local ns = dungeonSetup()
  local UI, D, B = ns.UI, ns.Dungeon, ns.Bosses
  _G.UnitClassification = function(u) return W.units[u] and W.units[u].class end
  _G.UnitLevel = function(u) return W.units[u] and W.units[u].level end
  _G.UnitPowerType = function(u) return W.units[u] and W.units[u].power end
  _G.UnitIsPlayer = function() return false end
  UI.SetSize("normal")
  local function fresh(d, wing, power)
    go(nil); ns.char.instance = nil; W.units = {}; W.room = nil; D.spotted, D.found, D.unsure = {}, {}, nil
    go({ name = d.key, map = d.map }); if wing then ns.char.instance.key = d.key end
    B.powerOK = nil; UI.Refresh()
    if power then W.units.nameplate9 = { class = "elite", level = 1, power = 1 }; fire("NAME_PLATE_UNIT_ADDED", "nameplate9"); eq(B.powerOK, true) end
  end
  local function cell(id) UI.Refresh(); for _, c in ipairs(UI.cells) do if c.entry and c.entry.id == id and c.shown ~= false then return c end end end
  local function lights(b, why) assert(D.spotted[b[1]] or D.found[b[1]], why); local c = cell(b[1]); if c then eq(c.pulse.playing, true, why) end end
  local function dark(b, why) assert(not D.spotted[b[1]] and not D.found[b[1]], why); local c = cell(b[1]); if c then assert(not c.pulse.playing, why) end end
  local SEE = {
    target = function() fire("PLAYER_TARGET_CHANGED") end, mouseover = function() fire("UPDATE_MOUSEOVER_UNIT") end,
    nameplate1 = function() fire("NAME_PLATE_UNIT_ADDED", "nameplate1") end, party1target = function() fire("UNIT_TARGET", "party1") end,
  }
  local count, cells = 0, 0
  for _, d in ipairs(ns.DUNGEONS) do for _, b in ipairs(d.bosses) do if b.rare then
    count = count + 1
    for _, wing in ipairs({ true, false }) do for _, power in ipairs({ true, false }) do
      local why = d.key .. " " .. b[1] .. (wing and " aile" or "") .. (power and " énergie" or "")
      if b.plain then
        fresh(d, wing, power); fire("ENCOUNTER_START", b.e[1], "x"); lights(b, why); bossKill(b.e[1], "x"); assert(D.Killed(b[1]), why); dark(b, why)
      else
        for _, level in ipairs({ b.lv or 60, b.lv2 or b.lv or 60, 99, SECRET }) do
          for unit, see in pairs(SEE) do
            fresh(d, wing, power); W.units[unit] = { name = SECRET, guid = SECRET, class = "rareelite", level = level, power = b.pw or 0 }
            see(); lights(b, why .. " " .. unit)
            if cell(b[1]) then cells = cells + 1 end
          end
          -- il meurt sous nos yeux : noté mort, ou la question est posée ; le butin tranche toujours
          fresh(d, wing, power); W.units.target = { name = SECRET, guid = SECRET, class = "rareelite", level = level, power = b.pw or 0 }
          SEE.target(); W.units.target.dead = true; fire("UNIT_HEALTH", "target")
          assert(D.Killed(b[1]) or D.unsure or b.e, why .. " mort");
          D.OnLootSource("Creature-0-5250-209-77-" .. b.npcs[1] .. "-00001234"); assert(D.Killed(b[1]), why .. " butin"); dark(b, why .. " mort")
        end
      end
    end end
  end end end
  eq(count, 41); assert(cells > 300, cells)
  -- les deux boss normaux au portrait argenté : séparés par l'énergie
  local by = {}; for _, d in ipairs(ns.DUNGEONS) do for _, b in ipairs(d.bosses) do by[b[1]] = { d, b } end end
  local function pair(rare, boss)
    local d, r, n = by[rare][1], by[rare][2], by[boss][2]
    eq(r.lv, n.lv); assert(r.pw ~= n.pw)
    fresh(d, true, true); W.units.target = { class = "rareelite", level = n.lv, power = n.pw }; SEE.target(); dark(r, boss .. " n'est pas " .. rare)
    W.units.target = { class = "rareelite", level = r.lv, power = r.pw }; SEE.target(); lights(r, rare)
    W.units.target.dead = true; fire("UNIT_HEALTH", "target"); assert(D.Killed(rare)); eq(D.Killed(boss), nil)
    -- énergie illisible, boss tué avant : le rare est quand même vu, et sa mort aussi
    fresh(d, true, false); bossKill(n.e[1], "x"); wait(60); W.units.target = { class = "rareelite", level = r.lv }; SEE.target(); lights(r, rare)
  end
  pair("Crystal Fang", "Urok Doomhowl"); pair("Skul", "Timmy the Cruel")
  W.units = {}; fresh(by["Crystal Fang"][1], true, false); bossKill(271, "Urok"); wait(60)
  W.units.target = { class = "rareelite", level = 60 }; SEE.target(); W.units.target.dead = true; fire("UNIT_HEALTH", "target"); assert(D.Killed("Crystal Fang"), "mort vue")
  -- tué, sorti, instance réinitialisée sans message : revu vivant, il scintille
  wait(10); go(nil); wait(30); go({ name = "LowerBlackrockSpire", map = 229 }); wait(5)
  B.powerOK = true; W.units.target = { class = "rareelite", level = 60, power = 1 }; SEE.target(); eq(D.Killed("Crystal Fang"), nil); eq(D.spotted["Crystal Fang"], true)
end)

test("donjon : rares qui partagent un spawn, la lueur s'arrête pour les deux", function()
  local ns = dungeonSetup()
  local UI, D, B = ns.UI, ns.Dungeon, ns.Bosses
  _G.UnitClassification = function(u) return W.units[u] and W.units[u].class end
  _G.UnitLevel = function(u) return W.units[u] and W.units[u].level end
  local names = {}
  for _, d in ipairs(ns.DUNGEONS) do for _, b in ipairs(d.bosses) do if b.rare then names[b[1]] = { boss = b } end end end
  local n = 0
  for _, e in pairs(names) do for _, m in ipairs(B.Mates(e)) do n = n + 1; assert(names[m], m) end end
  eq(n, 8, "noms justes")
  go({ name = "Pic Rochenoire", map = 229 }); ns.char.instance.key = "LowerBlackrockSpire"; UI.SetSize("normal"); UI.Refresh()
  local LORD, MAGUS, BUTCHER, GUARD = "Spirestone Battle Lord", "Spirestone Lord Magus", "Spirestone Butcher", "Burning Felguard"
  local e = {}; for _, r in ipairs(D.List().rares) do e[r.boss[1]] = r end
  local function see(level, dead) W.units.target = { class = "rareelite", level = level, dead = dead, name = SECRET, guid = SECRET }; fire("PLAYER_TARGET_CHANGED"); UI.Refresh() end
  local function lit() local out = {}; for k, r in pairs(e) do if D.spotted[r.id] or D.found[r.id] then out[#out + 1] = k end end table.sort(out); return table.concat(out, ",") end
  see(58); eq(lit(), LORD .. "," .. MAGUS)
  see(57); eq(lit(), table.concat({ GUARD, LORD, BUTCHER, MAGUS }, ","))
  D.MarkKilled(e[MAGUS].kill); eq(lit(), GUARD .. "," .. BUTCHER, "les deux s'éteignent, les autres restent")
  D.MarkKilled(e[BUTCHER].kill); eq(lit(), "", "niveaux 56-57 et 57 se chevauchent")
  -- trouvé : l'autre n'est plus signalé, même en recroisant le rare
  D.Revive(); see(58); D.found[e[LORD].id] = true; B.OnExactTarget(e[LORD]); eq(lit(), LORD); see(58); eq(lit(), LORD)
  -- cadavre sans savoir lequel : plus de lueur, la question reste
  D.Revive(); see(58); see(58, true); eq(lit(), ""); eq(D.unsure, true)
  UI.targets[1].scripts.OnEnter(UI.targets[1])
end)

-- Exécute une macro comme le jeu. near[nom] = true : monstre à portée.
local function runMacro(text, near)
  for line in text:gmatch("[^\n]+") do
    local cmd, arg = line:match("^(/%a+)%s*(.*)$")
    if cmd == "/stopmacro" then if W.lockdown then return end
    elseif cmd == "/cleartarget" then W.units.target = nil
    elseif cmd == "/targetexact" then if near[arg] then W.units.target = { name = SECRET, guid = SECRET, real = arg }; W.last = W.units.target end
    elseif cmd == "/targetlasttarget" then W.units.target = W.last
    elseif cmd == "/click" then
      local needs = arg:match("^%[.-%]") or ""
      local name, n = arg:sub(#needs + 1):match("^(%S+)%s*(%d*)$")
      local b = assert(_G[name], line)
      if needs == "" or W.units.target then
        if b.attr.type == "raidtarget" then W.marked = W.units.target.real end
        if b.attr.type == "macro" or b.attr.macrotext1 then runMacro(b.attr.macrotext1 or b.attr.macrotext, near) end
        if needs ~= "" and b.scripts.PostClick then b.scripts.PostClick(b, n ~= "" and n or "LeftButton", false) end
      end
    else error("commande interdite : " .. line) end
  end
end

test("donjon : Chercher les rares essaie tout, marque, garde la cible, jamais en combat", function()
  local ns = dungeonSetup()
  local UI, D = ns.UI, ns.Dungeon
  local function search(near)
    UI.find.scripts.PreClick(UI.find, "LeftButton"); runMacro(UI.find.attr.macrotext1, near)
    UI.find.scripts.PostClick(UI.find, "LeftButton", false); flushAfters()
  end
  go({ name = "Pic Rochenoire", map = 229 }); ns.char.instance.key = "LowerBlackrockSpire"; UI.SetSize("normal"); UI.Refresh()
  local rares = D.List().rares
  eq(#rares, 7); eq(UI.find.shown, true); eq(UI.loupe.shown, true); assert(#UI.finds >= 3)
  for _, b in ipairs(UI.finds) do assert(#b.attr.macrotext1 <= 255, b.attr.macrotext1) end
  local a, z = D.BossName(rares[2].boss), D.BossName(rares[7].boss)
  search({}); assert(UI.info:find("Aucun rare", 1, true)); eq(W.units.target, nil)
  local old = { name = SECRET, guid = SECRET, real = "vieux" }; W.units.target, W.last = old, old
  search({}); eq(W.units.target, old, "cible d'avant rendue"); eq(W.marked, nil, "jamais de crâne sur autre chose")
  search({ [a] = true }); eq(W.units.target.real, a); eq(W.marked, a); assert(UI.info:find(a, 1, true))
  eq(D.found[rares[2].id], true); eq(D.found[rares[7].id], nil)
  search({ [a] = true, [z] = true }); eq(D.found[rares[2].id] and D.found[rares[7].id], true); eq(W.units.target.real, z)
  W.lockdown = true; search({ [a] = true }); eq(W.units.target.real, z, "combat : rien ne change"); assert(UI.info:find("hors combat", 1, true)); W.lockdown = false
  UI.find.scripts.OnEnter(UI.find); UI.find.scripts.OnLeave(UI.find)
  runMacro(UI.targets[2].attr.macrotext1, { [D.BossName(UI.targets[2].entry.boss)] = true }); eq(W.marked, D.BossName(UI.targets[2].entry.boss), "clic sur un portrait : crâne")
  D.Revive(); eq(next(D.found), nil)
  -- petite fenêtre : toujours là ; en combat, changer d'onglet puis revenir par l'onglet Boss
  UI.frame:SetSize(321, 347); UI.Layout(); UI.Refresh(); eq(UI.find.shown, true, "petite fenêtre")
  W.lockdown = true; UI.dungeonTabs.loot.scripts.OnClick(); eq(UI.loupe.shown, false); UI.find.scripts.PostClick(UI.find, "LeftButton", false); eq(UI.DungeonTab(), "bosses"); W.lockdown = false
  UI.dungeonTabs.loot.scripts.OnClick(); eq(UI.targetRoot.shown, false, "autre onglet : clic normal"); UI.dungeonTabs.bosses.scripts.OnClick(); eq(UI.targetRoot.shown, true)
  -- arrêté / en pause : plus jamais sous « Reset GFT »
  ns.Session.In("dungeon", ns.Session.Start); wait(30); ns.Session.In("dungeon", ns.Session.Pause); UI.Refresh(); eq(UI.state.text, ""); assert(UI.stats.count.text:find("en pause", 1, true))
  ns.Session.In("dungeon", ns.Session.Cancel); UI.Refresh(); eq(UI.state.text, ""); assert(UI.stats.count.text:find("arrêté", 1, true))
  go(nil); UI.SetView("dungeon"); UI.Refresh()
  eq(UI.loupe.shown, false, "dehors : rien à chercher"); eq(UI.targetRoot.shown, false)
  UI.SetSize("normal")
  -- les 35 donjons : toutes les macros tiennent, le bouton n'apparaît que s'il y a un rare
  for _, d in ipairs(ns.DUNGEONS) do
    go(nil); ns.char.instance = nil; go({ name = d.key, map = d.map }); ns.char.instance.key = d.key; UI.Refresh()
    local n = #UI.FindMacros(D.List().rares)
    for _, t in ipairs(UI.FindMacros(D.List().rares)) do assert(#t <= 255, d.key) end
    if #UI.cells > 0 then eq(UI.find.shown, n > 0, d.key) end
  end
end)

test("donjon : propre dehors, la flèche ouvre tous les donjons sans toucher au suivi", function()
  local ns = boot()
  local UI, D, S = ns.UI, ns.Dungeon, ns.Session
  local function shown() local n = 0; for _, c in ipairs(UI.cells) do if c.shown ~= false and c.entry then n = n + 1 end end return n end
  local function row(key) for i, r in ipairs(UI.dungeons.data) do if r.key == key then return r, i end end end
  UI.frame:SetSize(321, 347); UI.SetView("dungeon"); UI.Layout(); UI.Refresh()
  eq(shown(), 0); eq(UI.stats.place.text, "Aucun donjon en cours")
  -- ouvrir, déplier un donjon, un boss ; une seule chose dépliée à la fois
  UI.arrow.scripts.OnClick(); eq(UI.dungeons.shown, true); eq(#UI.dungeons.data, #ns.DUNGEONS); eq(shown(), 0, "la fenêtre ne change pas")
  eq(UI.dungeons.data[1].key, "Ragefire"); eq(row("LowerBlackrockSpire").left, "Pic Rochenoire - inférieur"); eq(plain(row("LowerBlackrockSpire").right), "56-60")
  for _, d in ipairs(ns.DUNGEONS) do
    assert(type(ns.MAP_ICONS[d.map][1]) == "number" and #ns.MAP_NAMES[d.map] == 2, d.key)
    row(d.key).click(); local list = D.ListOf(d.key); eq(#UI.dungeons.data, #ns.DUNGEONS + #list.rares + #list.bosses, d.key)
    for _, e in ipairs(list.bosses) do row(e).click(); assert(#UI.dungeons.data > #ns.DUNGEONS + #list.rares + #list.bosses, e.id); local y = UI.dungeons.scroll.bar:GetValue(); assert(y >= 0 and y <= UI.dungeons.scroll.range) end
  end
  local last = UI.dungeons.open; row(last).click(); eq(#UI.dungeons.data, #ns.DUNGEONS, "recliquer replie")
  for _, r in ipairs(UI.dungeons.rows) do if r.shown then eq(r.disc and r.disc.shown or false, false, "plus de portrait sur une ligne de donjon") end end
  -- un seul panneau à la fois
  UI.ToggleOptions(); eq(UI.dungeons.shown, false); UI.arrow.scripts.OnClick(); eq(UI.options.shown, false); eq(UI.dungeons.shown, true)
  -- en donjon, même en combat : le suivi et les portraits ne bougent pas
  go(ZF); UI.Refresh(); local zf = shown(); assert(zf > 0); eq(UI.targetsShown, true); eq(row("Zul'Farrak").color, ns.Theme.violet, "donjon en cours")
  _G.InCombatLockdown = function() return W.lockdown == true end
  W.lockdown = true; row("Ragefire").click(); bossKill(596, "Theka"); UI.Refresh(); eq(D.Progress(), 1); eq(shown(), zf); eq(UI.dungeons.open, "Ragefire"); W.lockdown = false
  UI.ToggleBossLoot(UI.cells[1].entry); eq(UI.dungeons.shown, false); eq(UI.lootFrame.shown, true); UI.arrow.scripts.OnClick(); eq(UI.lootFrame.shown, false)
  -- dehors en plein run : nom et boss tués restent, plus de portraits ; retour : toujours mort
  S.In("dungeon", S.Start); wait(30); go(nil); UI.SetView("dungeon"); UI.Refresh(); eq(shown(), 0); eq(UI.targetRoot.shown, false); eq(UI.stats.place.text, "Zul'Farrak"); assert(UI.stats.count.text:find("1 / 7 boss", 1, true))
  go(ZF); UI.Refresh(); eq(shown(), zf); eq(D.Progress(), 1)
  -- anglais, autre onglet, fermeture avec GPH
  _G.GetLocale = function() return "enUS" end; UI.SetLang("en"); UI.SetView("farm"); eq(row("Ragefire").left, "Ragefire Chasm"); eq(UI.dungeons.title.text, "Dungeons")
  UI.Hide(); eq(UI.dungeons.shown, false); UI.Show(); eq(UI.dungeons.shown, false); UI.arrow.scripts.OnClick(); UI.arrow.scripts.OnClick(); eq(UI.dungeons.shown, false)
end)

test("langue : tout est traduit, anglais hors client français, choix dans les options", function()
  local ns = boot()
  local function spec(x) local t = {}; for c in x:gsub("%%%%", ""):gmatch("%%[%-%d%.]*%a") do t[#t + 1] = c end return table.concat(t) end
  for a, b in pairs(ns.EN) do
    if not a:find("%%H") then eq(spec(b), spec(a), a) end
    eq(b:match("%s*$"), a:match("%s*$"), a); assert(not b:find("[\128-\255]"), b)
  end
  for _, f in ipairs({ "Core", "Prices", "Pools", "Dungeon", "Alerts", "Junk", "Theme", "UI", "DungeonUI", "Hud", "Detail", "Rares", "Commands", "Session", "Supplies", "Trade", "Craft", "CraftUI", "Disenchant", "Kills", "Loot", "Bosses", "Welcome" }) do
    local h = assert(io.open(ADDON_DIR .. f .. ".lua")); local text = h:read("a"); h:close()
    for k in text:gmatch('[^%w_][LK]"(.-[^\\])"') do
      local v = assert(load('return "' .. k .. '"'))(); assert(ns.EN[v], f .. " : " .. k)
    end
  end
  for _, d in ipairs(ns.DUNGEONS) do assert(not d.wing or ns.EN[d.wing], d.wing) end
  for _, c in ipairs(ns.Session.CATS) do for _, k in ipairs({ "label", "title", "action", "actions" }) do assert(ns.EN[c[k]], c[k]) end end
  eq(ns.Lang(), "fr"); eq(ns.ZoneText("Pic Rochenoire - inférieur"), "Pic Rochenoire - inférieur")
  local reloads = 0
  _G.ReloadUI = function() reloads = reloads + 1 end
  ns.UI.ToggleOptions(); ns.UI.langBtns.en.scripts.OnClick(); eq(reloads, 0, "en direct"); eq(ns.db.lang, "en")
  local function noAccent(list) for _, f in ipairs(list) do if type(f.text) == "string" and f.text ~= "Français" then assert(not f.text:find("\195"), f.text) end end end
  noAccent(W.frames); for _, x in ipairs({ ns.UI.cancelBtn, ns.UI.views.dungeon.label, ns.UI.lootCheck.label, ns.UI.gphCard.label, ns.UI.bossPane.rares }) do assert(ns.EN and x.text ~= "" and not x.text:find("[\128-\255]"), x.text) end
  eq(ns.UI.cancelBtn.text, "Cancel"); eq(ns.UI.views.dungeon.label.text, "Dungeon"); eq(ns.UI.startBtn.text, "Start")
  ns.UI.langBtns.fr.scripts.OnClick(); eq(ns.UI.cancelBtn.text, "Annuler"); ns.UI.langBtns.en.scripts.OnClick()
  ns = boot({ db = ns.db, t = W.t }); eq(ns.Lang(), "en"); eq(ns.UI.startBtn.text, "Start"); eq(ns.ZoneText("Pic Rochenoire - inférieur"), "Blackrock Spire - Lower")
  ns.Commands.Handle("help"); ns.Commands.Handle("stats"); ns.Commands.Handle("debug"); ns.Commands.Handle("etat"); ns.Commands.Handle("large"); ns.UI.SetView("dungeon"); ns.UI.ToggleOptions()
  for _, m in ipairs(W.chat) do assert(not m:find("[\128-\255]"), m) end
  for _, f in ipairs(W.frames) do if type(f.text) == "string" and f.text ~= "Français" then assert(not f.text:find("\195"), f.text) end end
  eq(boot({ locale = "deDE" }).Lang(), "en"); eq(boot({ locale = "deDE", db = { lang = "fr" } }).Lang(), "fr")
  _G.ReloadUI = nil
  -- chaque commande de l'aide anglaise existe, avec ses choix
  ns = boot({ locale = "enUS" }); ns.Commands.Handle("help"); local help, n = {}, 0
  for _, m in ipairs(W.chat) do for c in m:gmatch("/gft (%a+)") do help[c] = true end end
  for c in pairs(help) do
    W.chat = {}; if c ~= "reset" then ns.Commands.Handle(c) end; n = n + 1
    assert(not chatHas("commands:"), "commande inconnue : " .. c)
  end
  assert(n >= 25, n)
  for _, k in ipairs({ "modern", "classic", "holo", "class", "faction", "murloc", "goblin", "scourge" }) do ns.Commands.Handle("theme " .. k); eq(ns.db.theme, k) end
end)

test("langue : client français, addon en anglais, le nom du donjon réinitialisé est en anglais", function()
  local ns = dungeonSetup({ db = { lang = "en" } })
  local tip = {}
  go({ name = "Pic Rochenoire", map = 229 }); fire("PLAYER_REGEN_DISABLED"); wait(300); go(nil)
  fire("CHAT_MSG_SYSTEM", "Pic Rochenoire a été réinitialisé.")
  assert(chatHas("Blackrock Spire reset: 4 of 5 resets left")); assert(not chatHas("Rochenoire"))
  _G.GameTooltip.AddDoubleLine = function(_, a) tip[#tip + 1] = a end
  ns.UI.ResetTooltip(ns.UI.resetBar); assert(table.concat(tip, "|"):find("Blackrock Spire", 1, true), table.concat(tip, "|"))
end)

test("langue : donjons, ailes et boss suivent la langue de l'addon, le ciblage garde le nom du jeu", function()
  local ns = boot()  -- client français
  local D, n = ns.Dungeon, 0
  ns.db.lang = "en"
  for _, d in ipairs(ns.DUNGEONS) do
    local name = ns.ZoneText(D.NameOf(d.key))
    eq(name:find("[\128-\255]"), nil, name)
    for _, b in ipairs(d.bosses) do
      eq(D.BossLabel(b), b[1])
      if b.fr then eq(D.BossName(b), b.fr, "ciblage"); n = n + 1 end
    end
  end
  assert(n > 50, "noms français présents")
  eq(ns.ZoneText("Mortemines"), "Deadmines"); eq(ns.ZoneText("Durotar"), "Durotar"); eq(ns.ZoneText("Vallée de Strangleronce"), "Stranglethorn Vale"); eq(ns.ZoneText("Gangrebois (Felwood)"), "Felwood"); eq(ns.ZoneText("Bois (Felwood)"), "Bois (Felwood)"); eq(ns.ZoneText("Gorge du Wumpus"), "Gorge du Wumpus")
  ns.db.lang = "fr"
  eq(ns.ZoneText("Deadmines"), "Mortemines"); eq(ns.ZoneText("Blackrock Spire - inférieur"), "Pic Rochenoire - inférieur")
  for _, d in ipairs(ns.DUNGEONS) do for _, b in ipairs(d.bosses) do if b.fr then eq(D.BossLabel(b), b.fr) end end end
end)

test("case Net : fenêtre étroite, le détail raccourcit au lieu de chevaucher le titre", function()
  local ns = boot(); local UI = ns.UI; UI.Refresh(); local c = UI.totalCard
  local w = 160
  c.GetWidth = function() return w end
  for _, fs in ipairs({ c.label, c.note }) do fs.GetStringWidth = function(self) return 6 * #plain(self.text or "") end end
  c.label:SetText("Net")
  UI.FitNet(845200, 116200); eq(plain(c.note.text), "84po - 11po", "sans les pièces d'argent")
  w = 300; UI.FitNet(); eq(plain(c.note.text), "84po 52pa - 11po 62pa", "large : tout")
  w = 90; UI.FitNet(); eq(plain(c.note.text), "- 11po", "très étroit : le coût seul")
  w = 50; UI.FitNet(); eq(c.note.text, "", "plus de place")
  w = 300; UI.FitNet(845200, 6200); eq(plain(c.note.text), "84po 52pa - 62pa"); UI.FitNet(845200, 0); eq(c.note.text, "")
end)

-- Moderne : seulement des lueurs et un voile, aucun dessin
function bare(art)
  for i = 1, #art do
    local t = art[i].shown and art[i].texture
    assert(not t or type(t) == "string" and (t:find("glow", 1, true) or t:find("WHITE8", 1, true)), "Moderne : décor inattendu " .. tostring(t))
  end
end

test("thèmes : dix thèmes, changés en direct, gardés après un /reload", function()
  local ns = boot()
  local UI, T = ns.UI, ns.Theme
  eq(T.key, "modern"); eq(#T.KEYS, 10)
  for _, k in ipairs(T.KEYS) do
    for c, v in pairs(T.THEMES.modern) do assert(type(T.THEMES[k][c]) == "table" and #T.THEMES[k][c] == #v, k .. " " .. c) end
    for _, c in ipairs({ "text", "muted", "label", "gold", "violet", "green" }) do -- lisible sur fond sombre
      local v = T.THEMES[k][c]; assert(0.3 * v[1] + 0.59 * v[2] + 0.11 * v[3] > 0.55, k .. " " .. c .. " trop sombre")
    end
  end
  UI.ToggleOptions(); local gold = T.gold
  UI.themeBtns.classic.scripts.OnClick(); eq(ns.db.theme, "classic"); eq(T.gold, gold, "même table"); eq(T.gold[2], 0.82)
  assert(UI.frame.bg.texture:find("Rock", 1, true)); eq(UI.frame.metal.shown, true); assert(UI.resetBtn.back.texture:find("UI-Panel-Button", 1, true))
  UI.SetBgAlpha(0); eq(UI.frame.metal.alpha, 0, "transparent : pas de bordure"); UI.SetBgAlpha(0.75)
  UI.themeBtns.holo.scripts.OnClick(); eq(UI.frame.metal.shown, false); eq(UI.frame.art[2].texture, "Interface\\AddOns\\GoldFarmTool\\Media\\facets.png"); eq(UI.frame.bg.color[4], 0.75)
  eq(UI.views.farm.label.textColor[1], 0.37, "onglet repeint"); UI.SetSize("mini"); UI.SetSize("normal"); UI.SetView("dungeon"); UI.SetView("farm")
  ns = boot({ db = ns.db, t = W.t }); eq(ns.Theme.key, "holo"); eq(ns.UI.frame.art[2].shown, true)
  ns.Commands.Handle("theme moderne"); eq(ns.db.theme, "modern"); bare(ns.UI.frame.art); ns.Commands.Handle("theme nimporte"); eq(ns.db.theme, "modern")
  eq(boot({ db = { theme = "inconnu" } }).Theme.key, "modern")
end)

test("thème couleur de classe : suit la classe du personnage joué, lisible même en bleu chaman", function()
  local class = "DRUID"
  _G.UnitClass = function(u) if u == "player" then return "Druide", class end end
  _G.RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 } }
  _G.CLASS_ICON_TCOORDS = { DRUID = { 0.75, 1, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, SHAMAN = { 0.25, 0.5, 0.25, 0.5 } }
  local ns = boot({ db = { theme = "class" } })
  local UI, T = ns.UI, ns.Theme
  eq(T.key, "class"); eq(T.gold[1], 1); eq(T.gold[2], 0.49, "orange druide"); eq(T.line[3], 0.04)
  eq(UI.frame.classDeco.shown, true); eq(UI.frame.classDeco.crest.texture, "Interface\\TargetingFrame\\UI-Classes-Circles")
  -- Un autre personnage : un mage. Même thème choisi (réglage du compte), couleur du mage.
  class = "MAGE"
  ns = boot({ db = ns.db, t = W.t }); T = ns.Theme
  eq(ns.db.theme, "class"); eq(T.line[1], 0.25); eq(T.line[2], 0.78, "bleu mage")
  class = "SHAMAN"
  ns = boot({ db = ns.db, t = W.t }); T = ns.Theme
  eq(T.line[3], 0.87, "liseré : la vraie couleur")
  for _, c in ipairs({ "gold", "violet", "label" }) do
    local v = T[c]; assert(0.3 * v[1] + 0.59 * v[2] + 0.11 * v[3] > 0.55, c .. " trop sombre en chaman")
  end
  -- Sans RAID_CLASS_COLORS : couleurs du jeu en secours
  _G.RAID_CLASS_COLORS = nil; class = "PALADIN"
  ns = boot({ db = ns.db, t = W.t }); eq(ns.Theme.line[1], 0.96); eq(ns.Theme.line[2], 0.55, "rose paladin")
  ns.UI.SetTheme("modern"); eq(ns.UI.frame.classDeco.shown, false)
  ns.Commands.Handle("theme classe"); eq(ns.db.theme, "class")
  _G.UnitClass, _G.CLASS_ICON_TCOORDS = nil, nil
  eq(boot({ db = { theme = "class" } }).Theme.key, "class", "classe inconnue : thème quand même")
end)

test("thème murloc : fonds marins sans animation, petit murloc qui danse au clic, rien sur les autres fenêtres", function()
  local ns = boot({ db = { theme = "murloc" } })
  local UI, T = ns.UI, ns.Theme
  eq(T.key, "murloc")
  local d, art = UI.frame.murlocDeco, UI.frame.art
  eq(d.shown, true); eq(d.mascot.shown, true); eq(d.mascot.model.kind, "PlayerModel")
  assert(art[3].texture:find("kelp", 1, true)); eq(art[3].shown, true)
  UI.SetBgAlpha(0); eq(art[3].shown, false, "fond transparent : pas de décor"); eq(d.mascot.shown, true, "le murloc reste")
  UI.SetBgAlpha(0.8); eq(art[3].shown, true)
  local anim
  d.mascot.model.SetAnimation = function(_, a) anim = a end
  d.mascot.scripts.OnClick(d.mascot); eq(anim, 69, "il danse")
  W.afters[#W.afters](); eq(anim, 0, "puis se calme")
  UI.ToggleOptions(); eq(UI.options.murlocDeco.mascot, nil, "un seul murloc")
  ns.Commands.Handle("theme modern"); eq(d.shown, false); eq(d.mascot.shown, false); bare(art)
  ns.Commands.Handle("theme murloc"); eq(ns.db.theme, "murloc"); eq(d.mascot.shown, true)
end)

test("thème faction : Horde rouge, Alliance bleu et or, blason ; scènes gobelin et fléau", function()
  local faction = "Horde"
  _G.UnitFactionGroup = function(u) if u == "player" then return faction, faction end end
  local ns = boot({ db = { theme = "faction" } })
  local T = ns.Theme
  eq(T.key, "faction"); eq(T.line[1], 0.62, "rouge Horde, pas trop vif")
  local e = ns.UI.frame.art.emblem
  eq(e.shown, true); eq(e.texture, "Interface\\Timer\\Horde-Logo"); eq(e.alpha, 0.22 * 0.75, "suit le fond")
  ns.UI.SetBgAlpha(0); eq(e.shown, false, "fond transparent : pas de blason"); ns.UI.SetBgAlpha(0.75)
  eq(ns.UI.frame.factionDeco.shown, true); eq(ns.UI.frame.factionDeco.crest.texture, "Interface\\TargetingFrame\\UI-PVP-Horde")
  faction = "Alliance"
  ns = boot({ db = ns.db, t = W.t }); T = ns.Theme
  eq(T.line[3], 1, "bleu Alliance"); eq(T.gold[2], 0.82, "et or"); eq(ns.UI.frame.factionDeco.crest.texture, "Interface\\TargetingFrame\\UI-PVP-Alliance")
  eq(ns.UI.frame.art.emblem.texture, "Interface\\Timer\\Alliance-Logo")
  for name, f in pairs(T.FACTIONS) do
    for _, c in ipairs({ "gold", "violet", "label" }) do
      local v = f[c]; assert(0.3 * v[1] + 0.59 * v[2] + 0.11 * v[3] > 0.55, name .. " " .. c .. " trop sombre")
    end
  end
  -- Faction pas encore connue au chargement : couleurs modernes, puis repeint en arrivant en jeu
  faction = nil
  ns = boot({ db = ns.db, t = W.t }); T = ns.Theme
  eq(T.key, "faction"); eq(T.line[1], 1); eq(ns.UI.frame.factionDeco.crest.shown, false)
  faction = "Horde"; fire("PLAYER_ENTERING_WORLD"); eq(T.line[1], 0.62); eq(ns.UI.frame.factionDeco.crest.shown, true)
  _G.UnitFactionGroup = nil
  -- Gobelin : un tas d'or, un gobelin qui s'active au clic
  ns = boot({ db = { theme = "goblin" } })
  local UI = ns.UI
  local d = UI.frame.goblinDeco
  eq(d.shown, true); assert(UI.frame.art[4].texture:find("coins", 1, true), "tas d'or")
  local anim
  d.mascot.model.SetAnimation = function(_, a) anim = a end
  d.mascot.model.HasAnimation = function(_, a) return a == 62 or a == 49 end -- comme le gobelin en jeu
  d.mascot.anims = nil
  d.mascot.scripts.OnClick(d.mascot); eq(anim, 62, "il bricole")
  d.mascot.scripts.OnClick(d.mascot); eq(anim, 49, "puis tire, à tour de rôle")
  d.mascot.scripts.OnClick(d.mascot); eq(anim, 62)
  d.mascot.model.HasAnimation = function(_, a) return a == 61 end; d.mascot.anims = nil
  d.mascot.scripts.OnClick(d.mascot); eq(anim, 61, "aucune prévue : une animation de secours")
  UI.ToggleOptions(); eq(UI.options.goblinDeco.mascot, nil, "un seul gobelin")
  -- Fléau : cercle runique, nécropole, une goule ; l'autre mascotte disparaît
  ns.Commands.Handle("theme fléau"); eq(ns.db.theme, "scourge")
  local g = UI.frame.scourgeDeco
  eq(g.shown, true); eq(d.shown, false); eq(d.mascot.shown, false); eq(g.mascot.shown, true)
  eq(UI.frame.art[2].texture, 195094, "cercle runique"); assert(UI.frame.art[3].texture:find("spires", 1, true), "nécropole")
  g.mascot.model.SetAnimation = function(_, a) anim = a end
  g.mascot.scripts.OnClick(g.mascot); eq(anim, 61, "la goule dévore")
  ns.Commands.Handle("theme gobelin"); eq(ns.db.theme, "goblin"); eq(g.mascot.shown, false); eq(d.mascot.shown, true)
  ns.Commands.Handle("theme faction"); eq(ns.db.theme, "faction"); eq(d.mascot.shown, false)
  ns.Commands.Handle("theme moderne"); eq(UI.frame.factionDeco.shown, false); bare(UI.frame.art)
end)

test("thème Heure dynamique : le ciel suit l'heure du jeu, en fondu ; les textes restent lisibles", function()
  local hour, minute = 12, 0
  _G.GetGameTime = function() return hour, minute end
  local ns = boot({ db = { theme = "aurora" } })
  local T, Sk, UI = ns.Theme, ns.Skins, ns.UI
  local function lit(c) return 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3] end
  local noon = lit(T.Scene("aurora").sky[1]); hour = 0
  assert(noon > 2 * lit(T.Scene("aurora").sky[1]), "midi plus clair que minuit")
  eq(Sk.Sky(0).stars, 0.95); eq(Sk.Sky(12).stars, 0); assert(Sk.Sky(18.5).glowa > Sk.Sky(12).glowa, "le soir rougeoie")
  -- Fondu : jamais de saut d'une minute à l'autre, y compris à minuit ; accents et textes toujours clairs
  local before = Sk.Sky(24 - 1 / 60)
  for m = 0, 24 * 60 - 1 do
    local s = Sk.Sky(m / 60)
    for _, k in ipairs({ "top", "low", "far", "near", "glow" }) do for i = 1, 3 do assert(math.abs(s[k][i] - before[k][i]) < 0.02, k .. " saute à " .. m / 60) end end
    for _, k in ipairs({ "gold", "violet", "muted" }) do assert(lit(s[k]) > 0.55, k .. " trop sombre à " .. m / 60) end
    before = s
  end
  -- L'heure avance : la fenêtre se repeint toute seule, sans changer de thème
  hour = 12; T.Check(); local day = UI.frame.art.scene; T.Check(); eq(UI.frame.art.scene, day, "même heure : rien à refaire")
  hour = 19; T.Check(); assert(UI.frame.art.scene ~= day, "repeinte"); eq(ns.db.theme, "aurora")
  _G.GetGameTime = nil
end)

test("thème Région dynamique : décor selon la zone ou le donjon, repeint en changeant de lieu", function()
  _G.C_Map = { GetAreaInfo = function(id) return ({ [46] = "Steppes ardentes", [33] = "Vallée de Strangleronce", [1519] = "Hurlevent" })[id] end }
  local ns = boot({ db = { theme = "zone" } })
  local T, Sk, UI = ns.Theme, ns.Skins, ns.UI
  local function run(sec) for _ = 1, sec * 20 do for _, f in ipairs(W.frames) do if T.fading and f.scripts.OnUpdate and not f.parent then f.scripts.OnUpdate(f, 0.05) end end end end
  W.zone = "Steppes ardentes"; fire("ZONE_CHANGED_NEW_AREA"); eq(T.fading, "lava"); run(4); eq(T.fading, nil)
  eq(Sk.Biome(), "lava"); eq(UI.frame.art.scene.name, "lava"); local gold = T.gold[2]
  local before, target = gold, Sk.BIOMES.jungle.gold[2]
  W.zone = "Vallée de Strangleronce"; fire("ZONE_CHANGED_NEW_AREA"); eq(T.gold[2], gold, "rien ne saute au départ")
  run(1.5); assert(T.gold[2] > before and T.gold[2] < target, "à mi-chemin"); eq(#UI.frame.art.scene.layers, #Sk.BIOMES.lava.layers + #Sk.BIOMES.jungle.layers, "les deux décors")
  run(2); eq(T.fading, nil); eq(UI.frame.art.scene.name, "jungle"); eq(#UI.frame.art.scene.layers, #Sk.BIOMES.jungle.layers); eq(T.gold[2], target, "couleurs du lieu")
  -- Encore changé pendant le fondu : le suivant s'enchaîne. Autre thème choisi : le fondu s'arrête.
  W.zone = "Steppes ardentes"; fire("ZONE_CHANGED_NEW_AREA"); run(1); W.zone = "Vallée de Strangleronce"; fire("ZONE_CHANGED_NEW_AREA"); eq(T.fading, "lava"); run(2.5); eq(T.fading, "jungle"); run(4)
  eq(T.fading, nil); eq(UI.frame.art.scene.name, "jungle")
  W.zone = "Steppes ardentes"; fire("ZONE_CHANGED_NEW_AREA"); run(1); UI.SetTheme("modern"); run(1); eq(T.fading, nil); eq(ns.db.theme, "modern"); UI.SetTheme("zone"); eq(UI.frame.art.scene.name, "lava")
  W.zone = "Vallée de Strangleronce"; fire("PLAYER_ENTERING_WORLD"); eq(T.fading, nil, "écran de chargement : direct"); eq(UI.frame.art.scene.name, "jungle")
  W.inst = { name = "Pic Rochenoire", map = 229 }; fire("PLAYER_ENTERING_WORLD"); eq(UI.frame.art.scene.name, "lava", "même décor que les Steppes ardentes")
  W.inst = { name = "Monastère écarlate", map = 189 }; eq(Sk.Biome(), "scarlet"); W.inst = { name = "Donjon inconnu", map = 99999 }; W.zone = "Ailleurs"; eq(Sk.Biome(), "cave")
  W.inst = nil; eq(Sk.Biome(), "forest")
  for name in pairs(Sk.BIOMES) do
    T.Scene("zone", name)
    for _, c in ipairs({ "gold", "violet", "muted" }) do local v = T.THEMES.zone[c]; assert(0.3 * v[1] + 0.59 * v[2] + 0.11 * v[3] > 0.55, name .. " " .. c .. " trop sombre") end
  end
  _G.C_Map = nil
end)

test("décors : chaque image existe, aucune animation de fond", function()
  local ns = boot()
  local Sk, T, seen = ns.Skins, ns.Theme, {}
  local function look(scene) for _, l in ipairs(scene.layers) do if type(l.file) == "string" and not l.file:find("\\", 1, true) then seen[l.file .. ".png"] = true end end end
  for name in pairs(Sk.BIOMES) do look(T.Scene("zone", name)) end
  for h = 0, 23 do look(T.Scene("aurora", h)) end
  for _, k in ipairs({ "holo", "classic", "murloc", "goblin", "scourge" }) do look(T.Scene(k)) end
  look(Sk.Tinted({ 1, 0, 0 })); look(Sk.Faction("Horde")); look(Sk.Faction("Alliance"))
  local made = 0
  local create = _G.CreateFrame
  _G.CreateFrame = function(...) local f = create(...); f.CreateAnimationGroup = function() made = made + 1 end; return f end
  for _, k in ipairs(T.KEYS) do ns.UI.SetTheme(k) end
  _G.CreateFrame = create
  eq(made, 0, "aucune animation créée par un thème")
  local n = 0
  for file in pairs(seen) do n = n + 1; local h = io.open(here .. "/../../GoldFarmTool/Media/" .. file, "rb"); assert(h, "image absente : " .. file); h:close() end
  assert(n > 20)
end)

test("options : le thème se choisit dans un menu déroulant", function()
  local ns = boot()
  local UI, T = ns.UI, ns.Theme
  UI.ToggleOptions(); local d = UI.themeMenu
  eq(d.menu.shown, false); d.scripts.OnClick(d); eq(d.menu.shown, true)
  for _, k in ipairs(T.KEYS) do assert(d.items[k], k) end
  d.items.aurora.scripts.OnClick(d.items.aurora); eq(ns.db.theme, "aurora"); eq(d.menu.shown, false, "se referme")
  eq(d.text, "Heure dynamique"); ns.Commands.Handle("theme obsidienne"); eq(ns.db.theme, "holo"); eq(d.text, "Obsidienne")
  ns.Commands.Handle("theme region"); eq(ns.db.theme, "zone")
end)

test("courbe d'or par heure : un point toutes les 10 s, 40 au plus sur toute la session, gardée après /reload", function()
  local ns = boot()
  local S, UI = ns.Session, ns.UI
  S.Start(); S.AddMoney(100000, { cat = "mobs" })
  wait(20); UI.onTick(); eq(S.Get().curve, nil, "trop tôt : le chiffre ne veut rien dire")
  for _ = 1, 1200 do wait(5); UI.onTick() end
  local c = S.Get().curve
  assert(#c >= 20 and #c < 40, #c); eq(c.step, 160); assert(c[1] > c[#c], "l'or par heure baisse quand on ne gagne rien")
  S.Pause(); local n = #c; for _ = 1, 100 do wait(10); UI.onTick() end; eq(#c, n, "en pause : rien")
  ns = boot({ db = ns.db, charDB = ns.char, t = W.t }); eq(#ns.Session.Get().curve, n)
  ns.Session.Reset(); eq(ns.Session.Get().curve, nil, "nouvelle session"); eq(ns.char.history[1].curve, nil)
end)

test("objectif d'or : barre, temps estimé, annoncé une fois, réglé par /gft cible ou les options", function()
  local ns = boot()
  local UI, S = ns.UI, ns.Session
  eq(ns.db.goldGoal, 0); eq(UI.goalRow.shown, false, "pas d'objectif : pas de barre")
  ns.Commands.Handle("cible 100"); eq(ns.db.goldGoal, 100); eq(UI.goalRow.shown, true)
  S.Start(); S.AddMoney(250000, { cat = "mobs" }); wait(1800); tick()
  local st = S.Stats()
  eq(st.target, 1000000); eq(st.targetDone, 0.25); eq(math.floor(st.targetEta + 0.5), 5400, "75 po restants à 50 po/h")
  assert(plain(UI.goalRow.text.text):find("25po / 100po  25 %", 1, true), UI.goalRow.text.text)
  eq(UI.goalRow.eta.text, "encore 1 h 30")
  S.AddMoney(800000, { cat = "mobs" }); tick(); tick()
  eq(plain(UI.goalRow.eta.text), "atteint !")
  local n = 0
  for _, m in ipairs(W.chat) do if m:find("objectif atteint", 1, true) then n = n + 1 end end
  eq(n, 1, "annoncé une seule fois")
  UI.SetView("dungeon"); eq(UI.goalRow.shown, true, "aussi en donjon"); eq(plain(UI.goalRow.eta.text), "-", "session de donjon vide")
  UI.SetView("farm"); eq(UI.goalRow.shown, true)
  UI.ToggleOptions(); eq(UI.goalBox.text, "100")
  UI.goalBox:SetText("0"); UI.goalBox.scripts.OnEnterPressed(UI.goalBox); eq(ns.db.goldGoal, 0); eq(UI.goalRow.shown, false)
  UI.goalBox:SetText("40"); UI.goalBox.scripts.OnEditFocusLost(UI.goalBox); eq(ns.db.goldGoal, 40); eq(UI.goalRow.shown, true)
  ns = boot({ db = ns.db, charDB = _G.GPHCharDB, t = W.t }); eq(ns.db.goldGoal, 40); eq(ns.UI.goalRow.shown, true, "gardé après /reload")
end)

test("gris : vendus par vagues chez le marchand, total dans le chat, jamais en même temps qu'un autre addon", function()
  local ns = boot()
  local J, UI = ns.Junk, ns.UI
  W.items[100] = { name = "Croc cassé", quality = 0, sell = 15 }
  W.items[101] = { name = "Étoffe de lin", quality = 1, sell = 13 }
  W.items[102] = { name = "Babiole", quality = 0, sell = 0 }
  W.bags = { [0] = { 100, 101, 102 }, [1] = {} }
  for i = 1, 12 do W.bags[1][i] = 100 end
  W.bagExtra = { ["0:1"] = { count = 3 } }
  local sold = {}
  W.onUse = function(bag, slot) sold[#sold + 1] = bag .. ":" .. slot; W.bags[bag][slot] = nil end
  fire("MERCHANT_SHOW"); eq(#sold, 0, "attend un peu : un autre addon passe d'abord")
  flushAfters(); eq(#sold, 10, "une vague de 10")
  eq(ns.Loot.lastUse, nil, "vendre n'est pas ouvrir une malle")
  W.bags[1][12] = nil -- vendu entre-temps par autre chose
  flushAfters(); eq(#sold, 12, "le reste, sauf la case vidée entre-temps")
  for _, k in ipairs(sold) do assert(k ~= "0:2" and k ~= "0:3", "ni blanc ni objet sans valeur : " .. k) end
  assert(chatHas("gris vendus : 14 objet(s)"), "3 + 11 objets")
  fire("MERCHANT_CLOSED")
  -- Marchand fermé en pleine vente : on arrête
  for i = 1, 15 do W.bags[1][i] = 100 end
  fire("MERCHANT_SHOW"); flushAfters(); eq(#sold, 22); fire("MERCHANT_CLOSED"); flushAfters(); eq(#sold, 22)
  -- Maj en ouvrant : pas cette fois
  _G.IsShiftKeyDown = function() return true end
  fire("MERCHANT_SHOW"); flushAfters(); eq(#sold, 22); fire("MERCHANT_CLOSED")
  _G.IsShiftKeyDown = nil
  -- Option coupée
  ns.Commands.Handle("gris"); eq(ns.db.sellJunk, false)
  fire("MERCHANT_SHOW"); flushAfters(); eq(#sold, 22); fire("MERCHANT_CLOSED")
  ns.Commands.Handle("gris"); eq(ns.db.sellJunk, true)
  -- Un addon qui vend déjà les gris : GFT lui laisse la main, et le dit une fois
  _G.C_AddOns = { IsAddOnLoaded = function(n) return n == "Scrap" end }
  eq(J.Owner(), "Scrap")
  for _ = 1, 2 do fire("MERCHANT_SHOW"); flushAfters(); fire("MERCHANT_CLOSED") end
  eq(#sold, 22)
  local n = 0
  for _, m in ipairs(W.chat) do if m:find("laissée à Scrap", 1, true) then n = n + 1 end end
  eq(n, 1, "dit une fois")
  UI.ToggleOptions(); eq(UI.junkBtn.text, "Off")
  -- Leatrix Plus : seulement si sa vente des gris est activée
  _G.C_AddOns.IsAddOnLoaded = function(n2) return n2 == "Leatrix_Plus" end
  _G.LeaPlusDB = { AutoSellJunk = "Off" }; eq(J.Owner(), nil)
  _G.LeaPlusDB.AutoSellJunk = "On"; eq(J.Owner(), "Leatrix Plus")
  _G.C_AddOns.IsAddOnLoaded = function(n2) return n2 == "ElvUI" end
  _G.ElvUI = { { db = { general = { vendorGrays = false } } } }; eq(J.Owner(), nil)
  _G.ElvUI[1].db.general.vendorGrays = true; eq(J.Owner(), "ElvUI")
  _G.C_AddOns, _G.LeaPlusDB, _G.ElvUI = nil, nil, nil
  UI.MarkChoices(); eq(UI.junkBtn.text, "On")
end)

test("butin rapide : fenêtre vidée et fermée avant LOOT_OPENED, une seule lecture", function()
  local ns = boot()
  local S = ns.Session
  W.items[2589] = { name = "Étoffe de lin" }
  local chest = "GameObject-0-5250-0-10-2843-0000000001"
  S.Start()
  W.loot = { { id = 2589, sources = { chest, 1 } } }
  fire("LOOT_READY"); W.loot = {}; fire("LOOT_CLOSED"); fire("LOOT_OPENED"); fire("CHAT_MSG_LOOT", lootMsg(2589))
  eq(S.Get().cats.chest.n, 1, "un seul coffre"); eq(S.Get().cats.other, nil, "pas de fenêtre vide comptée")
  eq(S.Get().cats.chest.loot[2589], 1, "objet rangé avec le coffre")
  wait(10); W.loot = { { id = 2589, sources = { chest, 1 } } }
  fire("LOOT_OPENED"); fire("LOOT_CLOSED"); eq(S.Get().cats.chest.n, 2, "fenêtre suivante sans LOOT_READY")
end)

test("bienvenue : une seule fois, langue, thème, puis un bouton par page ; l'onglet d'avant revient", function()
  local ns = boot({ locale = "enUS" })
  local UI = ns.UI
  _G.UISpecialFrames = {}
  W.lockdown = true; _G.InCombatLockdown = function() return W.lockdown == true end
  fire("PLAYER_ENTERING_WORLD"); flushAfters(); eq(UI.welcome, nil, "jamais en combat")
  W.lockdown = false; fire("PLAYER_REGEN_ENABLED"); local f = UI.welcome; eq(f.shown, true); eq(UI.page, 0); eq(f.hello.shown, true); eq(f.next.shown, false)
  f.lang.fr.scripts.OnClick(); eq(ns.Lang(), "fr"); eq(UI.page, 1); eq(f.look.shown, true); eq(f.lookTitle.text, "Choisissez votre thème")
  f.cards.classic.scripts.OnClick(); eq(ns.db.theme, "classic"); eq(UI.page, 1); eq(f.next.text, "Tutoriel")
  UI.Hide(); f.next.scripts.OnClick(); eq(UI.frame.shown, true, "GPH visible pendant le tutoriel"); eq(f.title.text, "Farming et Donjon"); eq(f.count.text, "1 / " .. #UI.STEPS)
  UI.SetLang("en"); eq(f.title.text, "Farming and Dungeon"); eq(f.next.text, "Next"); eq(f.back.text, "Back"); UI.SetLang("fr")
  local seen = {}
  for i, s in ipairs(UI.STEPS) do
    eq(UI.page, i + 1); eq(UI.View(), s.view); eq(UI.spot.shown, true); seen[UI.spot.target] = true
    for _, l in ipairs({ "fr", "en" }) do assert(#s[l] == 2 and #s[l][2] > 60, i) end
    assert(not (s.en[1] .. s.en[2]):find("[\128-\255]"), s.en[1]); assert(s.at(), s.fr[1])
    if i < #UI.STEPS then f.next.scripts.OnClick() end
  end
  for _, b in ipairs({ UI.startBtn, UI.cancelBtn, UI.resetBtn, UI.resetOnlyBtn, UI.gear, UI.closeBtn, UI.resetBar }) do assert(seen[b], "bouton sans explication") end
  eq(f.next.text, "C'est parti !"); eq(f.skip.shown, false); f.back.scripts.OnClick(); f.next.scripts.OnClick()
  UI.ShowPage(13); eq(UI.View(), "dungeon"); f.skip.scripts.OnClick(); eq(f.shown, false); eq(UI.spot.shown, false); eq(UI.View(), "farm"); eq(ns.db.welcomed, true)
  fire("PLAYER_ENTERING_WORLD"); flushAfters(); eq(f.shown, false, "une seule fois")
  ns.Commands.Handle("tuto"); eq(f.shown, true); eq(UI.page, 2); f:Hide()
  for k, v in pairs(UI.WELCOME_TEXT.fr) do assert(UI.WELCOME_TEXT.en[k], k) end
  for _, v in pairs(UI.WELCOME_TEXT.en) do assert(not v:find("[\128-\255]"), v) end
  ns = boot({ db = ns.db, t = W.t }); fire("PLAYER_ENTERING_WORLD"); flushAfters(); eq(ns.UI.welcome, nil)
  _G.UISpecialFrames = nil
end)

local function shownRows(list) local out = {}; for _, r in ipairs(list.rows) do if r.shown then out[#out + 1] = r end end return out end

test("historique : clic sur une session = son butin ; clic sur un objet = tendance HV sur 7 jours", function()
  local ns = boot({ noAuctionator = true })
  local UI, Pr, DAY = ns.UI, ns.Prices, 86400
  W.items[30] = { name = "Soie", sell = 150 }
  W.items[31] = { name = "Bottes", sell = 500, quality = 2, class = 4 }
  local now = W.t
  local function seenAt(daysAgo, price) W.t = now - daysAgo * DAY; Pr.OnBrowse({ { itemKey = { itemID = 30 }, minPrice = price } }) end
  seenAt(10, 900); seenAt(4, 250); seenAt(3, 260); seenAt(3, 200); seenAt(1, 280); seenAt(0, 240)
  W.t = now
  local today, h = Pr.Day(now), ns.db.ahHist["?-?"][30]
  eq(h[today - 10], nil, "plus de 8 jours : oublié"); eq(h[today - 3], 200, "le moins cher du jour")
  local pts = Pr.History(30)
  eq(#pts, 4); eq(pts[1].day, today - 4); eq(pts[4].lo, 240)
  local t = Pr.Trend(pts)
  eq(t.now, 240); eq(t.ref.lo, 200); eq(math.floor(t.pct + 0.5), 20); eq(t.peak, 280); eq(t.peakDay, today - 1); eq(t.low, 200); eq(t.days, 4)
  -- une session : le butin part dans l'historique avec ses prix
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(30, 3)); fire("CHAT_MSG_LOOT", lootMsg(31)); fire("CHAT_MSG_MONEY", "Vous ramassez 2 Or"); wait(1800)
  ns.Session.Reset()
  local e = ns.char.history[1]
  eq(#e.loot, 2); eq(e.loot[1].id, 30, "le plus précieux d'abord"); eq(e.loot[2].s, "vendor"); eq(e.loot[1].n, 3); eq(e.loot[1].ah, 240); eq(e.loot[1].s, "ah")
  -- clic sur la session dans l'Historique
  UI.tabs.history.scripts.OnClick()
  local row
  for _, r in ipairs(UI.histRows) do if r.shown and r.data.kind == "session" then row = r end end
  row.scripts.OnEnter(row); row.scripts.OnClick(row)
  local d = UI.detail
  eq(d.shown, true); eq(d.title.text, "Les Maleterres"); assert(plain(d.sub.text):find("30 min", 1, true), d.sub.text)
  local rows = shownRows(d.scroll)
  eq(#rows, 4, "or, en-tête, 2 objets"); eq(plain(rows[1].right.text), "2po"); eq(rows[2].middle.text, "HV")
  assert(plain(rows[3].left.text):find("3× Soie", 1, true)); eq(plain(rows[3].middle.text), "7pa 20pc"); eq(plain(rows[3].right.text), "4pa 50pc")
  assert(rows[3].right.text:find("^" .. ns.Theme.MUTED), "prix non compté : en gris")
  rows[4], rows[3] = rows[3], rows[4] -- 4 : Soie, 3 : Bottes
  -- clic sur un objet : la tendance
  rows[4].scripts.OnClick(rows[4])
  local f = UI.trend
  eq(f.shown, true); eq(plain(f.title.text), "Soie"); eq(plain(f.price.text), "2pa 40pc"); eq(plain(f.change.text), "+20 %")
  assert(plain(f.since.text):find("Il y a 3 jours", 1, true), f.since.text)
  eq(f.stats[1][1].text, "Pic"); assert(plain(f.stats[1][2].text):find("2pa 80pc", 1, true)); eq(f.stats[4][2].text, "4 / 7")
  local dots = 0; for _, x in ipairs(f.graph.tex) do if x.shown then dots = dots + 1 end end
  assert(dots >= 4 + 3, "points et lignes de prix"); eq(f.empty.shown, false)
  rows[4].scripts.OnClick(rows[4]); eq(f.shown, false, "recliquer : fermé")
  rows[3].scripts.OnClick(rows[3]); eq(f.shown, true); eq(f.empty.shown, true); assert(f.empty.text:find("Aucun prix HV", 1, true))
  -- Maj + clic : lien dans le chat, comme avant
  _G.IsModifiedClick = function() return true end; _G.HandleModifiedItemClick = function(l) W.linked = l end
  rows[4].scripts.OnClick(rows[4]); assert(W.linked:find("Soie", 1, true)); eq(plain(f.title.text), "Bottes", "tendance inchangée")
  _G.IsModifiedClick = nil
  -- l'onglet du butin en cours ouvre aussi la tendance
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(30)); UI.tabs.mobs.scripts.OnClick(); UI.Refresh()
  UI.HideTrend(); local clicked
  for _, r in ipairs(UI.lootScroll.rows) do if r.shown and r.data.id == 30 then r.scripts.OnClick(r); clicked = true end end
  assert(clicked); eq(f.shown, true); eq(plain(f.title.text), "Soie")
  -- ancienne session : pas de détail
  table.insert(ns.char.history, { zone = "Azshara", date = now - DAY, duration = 3600, total = 50000, gph = 50000 })
  UI.ShowSession(ns.char.history[#ns.char.history]); eq(d.shown, true); assert(d.scroll.text.text:find("1.3.0", 1, true)); eq(f.shown, false)
  UI.Hide(); eq(d.shown, false)
end)

test("prix HV net (taxe de 5 %) et conseil de vente : fenêtre de tendance et survol des objets", function()
  local ns = boot({ cut = 0.05, noAuctionator = true })
  eq(W.defaultCut, 0.05, "taxe de l'HV par défaut")
  local UI, Pr, DAY = ns.UI, ns.Prices, 86400
  local now = W.t
  local function prices(id, list) -- list[jours passés] = prix
    for ago = 9, 0, -1 do -- du plus ancien au plus récent : le dernier relevé est le prix actuel
      if list[ago] then W.t = now - ago * DAY; Pr.OnBrowse({ { itemKey = { itemID = id }, minPrice = list[ago] } }) end
    end
    W.t = now
  end
  W.items[40] = { name = "Soie", sell = 100 };        prices(40, { [6] = 200, [5] = 200, [4] = 200, [3] = 200, [0] = 260 })
  W.items[41] = { name = "Cuir", sell = 10 };         prices(41, { [5] = 300, [4] = 300, [3] = 300, [0] = 200 })
  W.items[42] = { name = "Lingot", sell = 1000 };     prices(42, { [3] = 1020, [2] = 1020, [0] = 1020 })
  W.items[43] = { name = "Herbe", sell = 5 };         prices(43, { [3] = 200, [2] = 210, [0] = 205 })
  W.items[44] = { name = "Gemme", sell = 5 };         prices(44, { [1] = 500, [0] = 900 })
  -- net partout : total, tuile « Net HDV », liste du butin
  ns.Session.Start(); fire("CHAT_MSG_LOOT", lootMsg(40, 2)); fire("CHAT_MSG_LOOT", lootMsg(42)); wait(3600)
  local st = ns.Session.Stats()
  eq(st.ahSale, 2 * 247 + 969, "prix HV moins 5 %")
  eq(st.items, 2 * 247 + 1000, "le lingot : le PNJ paie plus que l'HV net")
  UI.Refresh()
  eq(UI.tiles[2].label.text, "Net HDV")
  -- conseils
  local function advice(id) return Pr.Advice({ id = id }) end
  eq(advice(40).kind, "sell"); eq(advice(40).pct, 30)
  eq(advice(41).kind, "hold"); eq(advice(41).pct, 33)
  eq(advice(42).kind, "vendor")
  eq(advice(43).kind, "ok")
  eq(advice(44), nil, "2 jours relevés : pas assez pour conseiller")
  W.items[45] = { name = "Bracelet gris", sell = 50, quality = 0 }; eq(advice(45), nil, "invendable à l'HV")
  -- fenêtre de tendance : une phrase de conseil sous les chiffres
  UI.ToggleTrend({ id = 40, n = 1 })
  local f = UI.trend
  assert(plain(f.advice.text):find("Bon moment pour vendre : 30 %", 1, true), f.advice.text)
  UI.ToggleTrend({ id = 41, n = 1 }); assert(plain(f.advice.text):find("Mieux vaut attendre : 33 %", 1, true), f.advice.text)
  UI.ToggleTrend({ id = 44, n = 1 }); assert(plain(f.advice.text):find("à partir de 3 jours", 1, true), f.advice.text)
  UI.HideTrend()
  -- survol d'un objet dans la liste du butin : le conseil et ce que fait le clic
  local lines = {}
  local function read()
    lines = {}
    for _, l in ipairs(UI.sideCard.lines) do if l.left.shown then lines[#lines + 1] = plain(l.left.text) end end
  end
  UI.tabs.mobs.scripts.OnClick(); UI.Refresh()
  local hovered
  for _, r in ipairs(UI.lootScroll.rows) do if r.shown and r.data.id == 40 then r.scripts.OnEnter(r); read(); hovered = true end end
  assert(hovered)
  eq(#lines, 2); assert(lines[1]:find("Bon moment pour vendre", 1, true)); eq(lines[2], "Clic : tendance du prix HV sur 7 jours")
  for k, l in pairs(UI.lootScroll.rows) do if l.shown and l.data.id == 42 then l.scripts.OnEnter(l); read() end end
  assert(lines[1]:find("Vends-le au PNJ", 1, true), lines[1])
end)

test("tendance : l'historique d'Auctionator (pic du jour) se mélange à celui de GFT", function()
  local ns = boot()
  local Pr, DAY = ns.Prices, 86400
  local zero = W.t - 100 * DAY
  _G.Auctionator.Constants = { SCAN_DAY_0 = zero }
  _G.Auctionator.Database = { GetPriceHistory = function(self, key)
    assert(key == "30")
    return { { rawDay = 100, minSeen = 300, maxSeen = 450 }, { rawDay = 98, minSeen = 200, maxSeen = 200 }, { rawDay = 80, minSeen = 1 } }
  end }
  Pr.OnBrowse({ { itemKey = { itemID = 30 }, minPrice = 280 } })
  local pts = Pr.History(30)
  eq(#pts, 2, "le jour 80 est trop vieux"); eq(pts[2].lo, 280, "GFT moins cher aujourd'hui"); eq(pts[2].hi, 450)
  local t = Pr.Trend(pts); eq(t.peak, 450); eq(t.ref.lo, 200); eq(math.floor(t.pct + 0.5), 40)
  _G.Auctionator.Database = { GetPriceHistory = function() error("boom") end }
  eq(#Pr.History(30), 1, "Auctionator en panne : GFT seul")
end)

test("prix : un vert dont il ne reste que l'annonce à 50 po est compté à son prix habituel", function()
  local ns = boot()
  local Pr, DAY, CAPE, OIL = ns.Prices, 86400, 10267, 31
  W.items[CAPE] = { name = "Cape ouvragée", sell = 13300, quality = 2, class = 4 }
  W.items[OIL] = { name = "Huile", sell = 10 }
  local link = "|cff1eff00|Hitem:10267::::::::60|h[Cape ouvragée de protection]|h|r"
  -- Relevés réels (Auctionator, 18/12/2026), en pièces d'argent, du plus récent au plus ancien
  local db
  local function set(suffix, base)
    db = { ["gr:10267:44"] = suffix, ["10267"] = base, ["31"] = { 5000, 100, 100, 100, 100 } }
    W.ah[CAPE], W.ah[OIL] = suffix[1] * 100, 500000
  end
  _G.Auctionator.Constants = { SCAN_DAY_0 = W.t - 100 * DAY }
  _G.Auctionator.Utilities = { DBKeyFromLink = function(l, fn) fn(l == link and { "gr:10267:44", "10267" } or { l:match("item:(%d+)") }) end }
  _G.Auctionator.Database = { GetPriceHistory = function(_, key)
    local out = {}
    for i, x in ipairs(db[key] or {}) do out[i] = { rawDay = 101 - i, minSeen = x * 100, maxSeen = x * 100 } end
    return out
  end }
  set({ 5068, 5068, 5068, 1080, 310, 570 }, { 1960, 5070, 250, 3570, 500, 300 })
  local e = { id = CAPE, link = link }; Pr.Refresh(e)
  eq(e.ah, 57000, "pas 50 po"); local _, _, ask = Pr.AuctionPrice(CAPE, link); eq(ask, 506800)
  eq(Pr.Advice(e).kind, "dear"); assert(ns.UI.AdviceText(Pr.Advice(e)):find("trop chères", 1, true))
  -- suffixe vraiment recherché, au même prix tous les jours : gardé
  set({ 900, 910, 890, 900, 905 }, { 250, 250, 250, 250, 250 }); eq(Pr.AuctionPrice(CAPE, link), 90000)
  -- bradé aujourd'hui : le prix du jour
  set({ 200, 910, 890, 900, 905 }, { 200, 250, 250, 250, 250 }); eq(Pr.AuctionPrice(CAPE, link), 20000)
  -- suffixe vu un seul jour : le prix bas de l'objet, tous suffixes confondus
  set({ 5000 }, { 5000, 260, 250, 300, 280 }); eq(Pr.AuctionPrice(CAPE, link), 26000)
  -- tombé sous le prix PNJ : compté au PNJ
  set({ 5000 }, { 5000, 120, 110, 100, 130 }); Pr.Refresh(e); local unit, src = Pr.UnitValue(e); eq(unit, 13300); eq(src, "vendeur")
  -- les matériaux et autres objets ne changent pas
  eq(Pr.AuctionPrice(OIL), 500000)
  -- Auctionator en panne : pas d'erreur, dernier prix connu
  _G.Auctionator.Utilities.DBKeyFromLink = function() error("boom") end
  _G.Auctionator.Database.GetPriceHistory = function() error("boom") end
  eq(Pr.AuctionPrice(CAPE, link), 500000)
  -- sans Auctionator : les prix relevés par GFT, jour après jour
  ns = boot({ noAuctionator = true }); Pr = ns.Prices
  W.items[CAPE] = { name = "Cape ouvragée", sell = 13300, quality = 2, class = 4 }
  for _, price in ipairs({ 30000, 26000, 28000, 506800 }) do Pr.OnBrowse({ { itemKey = { itemID = CAPE }, minPrice = price } }); wait(DAY) end
  eq(Pr.AuctionPrice(CAPE, link), 26000)
end)

test("donjon : chaque run garde son butin, le détail de la session les sépare", function()
  local ns = dungeonSetup()
  local S, UI = ns.Session, ns.UI
  W.items[40] = { name = "Cuir", sell = 20 }
  go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(60)
  fire("CHAT_MSG_LOOT", lootMsg(10660)); fire("CHAT_MSG_MONEY", "Vous ramassez 1 Or"); bossKill(596, "Theka"); wait(300)
  go(nil); fire("CHAT_MSG_SYSTEM", "Zul’Farrak a été réinitialisé.")
  local r1 = S.In("dungeon", S.Get).runs[1]
  eq(#r1.loot, 1); eq(r1.loot[1].id, 10660); eq(r1.money, 10000); eq(r1.value, 10100)
  UI.SetView("dungeon"); UI.Refresh()
  local runRow = UI.RunRows()[2]; runRow.click()
  eq(UI.detail.shown, true); assert(UI.detail.title.text:find("Run 1", 1, true)); eq(#shownRows(UI.detail.scroll), 3)
  wait(30); go(ZF); fire("CHAT_MSG_LOOT", lootMsg(40, 5)); wait(400); go(nil); wait(10)
  UI.resetBtn.scripts.OnClick()
  local h = ns.char.history[1]
  eq(#h.runs, 2); eq(#h.runs[2].loot, 1); eq(h.runs[2].loot[1].n, 5); eq(#h.loot, 2)
  UI.ShowSession(h)
  local texts = {}
  for _, r in ipairs(shownRows(UI.detail.scroll)) do texts[#texts + 1] = plain(r.left.text) end
  local all = table.concat(texts, "|")
  assert(all:find("Run 1", 1, true) and all:find("Run 2", 1, true) and all:find("5× Cuir", 1, true), all)
  eq(S.In("dungeon", S.Get).runLoot, nil, "nouvelle session : rien")
end)

test("rares : son au choix, nom à l'écran et tête de mort au-dessus, sans cibler", function()
  local ns = boot()
  local R, UI = ns.Rares, ns.UI
  local played = {}
  _G.SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960 }
  _G.PlaySound = function(id) played[#played + 1] = id end
  _G.UnitClassification = function(u) return W.units[u] and W.units[u].class end
  _G.UnitCanAttack = function(_, u) return W.units[u] ~= nil and not W.units[u].friend end
  _G.GetRaidTargetIndex = function(u) return W.units[u] and W.units[u].mark end
  local plates = {}
  _G.C_NamePlate = { GetNamePlateForUnit = function(u) plates[u] = plates[u] or newFrame("Frame"); return plates[u] end,
    GetNamePlates = function() local out = {}; for u, p in pairs(plates) do p.namePlateUnitToken = u; out[#out + 1] = p end return out end }
  eq(ns.db.rareSound, "RAID_WARNING"); eq(ns.db.rareSkull, true)
  assert(#R.SOUNDS >= 10, "au moins 10 sons")
  W.units.nameplate1 = { guid = "Creature-0-1-0-1-9736-01", name = "Quartermaster Zigris", class = "rareelite" }
  fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  eq(played[1], 8959); assert(chatHas("Rare repéré : Quartermaster Zigris"))
  local skull = R.skulls[plates.nameplate1]
  assert(skull and skull.shown, "tête de mort au-dessus"); eq(skull.tex.texture, R.SKULL)
  -- il sort du champ de vision puis revient : pas de deuxième son
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); eq(skull.shown, false)
  fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); eq(#played, 1); eq(skull.shown, true)
  -- une vraie marque du jeu : pas de deuxième icône
  W.units.nameplate1.mark = 8; fire("RAID_TARGET_UPDATE"); eq(skull.shown, false)
  W.units.nameplate1.mark = nil; fire("RAID_TARGET_UPDATE"); eq(skull.shown, true)
  -- mort : la tête de mort s'en va
  W.units.nameplate1.dead = true; fire("UNIT_HEALTH", "nameplate1"); eq(skull.shown, false)
  -- monstres normaux et rares amicaux : rien
  W.units.nameplate2 = { guid = "Creature-0-1-0-1-100-02", name = "Orc", class = "normal" }
  W.units.nameplate3 = { guid = "Creature-0-1-0-1-101-03", name = "Ami", class = "rare", friend = true }
  fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); eq(#played, 1)
  -- options : clic = son suivant (joué), clic droit = précédent, « Aucun » coupe le son
  UI.CreateOptions()
  local b = UI.rareSoundBtn
  eq(b.text, "Alerte de raid")
  b.scripts.OnClick(b, "LeftButton"); eq(ns.db.rareSound, "READY_CHECK"); eq(played[#played], 8960); eq(b.text, "Appel « Prêt ? »")
  b.scripts.OnClick(b, "RightButton"); eq(ns.db.rareSound, "RAID_WARNING")
  b.scripts.OnClick(b, "RightButton"); eq(ns.db.rareSound, "none"); eq(b.text, "Aucun")
  b.scripts.OnClick(b, "RightButton"); eq(ns.db.rareSound, R.SOUNDS[#R.SOUNDS].key, "fait le tour")
  eq(played[#played], R.SOUNDS[#R.SOUNDS].id, "pas dans SOUNDKIT : son par son numéro")
  ns.db.rareSound = "none"; local n = #played
  W.units.nameplate4 = { guid = "Creature-0-1-0-1-102-04", name = "Gizrul", class = "rareelite" }
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4"); eq(#played, n, "aucun son"); assert(chatHas("Rare repéré : Gizrul"))
  assert(R.skulls[plates.nameplate4].shown)
  -- tête de mort coupée dans les options
  UI.rareSkullBtn.scripts.OnClick(UI.rareSkullBtn); eq(ns.db.rareSkull, false); eq(R.skulls[plates.nameplate4].shown, false)
  eq(UI.rareSkullBtn.text, "Off")
  UI.rareSkullBtn.scripts.OnClick(UI.rareSkullBtn); eq(R.skulls[plates.nameplate4].shown, true, "remise sur les rares visibles")
  -- en anglais
  UI.SetLang("en"); ns.db.rareSound = "RAID_WARNING"; UI.MarkChoices(); eq(b.text, "Raid warning")
  _G.SOUNDKIT, _G.C_NamePlate, _G.UnitCanAttack, _G.GetRaidTargetIndex = nil, nil, nil, nil
end)

--------------------------------------------------------------------------------
-- Consommables
--------------------------------------------------------------------------------
-- Sacs : W.bags[0][slot] = id, W.stack[id] = nombre, W.use[id] = { nom du sort, numéro }.
local GEANTS, MANGOUSTE, POTION, CUIR = 9206, 13452, 3928, 4304
local function supplies()
  W.items[GEANTS] = { name = "Élixir des géants", class = 0, sell = 100 }
  W.items[MANGOUSTE] = { name = "Élixir de la Mangouste", class = 0, sell = 100 }
  W.items[POTION] = { name = "Potion", class = 0, sell = 250 }
  W.items[CUIR] = { name = "Cuir épais", class = 7, sell = 50 }
  W.ah[GEANTS], W.ah[MANGOUSTE], W.ah[CUIR] = 20000, 30000, 1000
  W.use = { [GEANTS] = { "Élixir des géants", 11405 }, [MANGOUSTE] = { "Mangouste", 17538 }, [POTION] = { "Soins", 17534 } }
  W.stack = { [GEANTS] = 5, [MANGOUSTE] = 5, [POTION] = 5, [CUIR] = 20 }
  W.bags[0] = { GEANTS, MANGOUSTE, POTION, CUIR }
  _G.C_Container.GetContainerItemID = function(bag, slot) local id = W.bags[bag] and W.bags[bag][slot]; return id and W.stack[id] > 0 and id or nil end
  _G.C_Item.GetItemCount = function(id) return W.stack[id] or 0 end
  _G.C_Item.GetItemSpell = function(id) if W.use[id] then return W.use[id][1], W.use[id][2] end end
  W.desc = { [11405] = "Augmente la Force de 25 pendant 1\194\160h.", [17538] = "Increases Agility by 25 for 1 |4hour:hrs;.", [17534] = "Rend 1050 à 1750 points de vie." }
  _G.C_Spell = _G.C_Spell or {}
  _G.C_Spell.GetSpellDescription = function(id) return W.desc[id] or "" end
  W.auras = {}; _G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return W.auras[id] end }
  fire("BAG_UPDATE_DELAYED")
end
local function lose(id, n) W.stack[id] = W.stack[id] - (n or 1); fire("BAG_UPDATE_DELAYED") end
local function drink(id, spell) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", spell or W.use[id][2]); lose(id) end

test("consommables : comptés à l'usage, dans les deux ordres, coût HV brut retiré du total et de l'or par heure", function()
  local ns = boot({ cut = 0.05 }); supplies()
  local S, Su = ns.Session, ns.Supplies
  S.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 10 Or")
  drink(GEANTS)
  lose(MANGOUSTE); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 17538) -- l'objet part avant le sort
  drink(POTION) -- pas de prix HV : prix PNJ
  wait(1800)
  local st = S.Stats()
  eq(st.cost, 20000 + 30000 + 250); eq(st.total, 100000 - 50250); eq(st.gph, (100000 - 25000 - 250) * 2, "30 min : la moitié des élixirs d'une heure")
  eq(S.Get().used[GEANTS].qty, 1); eq(#(Su.List()), 3); eq(Su.List()[1].entry.id, MANGOUSTE, "le plus cher d'abord")
  -- le prix HV change : le coût suit
  W.ah[GEANTS] = 25000; S.RefreshPrices(); eq(S.Stats().cost, 55250)
  -- vente, courrier, banque, matériaux, sort d'un autre joueur, sort sans rapport : rien
  wait(10); lose(GEANTS, 2); lose(CUIR, 5)
  fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3", 11405); lose(GEANTS)
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", 2366); lose(MANGOUSTE)
  wait(10); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", 17538)
  eq(S.Stats().cost, 55250)
  -- un sort, un seul exemplaire
  wait(10); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-6", 17534); lose(POTION, 2); eq(S.Get().used[POTION].qty, 2)
end)

test("consommables : sort caché par le jeu en combat, seuls les vrais consommables comptent, jamais chez un marchand", function()
  local ns = boot(); supplies()
  W.use[CUIR] = { "Truc", 99 }; wait(5)
  ns.Session.Start()
  drink(GEANTS, SECRET); eq(ns.Session.Get().used[GEANTS].qty, 1)
  wait(5); lose(MANGOUSTE); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", SECRET); eq(ns.Session.Get().used[MANGOUSTE].qty, 1)
  wait(5); ns.Junk.merchant = true; drink(GEANTS, SECRET); eq(ns.Session.Get().used[GEANTS].qty, 1)
end)

test("consommables en donjon : bus devant l'entrée, par run, dans l'historique et le détail", function()
  local ns = dungeonSetup(); supplies()
  local S, UI = ns.Session, ns.UI
  local function dungeon(fn, ...) return S.In("dungeon", fn, ...) end
  -- élixir bu 2 min avant d'entrer, chrono arrêté ; un autre pendant que le farm tourne encore ; un vieux de 20 min
  drink(POTION); wait(1200); drink(GEANTS); wait(60)
  S.Start(); eq(S.Get().used[GEANTS].qty, 1, "farm qui démarre"); drink(MANGOUSTE); wait(60)
  go(ZF)
  eq(S.In("farm", S.Stats).cost, 0, "rendu au donjon"); eq(dungeon(S.Stats).cost, 50000)
  -- dans le donjon, avant le premier combat : le chrono ne démarre pas pour autant
  drink(POTION); eq(dungeon(S.State), "stopped"); eq(dungeon(S.Stats).cost, 50250)
  fire("PLAYER_REGEN_DISABLED"); wait(600)
  fire("CHAT_MSG_MONEY", "Vous ramassez 20 Or"); bossKill(597, "Theka le Martyr")
  eq(dungeon(S.Stats).cost, 50250, "compté une seule fois"); eq(dungeon(S.Stats).total, 200000 - 50250)
  go(nil); fire("CHAT_MSG_SYSTEM", "Zul'Farrak a été réinitialisé.")
  local r = S.In("dungeon", S.Get).runs[1]
  eq(r.cost, 50250); eq(#r.used, 3); eq(r.value, 200000)
  assert(plain(table.concat(W.chat, "\n")):find("run 1 : gagné 20po - consommables 5po 2pa = net 14po 97pa.", 1, true), plain(W.chat[#W.chat]))
  S.In("dungeon", function() eq(plain(UI.RunRows()[2].right):match("· (.+)$"), "14po 97pa"); UI.RunRows()[2].tip(_G.GameTooltip) end)
  -- deuxième run : son propre coût
  drink(GEANTS); go(ZF); fire("PLAYER_REGEN_DISABLED"); wait(600); bossKill(597, "Theka le Martyr"); go(nil)
  local e = dungeon(S.Reset)
  eq(#e.runs, 2); eq(e.runs[2].cost, 20000); eq(e.cost, 70250); eq(e.total, 200000 - 70250)
  eq(math.floor(e.rest + 0.5), 50000, "20 min : un tiers de deux élixirs, un sixième du dernier"); eq(e.gph, (e.total + e.rest) / (e.duration / 3600)); eq(dungeon(S.Stats).cost, 0, "remis à zéro")
  local function rows(list) local out = {}; for _, x in ipairs(list) do out[#out + 1] = plain(x.left) .. " " .. plain(x.right or "") end return table.concat(out, "\n") end
  local text = rows(UI.SessionRows(e))
  assert(text:find("Consommables %-7po 2pa"), text); assert(text:find("2× Élixir des géants 4po"), text); assert(text:find("00 · 14po 97pa") , text)
  UI.ShowRun(1, r); assert(plain(UI.detail.sub.text):find("14po 97pa"), UI.detail.sub.text); UI.ShowRun(1, { zone = "Zul'Farrak", time = 60, bosses = 1 })
end)

test("consommables : or par heure sans plongeon au départ, coût réparti sur la durée de l'effet", function()
  local ns = boot(); supplies()
  local S, Su = ns.Session, ns.Supplies
  -- élixir d'une heure à 2 po : 2 po / h dès la première minute, et plus rien au-delà d'une heure
  S.Start(); drink(GEANTS); wait(60)
  eq(S.Stats().total, -20000, "le total garde le vrai prix"); eq(math.floor(S.Stats().gph + 0.5), -20000)
  wait(1740); eq(math.floor(S.Stats().gph + 0.5), -20000); eq(S.Stats().rest, 10000)
  wait(5400); eq(S.Stats().rest, 0); eq(S.Stats().gph, -10000, "2 h : compté une seule fois")
  -- potion : 10 min ; rebu avant la fin : les deux comptent
  S.Reset(); S.Start(); wait(600); drink(POTION); wait(300); drink(POTION); eq(S.Stats().rest, 125 + 250); wait(600); eq(S.Stats().rest, 0)
  -- retiré à la main ; ancienne session sans l'heure d'usage : compté depuis le début
  Su.Put(POTION, -1); eq(#S.Get().used[POTION].at, 1); S.Get().used[POTION].at = nil; eq(S.Stats().rest, 0)
  -- pause : rien ne bouge
  S.Reset(); S.Start(); drink(MANGOUSTE); wait(600); S.Pause(); local g = S.Stats().gph; wait(3000); eq(S.Stats().gph, g)
  -- la vraie durée de l'effet remplace celle de la description ; cachée par le jeu ou absente : on garde la description
  local e = S.Get().used[MANGOUSTE]; eq(e.dur, 3600)
  W.auras[17538] = { duration = SECRET }; for _, f in ipairs(W.afters) do f() end; eq(e.dur, 3600)
  S.Start(); W.afters = {}; W.auras[17538] = { duration = 1800 }; drink(MANGOUSTE); for _, f in ipairs(W.afters) do f() end; eq(e.dur, 1800)
  -- description pas encore chargée : 10 min en attendant, puis la bonne durée
  local d = W.desc[11405]; W.desc[11405] = ""; drink(GEANTS); eq(Su.Duration(S.Get().used[GEANTS]), 600)
  W.desc[11405] = d; eq(Su.Duration(S.Get().used[GEANTS]), 3600)
  for text, sec in pairs({ ["Rend 552 points en 30 sec. Bien nourri pendant 15 min."] = 900, ["for 2 hrs"] = 7200, ["1 heure"] = 3600, ["Rend 1350 à 2250 mana"] = 0, ["1 350 points"] = 0 }) do eq(Su.ParseDuration(text), sec, text) end
  -- historique : la moyenne de la zone suit la même règle
  W.auras = {}; W.afters = {}; S.Reset(); ns.char.history = {}; S.Start(); fire("CHAT_MSG_MONEY", "Vous ramassez 10 Or"); drink(GEANTS); wait(1800)
  local live, h = S.Stats().gph, S.Reset(); eq(h.gph, live, "le chiffre ne change pas au Reset"); eq(h.total, 80000); eq(h.rest, 10000)
  eq(S.ZoneList()[1].gph, live); eq(S.ZoneList()[1].total, 80000)
end)

test("onglet Conso : farming et donjon, total affiché, correction à la main, anciennes sessions", function()
  local old = { session = { created = 1, elapsed = 600, running = false, money = 50000, kills = 1, mobs = {}, items = {}, cats = {}, containers = {}, zone = "Azshara" } }
  local ns = dungeonSetup({ charDB = old }); supplies()
  local S, UI = ns.Session, ns.UI
  UI.frame:SetSize(340, 700); UI.tabs.used.scripts.OnClick()
  local r = UI.bottomScroll.rows
  eq(r[1].left.text, "Aucun consommable utilisé."); eq(r[2].left.text, "Ajouter à la main"); eq(UI.totalCard.note.text, "")
  eq(plain(UI.totalCard.value.text), "5po")
  r[2].scripts.OnClick(r[2]); eq(plain(r[4].left.text), "Élixir des géants"); eq(plain(r[4].right.text), "5 en sac"); eq(plain(r[5].left.text), "Potion"); eq(r[6], nil, "cuir absent")
  r[4].scripts.OnClick(r[4])
  -- gagné - consommables = net : dans l'onglet et dans la case du total
  local function top() return plain(r[1].left.text .. " " .. r[1].right.text .. " | " .. r[2].left.text .. " " .. r[2].right.text .. " | " .. r[3].left.text .. " " .. r[3].right.text) end
  eq(top(), "Gagné 5po | Consommables -2po | Net 3po")
  eq(UI.totalCard.label.text, "Net"); eq(plain(UI.totalCard.note.text), "5po - 2po"); eq(plain(UI.totalCard.value.text), "3po")
  eq(plain(r[6].left.text), "Élixir de la Mangouste"); r[6].scripts.OnClick(r[6])
  eq(S.Get().used[GEANTS].qty, 1); eq(S.Get().used[MANGOUSTE].qty, 1); eq(top(), "Gagné 5po | Consommables -5po | Net 0pc")
  while r[4].data.del do r[4].del.scripts.OnClick() end
  eq(next(S.Get().used), nil); eq(S.Stats().total, 50000); eq(UI.totalCard.note.text, ""); eq(UI.totalCard.label.text, "Total")
  go(ZF); UI.dungeonTabs.used.scripts.OnClick(); eq(UI.DungeonTab(), "used"); eq(UI.bossPane.shown, false)
  drink(MANGOUSTE); UI.Refresh(); eq(plain(UI.bottomScroll.rows[4].left.text), "1× Élixir de la Mangouste"); eq(plain(UI.totalCard.value.text), "-3po")
  -- on corrige la session affichée, pas celle qui enregistre
  UI.SetView("farm"); UI.Refresh(); r = UI.bottomScroll.rows; eq(S.Mode(), "dungeon")
  r[4].scripts.OnClick(r[4]); eq(S.In("farm", S.Stats).cost, 20000); eq(S.In("dungeon", S.Stats).cost, 30000)
  ns.db.lang = "en"; UI.Refresh(); eq(UI.bottomScroll.rows[1].left.text, "Earned")
end)

test("désenchantement : matériaux, chances et valeur au survol d'un objet du butin", function()
  local ns = boot({ cut = 0.05 })
  local De, UI = ns.Disenchant, ns.UI
  -- la table : les chances font toujours 100 %, sans trou entre les niveaux
  for q = 2, 4 do for lvl = 1, 99 do for _, weapon in ipairs({ true, false }) do
    local r, sum = De.Results(q, lvl, weapon), 0
    if q == 3 or q == 2 and lvl <= 65 or q == 4 and lvl >= 40 then
      for _, m in ipairs(r) do sum = sum + m.pct; assert(m.lo <= m.hi) end
      eq(sum, 100, q .. "/" .. lvl)
    else eq(r, nil, q .. "/" .. lvl) end
  end end end
  eq(De.Results(1, 30), nil); eq(De.Results(2, nil), nil); eq(De.Results(nil, 30), nil)
  eq(De.Results(2, 23, true)[1].id, 10998, "arme : surtout de l'essence"); eq(De.Results(2, 23, false)[1].id, 10940, "armure : surtout de la poussière")
  -- vert d'armure niveau 28 : 75 % 1-2 poussières, 20 % 1-2 essences, 5 % un éclat
  W.items[50] = { name = "Gants", quality = 2, class = 4, ilvl = 28, sell = 500 }
  W.items[51] = { name = "Lame bleue", quality = 3, class = 2, ilvl = 58, sell = 90000, bind = 1 }
  W.items[52] = { name = "Soie", quality = 1, sell = 150 }
  W.items[11083] = { name = "Poussière d'âme" }; W.items[11082] = { name = "Essence astrale supérieure", quality = 2 }; W.items[11084] = { name = "Gros éclat", quality = 3 }
  W.items[14344] = { name = "Gros éclat brillant", quality = 3 }
  W.ah[50], W.ah[11083], W.ah[11082], W.ah[11084] = 1000, 1000, 4000, 10000
  local r = De.Of(50); eq(#r.mats, 3); eq(r.missing, false)
  eq(math.floor(r.value + 0.5), math.floor(950 * 1.5 * 0.75 + 3800 * 1.5 * 0.2 + 9500 * 0.05 + 0.5))
  eq(De.Of(52), nil); eq(De.Of(nil), nil)
  -- texte d'une fiche : gauche | dessous | droite
  local function card(f)
    local out = {}
    for _, l in ipairs(f.shown and f.lines or {}) do
      local t = {}
      for _, k in ipairs({ "left", "sub", "right" }) do if l[k].shown then t[#t + 1] = plain(l[k].text) end end
      if #t > 0 then out[#out + 1] = table.concat(t, " | ") end
    end
    return table.concat(out, "\n")
  end
  ns.Session.Start(); for _, id in ipairs({ 50, 51, 52 }) do fire("CHAT_MSG_LOOT", lootMsg(id, 1)) end
  UI.tabs.mobs.scripts.OnClick(); UI.Refresh()
  local over
  local function hover(id)
    for _, row in ipairs(UI.lootScroll.rows) do
      if row.shown and row.data.id == id then over = row; row.scripts.OnEnter(row); return card(UI.sideCard) end
    end
    error("pas dans la liste")
  end
  local text = hover(50)
  assert(text:find("Désenchantement\n26pa 84pc | en moyenne", 1, true), text)
  assert(text:find("1-2× Poussière d'âme | 9pa 50pc pièce | 75 %", 1, true), text); assert(text:find("1× Gros éclat | 95pa pièce | 5 %", 1, true), text)
  assert(text:find("rapporte plus que le vendre (9pa 50pc)", 1, true), text)
  -- bleu lié : prix de l'éclat inconnu, pas de comparaison trompeuse
  text = hover(51); assert(text:find("Désenchantement\nprix inconnu", 1, true), text); assert(text:find("prix inconnu | 99,5 %", 1, true), text)
  assert(not text:find("rapporte plus", 1, true), text)
  W.ah[14344] = 50000; text = hover(51); assert(text:find("au moins", 1, true) and not text:find("rapporte plus", 1, true), text)
  assert(not hover(52):find("Désenchantement", 1, true))
  ns.db.lang = "en"; UI.Refresh(); text = hover(50); assert(text:find("Disenchanting", 1, true) and text:find("each | 75%", 1, true), text); ns.db.lang = nil
  -- marqué « ne peut pas être désenchanté » par le jeu
  _G.ITEM_DISENCHANT_NOT_DISENCHANTABLE = "Ne peut pas être désenchanté"
  _G.C_TooltipInfo = { GetHyperlink = function() return { lines = { { leftText = SECRET }, { leftText = "Ne peut pas être désenchanté" } } } end }
  eq(De.Of(50), nil)
  _G.ITEM_DISENCHANT_NOT_DISENCHANTABLE = nil
  -- fiche de l'objet : les lignes du jeu seulement, sans prix PNJ ni texte secret ; l'infobulle du jeu n'est jamais ouverte
  _G.Enum.TooltipDataLineType = { SellPrice = 11 }
  local asked
  _G.C_TooltipInfo = { GetHyperlink = function(l)
    asked = l
    return { lines = { { leftText = "Gants", leftColor = { r = 0.1, g = 1, b = 0 }, type = 0 }, { leftText = "Lié quand équipé", type = 20 }, { leftText = " ", type = 0 },
      { leftText = "Mains", rightText = "Tissu", type = 0 }, { leftText = SECRET, type = 0 }, { leftText = "Prix", type = 11 } } }
  end }
  local opened = 0
  _G.GameTooltip.SetHyperlink = function() opened = opened + 1 end
  hover(50); eq(card(UI.itemCard), "Gants\nLié quand équipé\nMains | Tissu"); eq(opened, 0); assert(asked:find("Hitem:50:", 1, true), "le lien exact de l'objet")
  eq(UI.itemCard.lines[1].left.textColor[2], 1)
  -- nom arrivé en retard : la fiche se complète ; souris partie ou fenêtre fermée : plus rien
  W.items[50].name = "Gants du soir"; _G.C_TooltipInfo = nil; fire("GET_ITEM_INFO_RECEIVED", 50); flushAfters()
  assert(card(UI.itemCard):find("Gants", 1, true))
  over.scripts.OnLeave(over); eq(UI.itemCard.shown, false); eq(UI.sideCard.shown, false)
  fire("GET_ITEM_INFO_RECEIVED", 50); flushAfters(); eq(UI.itemCard.shown, false, "ne revient pas toute seule")
  hover(50); over:Hide(); UI.itemCard.scripts.OnUpdate(UI.itemCard); eq(UI.itemCard.shown, false); over:Show()
  -- vendre rapporte plus : dit aussi ; au bord droit de l'écran, les fiches passent à gauche
  W.ah[50] = 100000; ns.Prices.Refresh(ns.Session.Get().items[50]); text = hover(50); assert(text:find("Le vendre rapporte plus (9po 50pa).", 1, true), text)
  over.GetLeft = function() return 1800 end; hover(50); local pt = UI.itemCard.points[1]; assert(pt[4] < 1800 and pt[4] >= 4, tostring(pt[4]))
  _G.Enum.TooltipDataLineType, _G.GameTooltip.SetHyperlink = nil, nil
end)

--------------------------------------------------------------------------------
-- Onglet Métiers
--------------------------------------------------------------------------------
local function craftSetup(opts)
  -- Boîte aux lettres : W.mail[i] = { sender, subject, money, invoice = { type, objet, caution } } ; l'or arrive après.
  _G.GetInboxHeaderInfo = function(i) local m = W.mail[i]; if m then return "icon", "paper", m[1], m[2], m[3], 0, 29, 0 end end
  _G.GetInboxInvoiceInfo = function(i) local v = W.mail[i] and W.mail[i].invoice; if v then return v[1], v[2], "Acheteur", 0, 0, v[3], 0 end end
  _G.TakeInboxMoney = function(i) W.took = (W.took or 0) + W.mail[i][3] end
  _G.AutoLootMailItem = _G.TakeInboxMoney
  _G.AUCTION_OUTBID_MAIL_SUBJECT = "Enchère dépassée pour %s"
  opts = opts or {}
  local ns = boot(opts)
  W.mail = {}
  W.zone = "Orgrimmar"; W.units.player = { name = "Moi" }
  W.items[16204] = { name = "Poussière d'illusion", sell = 0, quality = 1 }; W.ah[16204] = 5000
  fire("PLAYER_ENTERING_WORLD")
  return ns
end
local function gold(c) W.money = W.money + c; fire("PLAYER_MONEY") end
local function arrive() local n = W.took or 0; W.took = 0; gold(n) end

test("métiers : commissions de joueurs hors groupe, composants pas comptés, rendu de monnaie, croix, historique", function()
  local ns = craftSetup()
  local S, UI = ns.Session, ns.UI
  trade("Zoé", {}, {}, { gold = 50000 }); eq(S.In("craft", S.State), "stopped", "onglet Farming : rien ne change"); eq(S.State(), "stopped")
  UI.views.craft.scripts.OnClick(); eq(UI.View(), "craft"); UI.startBtn.scripts.OnClick()
  eq(S.Mode(), "craft"); eq(S.In("craft", S.State), "running"); eq(S.In("farm", S.State), "stopped")
  wait(600); trade("Zoé", { { 16204, 4 } }, {}, { gold = 50000 })
  wait(600); trade("Ana", {}, { { 16204, 1 } }, { gold = 100000, pay = 20000 })
  wait(600); trade("Zoé", {}, {}, { gold = 30000 }); trade("Ana", { { 16204, 9 } }, {}) -- composants seuls : pas une commission
  local st = S.In("craft", S.Stats)
  eq(st.total, 160000); eq(st.items, 0, "composants du client : pas du gain"); eq(st.gph, 320000); eq(st.cost, 0)
  UI.Refresh(); eq(plain(UI.totalCard.value.text), "16po"); eq(plain(UI.tiles[1].value.text), "3 · 6 / h"); eq(plain(UI.tiles[2].value.text), "5po 33pa"); eq(plain(UI.tiles[3].value.text), "16po")
  local r = UI.bottomScroll.rows
  assert(plain(r[1].left.text):find("Zoé", 1, true)); eq(plain(r[1].right.text), "+3po"); eq(plain(r[2].right.text), "+8po"); assert(not r[4] or not r[4].shown, "3 lignes")
  for _, d in ipairs(S.In("craft", UI.PayRows)) do d.tip(_G.GameTooltip) end
  -- la croix retire un paiement, puis le remet
  r[1].data.del(); eq(S.In("craft", S.Stats).total, 130000); eq(r[1].right.text, "pas compté"); r[1].data.del(); eq(S.In("craft", S.Stats).total, 160000)
  UI.craftTabs.clients.scripts.OnClick(); assert(plain(r[1].left.text):find("^%d+:%d+  2× Zoé$"), r[1].left.text)
  trade("Petit", {}, {}, { gold = 100 }); UI.Refresh(); assert(plain(r[1].left.text):find("1× Petit", 1, true), "le dernier qui paie en haut, même pour peu"); assert(plain(r[3].left.text):find("1× Ana", 1, true))
  trade("Ana", {}, {}, { gold = 100 }); UI.Refresh(); assert(plain(r[1].left.text):find("2× Ana", 1, true), "un ancien client qui repaie remonte")
  local tr = S.In("craft", S.Get).trades; tr[#tr], tr[#tr - 1] = nil, nil
  -- gardé après /reload, puis rangé à part dans l'historique
  ns = boot({ charDB = ns.char, db = ns.db, t = W.t, items = W.items, ah = W.ah }); S, UI = ns.Session, ns.UI
  W.zone = "Orgrimmar"; eq(S.In("craft", S.Get).running, true); eq(UI.View(), "craft")
  UI.resetBtn.scripts.OnClick(); local h = ns.char.history[1]
  eq(h.craft, true); eq(h.total, 160000); eq(h.pays.n, 3); eq(#h.clients, 2); eq(h.zone, "Orgrimmar")
  eq(#S.In("farm", S.ZoneList), 0); eq(#S.In("dungeon", S.ZoneList), 0); eq(#S.In("craft", S.ZoneList), 1)
  UI.craftTabs.history.scripts.OnClick(); eq(UI.histRows[1].left.text, "Orgrimmar"); UI.histRows[2].data.tip(_G.GameTooltip); UI.histRows[2].data.click()
  eq(plain(UI.detail.rows[1].left.text), "Échanges"); eq(plain(UI.detail.rows[1].right.text), "16po"); eq(plain(UI.detail.rows[2].left.text), "Clients")
end)

test("métiers : or du courrier, vente HV sans la caution, mise rendue et personnage à soi pas comptés", function()
  local ns = craftSetup({ db = { myChars = { Banque = true } } })
  local S, UI = ns.Session, ns.UI
  local function total() return S.In("craft", S.Stats).total end
  W.mail = { { "Bob", "merci !", 50000 } }; fire("MAIL_SHOW"); _G.TakeInboxMoney(1); arrive(); eq(S.In("craft", S.State), "stopped", "chrono jamais lancé, onglet Farming")
  UI.SetView("craft"); S.StartOnly("craft"); wait(60)
  _G.TakeInboxMoney(1); eq(total(), 0, "pas avant que l'or arrive"); arrive(); eq(total(), 50000)
  W.mail = { { "Hôtel des ventes", "Vendu", 104500, invoice = { "seller", "Épée", 4500 } } }
  _G.AutoLootMailItem(1); arrive(); eq(total(), 150000, "la caution était déjà à moi")
  -- double clic sur le même courrier : compté une fois
  W.mail = { { "Léa", "enchant", 20000 } }; _G.TakeInboxMoney(1); W.took = 0; _G.TakeInboxMoney(1); arrive(); eq(total(), 170000)
  wait(20)
  W.mail = { { "Hôtel des ventes", "Enchère dépassée pour Épée", 70000 }, { "Banque", "", 990000 } }
  _G.TakeInboxMoney(1); arrive(); _G.TakeInboxMoney(2); arrive(); eq(total(), 170000)
  assert(chatHas("ta mise rendue par l'HV") and chatHas("un de tes personnages"))
  -- deux courriers arrivés ensemble
  W.mail = { { "Ana", "", 10000 }, { "Eve", "", 25000 } }; _G.TakeInboxMoney(1); _G.TakeInboxMoney(2); arrive(); eq(total(), 205000)
  -- courrier pris par un addon sans passer par nous : compté, sans nom ; timbre payé : rien
  gold(5000); eq(total(), 210000); gold(-30); eq(total(), 210000)
  -- échange devant la boîte aux lettres : une seule fois
  trade("Max", {}, {}, { gold = 40000 }); gold(40000); eq(total(), 250000)
  fire("MAIL_CLOSED"); wait(10); gold(12345); eq(total(), 250000, "marchand, boîte fermée : rien")
  UI.Refresh(); eq(plain(UI.tiles[3].value.text), "4po"); eq(plain(UI.tiles[4].value.text), "11po"); eq(plain(UI.tiles[5].value.text), "10po")
  -- en pause : plus rien
  UI.startBtn.scripts.OnClick(); fire("MAIL_SHOW"); gold(5000); trade("Max", {}, {}, { gold = 40000 }); eq(total(), 250000)
  -- une mise rendue se recompte d'un clic
  for _, d in ipairs(S.In("craft", UI.PayRows)) do if d.muted then d.del(); break end end
  eq(total(), 1240000)
end)

test("métiers : un seul chrono, démarre au premier paiement, rend la main au farm et au donjon", function()
  local ns = craftSetup()
  local S, UI = ns.Session, ns.UI
  W.items[10] = { name = "Soie", sell = 150 }
  -- onglet Métiers affiché : le premier paiement lance le chrono ; après Annuler, non
  UI.SetView("craft"); trade("Zoé", {}, {}, { gold = 50000 }); eq(S.Mode(), "craft"); eq(S.In("craft", S.Stats).total, 50000)
  UI.cancelBtn.scripts.OnClick(); trade("Zoé", {}, {}, { gold = 50000 }); eq(S.Mode(), "farm"); eq(S.In("craft", S.State), "stopped")
  -- farm en cours : un paiement ne le coupe pas ; Démarrer sur Métiers le met en pause
  S.StartOnly("farm"); trade("Zoé", {}, {}, { gold = 50000 }); eq(S.Mode(), "farm"); eq(S.In("craft", S.State), "stopped")
  UI.startBtn.scripts.OnClick(); eq(S.Mode(), "craft"); eq(S.In("farm", S.Get).running, false)
  fire("CHAT_MSG_LOOT", lootMsg(10, 3)); eq(S.In("farm", S.Get).items[10], nil); eq(S.In("craft", S.Get).items[10], nil, "Métiers ne compte pas le butin")
  -- un monstre tué : retour au farm
  S.AddKill("Bandit"); eq(S.Mode(), "farm"); eq(S.Get().kills, 1); eq(S.Get().running, true); eq(UI.View(), "farm"); eq(S.In("craft", S.Get).running, false)
  -- farm arrêté à la main : il le reste
  S.Pause(); UI.SetView("craft"); UI.startBtn.scripts.OnClick(); S.AddKill("Bandit"); eq(S.Mode(), "craft"); eq(S.In("farm", S.Get).kills, 1)
  for _, c in ipairs({ "stats", "etat", "pause", "start", "metiers", "historique" }) do ns.Commands.Handle(c) end
  eq(S.In("craft", S.Get).running, true)
  -- donjon : Métiers en pause, puis reprend en sortant si le donjon n'a rien compté
  ns = dungeonSetup(); S, UI = ns.Session, ns.UI
  UI.SetView("craft"); S.StartOnly("craft"); go(RAID); eq(S.Mode(), "dungeon"); eq(UI.View(), "dungeon"); eq(S.In("craft", S.Get).running, false)
  go(nil); eq(S.Mode(), "craft"); eq(UI.View(), "craft")
  -- conso bue en capitale : pas pour Métiers
  W.items[13444] = { name = "Potion de mana majeure", sell = 500, class = 0 }; ns.Supplies.Add(13444); eq(next(S.In("craft", S.Get).used), nil)
end)

test("métiers : trois onglets en haut, rien ne se chevauche ni ne dépasse, à toutes les tailles", function()
  local ns = craftSetup()
  local UI, f = ns.UI, ns.UI.frame
  UI.SetView("craft"); ns.Session.StartOnly("craft"); trade("Zoé", {}, {}, { gold = 50000 })
  for w = UI.MIN_W, UI.MAX_W, 2 do
    f:SetSize(w, 600)
    local right = 12 + UI.views.farm.width + UI.views.dungeon.width + UI.views.craft.width
    assert(right <= w - 79 - UI.resetOnlyBtn.width, "largeur " .. w .. " : onglets sur Reset GFT")
  end
  for h = 80, 900, 5 do f:SetSize(340, h); UI.Refresh(); assert(UI.used <= h - 6, h); eq(UI.craftTabs.pays.shown, UI.mode == "tabs"); eq(UI.tabs.mobs.shown, false); eq(UI.lootCheck.shown, false) end
  for _, v in ipairs(ns.Session.MODES) do UI.SetView(v); for _, x in ipairs(ns.Session.MODES) do eq(UI.views[x].active, x == v) end end
  UI.SetView("farm"); eq(UI.craftTabs.pays.shown, false)
end)

test("autonome : aucun autre addon nommé dans le code, sauf Auctionator en option", function()
  for _, f in ipairs({ "GoldFarmTool.toc", "Dungeon.lua", "DungeonUI.lua", "Bosses.lua", "UI.lua", "Loot.lua" }) do
    local h = assert(io.open(ADDON_DIR .. f)); local text = h:read("a"); h:close()
    for _, bad in ipairs({ "ForeverDungeonJournal", "Dungeon Journal", "Deps" }) do assert(not text:find(bad, 1, true), f .. " : " .. bad) end
  end
end)

print(("\n%d ok, %d échec(s)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
