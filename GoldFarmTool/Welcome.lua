-- Welcome.lua : fenêtre de bienvenue (langue, thème) à la première connexion, puis le tutoriel, un bouton à la fois.
-- Pendant le tutoriel, le vrai bouton est entouré dans la fenêtre GFT.
local _, ns = ...
local UI, T = ns.UI, ns.Theme

local W, H = 430, 340

local TEXT = {
  fr = { theme = "Choisissez votre thème", later = "Langue et thème se changent à tout moment dans les options.",
    next = "Suivant", back = "Retour", tour = "Tutoriel", skip = "Passer", done = "C'est parti !",
    modernTip = "Simple et épuré, sans décor.",
    auroraTip = "Le ciel suit l'heure du jeu : aube, plein jour, coucher de soleil, aurore boréale.",
    zoneTip = "Le décor change avec la zone et le donjon : lave, jungle, désert, neige...",
    holoTip = "Du verre volcanique taillé, des angles coupés et du cyan.",
    classicTip = "L'interface d'origine : pierre, métal et boutons rouges.",
    classTip = "Aux couleurs de votre classe : il suit le personnage que vous jouez.",
    murlocTip = "Mrglglgl ! Fonds marins, algues et un petit murloc qui danse au clic.",
    factionTip = "Rouge et noir pour la Horde, bleu et or pour l'Alliance, avec le blason.",
    goblinTip = "Le temps, c'est de l'argent ! Un tas d'or et un gobelin.",
    scourgeTip = "Une nécropole dans la brume verte et une goule sur la fenêtre." },
  en = { theme = "Choose your theme", later = "Language and theme can be changed at any time in the options.",
    next = "Next", back = "Back", tour = "Tutorial", skip = "Skip", done = "Let's go!",
    modernTip = "Clean and simple, no scenery.",
    auroraTip = "The sky follows the in-game time: dawn, daylight, sunset, northern lights.",
    zoneTip = "The scenery changes with the zone and the dungeon: lava, jungle, desert, snow...",
    holoTip = "Cut volcanic glass, clipped corners and cyan.",
    classicTip = "The original interface: stone, metal and red buttons.",
    classTip = "In your class colors: it follows the character you play.",
    murlocTip = "Mrglglgl! Deep sea, kelp and a little murloc that dances when clicked.",
    factionTip = "Red and black for the Horde, blue and gold for the Alliance, with the crest.",
    goblinTip = "Time is money! A pile of gold and a goblin.",
    scourgeTip = "A necropolis in green mist and a ghoul on the window." },
}

-- view : onglet du haut à montrer. at : ce qu'on entoure (caché, par exemple fenêtre trop petite : toute la fenêtre).
local STEPS = {
  { view = "farm", at = function() return UI.views.farm, UI.views.dungeon end,
    fr = { "Farming et Donjon", "Chaque onglet a son compteur : son chrono, son or et son historique.\n\nEn entrant dans un donjon, Gold Farm Tool passe tout seul sur Donjon et met le farm en pause." },
    en = { "Farming and Dungeon", "Each tab is a separate counter: it has its own timer, gold and history.\n\nWhen you enter a dungeon, Gold Farm Tool switches to Dungeon by itself and pauses the farm." } },
  { view = "farm", at = function() return UI.startBtn end,
    fr = { "Démarrer / Pause", "Lance ou met en pause le chrono.\n\nPas besoin d'y penser en farm : il démarre tout seul au premier monstre tué ou au premier butin. En pause, plus rien n'est compté." },
    en = { "Start / Pause", "Starts or pauses the timer.\n\nNo need to think about it while farming: it starts by itself at the first kill or loot. While paused, nothing is counted." } },
  { view = "farm", at = function() return UI.cancelBtn end,
    fr = { "Annuler", "Remet tout à zéro sans rien enregistrer. Utile si le chrono tournait pour rien.\n\nÀ partir de 10 minutes, Gold Farm Tool demande confirmation. Le chrono attend ensuite un clic sur Démarrer." },
    en = { "Cancel", "Sets everything back to zero without saving. Useful if the timer was running for nothing.\n\nFrom 10 minutes on, Gold Farm Tool asks first. The timer then waits for a click on Start." } },
  { view = "farm", at = function() return UI.resetBtn end,
    fr = { "Reset", "Termine la session et l'enregistre dans l'historique. La suivante repart de zéro.\n\nÀ utiliser à la fin de chaque farm, pour comparer les zones entre elles." },
    en = { "Reset", "Ends the session and saves it to the history. The next one starts from zero.\n\nUse it at the end of every farm, to compare zones with each other." } },
  { view = "farm", at = function() return UI.gphCard, UI.totalCard end,
    fr = { "Or / heure et Total", "Total : l'or ramassé, plus la valeur des objets, moins les consommables utilisés.\n\nOr / heure : ce que rapporterait une heure entière à ce rythme. Le prix d'un élixir y est réparti sur la durée de son effet. La petite courbe montre son évolution depuis le début de la session." },
    en = { "Gold / hour and Total", "Total: looted gold, plus the value of the items, minus the consumables used.\n\nGold / hour: what a full hour would bring at this pace. An elixir's price is spread over how long it lasts. The small curve shows how it has changed since the session started." } },
  { view = "farm", at = function() return UI.stats end,
    fr = { "Net HDV et Vente PNJ", "La valeur du butin à l'hôtel des ventes (net : les 5 % gardés par l'HV sont déduits), et chez un marchand.\n\nImportant : ouvrir l'hôtel des ventes une fois. Gold Farm Tool y relève les prix tout seul, sans aucun autre addon." },
    en = { "Net AH and vendor value", "What the loot is worth at the auction house (net: the 5% auction cut is taken off), and at a vendor.\n\nImportant: open the auction house once. Gold Farm Tool records the prices by itself, no other addon needed." } },
  { view = "farm", at = function() return UI.lootCheck end,
    fr = { "Objets ramassés", "La liste du butin, avec le prix à l'hôtel des ventes (HV) et chez un marchand (PNJ).\n\nUn clic sur ce titre replie ou déplie la liste." },
    en = { "Looted items", "The loot list, with auction house (AH) and vendor prices.\n\nClick this title to fold or unfold the list." } },
  { view = "farm", at = function() return UI.tabs.mobs end,
    fr = { "Monstres", "Les monstres tués : combien, ce qu'ils ont rapporté, et la moyenne par kill.\n\nIdéal pour savoir lesquels valent le coup." },
    en = { "Monsters", "The monsters killed: how many, what they brought, and the average per kill.\n\nIdeal to know which ones are worth it." } },
  { view = "farm", at = function() return UI.tabs.sources end,
    fr = { "Récolte", "Le même détail par activité : pêche, plantes, filons, dépeçage, coffres et malles.\n\nBonus pour la pêche : un remous élémentaire pêché reste affiché sur la minicarte, avec un minuteur." },
    en = { "Gathering", "The same details by activity: fishing, herbs, veins, skinning, chests and containers.\n\nFishing bonus: an elemental pool you fished stays on the minimap, with a timer." } },
  { view = "farm", at = function() return UI.tabs.history end,
    fr = { "Historique", "Toutes les sessions enregistrées, rangées par zone, avec l'or par heure de chacune.\n\nUn clic sur une zone montre ses sessions. La croix rouge supprime une ligne." },
    en = { "History", "All saved sessions, sorted by zone, each with its gold per hour.\n\nClick a zone to see its sessions. The red cross deletes a line." } },
  { view = "dungeon", at = function() return UI.views.dungeon end,
    fr = { "L'onglet Donjon", "Le chrono démarre au premier combat (ou dès l'entrée, ou à la main : voir les options) et s'arrête en sortant du donjon.\n\nUne session peut contenir plusieurs runs : chaque run est chronométré à part." },
    en = { "The Dungeon tab", "The timer starts at the first fight (or when you enter, or by hand: see the options) and stops when you leave the dungeon.\n\nA session can hold several runs: each run is timed separately." } },
  { view = "dungeon", at = function() return UI.resetBtn end,
    fr = { "Reset, en donjon", "Enregistre la session et réinitialise aussi le donjon dans le jeu.\n\nIl faut être sorti du donjon et, en groupe, en être le chef." },
    en = { "Reset, in dungeons", "Saves the session and also resets the dungeon in the game.\n\nYou must be outside the dungeon and, in a group, be its leader." } },
  { view = "dungeon", at = function() return UI.resetOnlyBtn end,
    fr = { "Reset GFT", "Enregistre la session, sans toucher au donjon dans le jeu.\n\nUtile quand quelqu'un d'autre s'occupe des resets." },
    en = { "Reset GFT", "Saves the session without touching the dungeon in the game.\n\nUseful when someone else takes care of the resets." } },
  { view = "dungeon", at = function() return UI.bossPane, nil, UI.dungeonTabs.bosses end,
    fr = { "Les portraits des boss", "Ils apparaissent en entrant dans un donjon et disparaissent en sortant.\n\nClic gauche : cible le boss s'il est assez proche.\nClic droit : montre ses loots et leurs prix.\nClic molette : le marque mort ou vivant, en cas d'erreur." },
    en = { "Boss portraits", "They appear when you enter a dungeon and disappear when you leave.\n\nLeft-click: targets the boss if it is close enough.\nRight-click: shows its loot and prices.\nMiddle-click: marks it dead or alive, in case of a mistake." } },
  { view = "dungeon", at = function() return UI.bossPane, nil, UI.dungeonTabs.bosses end,
    fr = { "La couleur des cercles", "|cffd9ad4dDoré|r : boss.   |cff5cadffBleu|r : boss rare.\n|cffff8000Orange|r : un rare a été aperçu, peut-être celui-ci.\n|cff40ff40Vert|r : boss trouvé.\nGris avec une croix rouge : mort.\n\nUn rare aperçu ou trouvé scintille jusqu'à sa mort." },
    en = { "Circle colors", "|cffd9ad4dGold|r: boss.   |cff5cadffBlue|r: rare boss.\n|cffff8000Orange|r: a rare was spotted, maybe this one.\n|cff40ff40Green|r: boss found.\nGrey with a red cross: dead.\n\nA spotted or found rare twinkles until it dies." } },
  { view = "dungeon", at = function() return UI.dungeonTabs.bosses end,
    fr = { "Chercher les rares", "Une loupe sur l'onglet Boss ? Le donjon a des rares. L'onglet ouvert, cliquer encore dessus essaie de tous les cibler. Dans le donjon et hors combat seulement.\n\nTrouvé : un crâne apparaît sur sa tête. Rien ? Le jeu ne voit pas loin : recliquer en avançant." },
    en = { "Find rares", "A magnifying glass on the Boss tab? This dungeon has rares. With the tab open, click it again to try to target them all. Only inside the dungeon and out of combat.\n\nFound: a skull appears above its head. Nothing? The game can't see far: click again as you move on." } },
  { view = "dungeon", at = function() return UI.arrow end,
    fr = { "Tous les donjons", "Cette flèche ouvre la liste de tous les donjons, avec le niveau de leurs boss. Même hors donjon.\n\nUn clic sur un donjon déplie ses boss. Un clic sur un boss déplie ses loots et leurs prix." },
    en = { "All dungeons", "This arrow opens the list of all dungeons, with the level of their bosses. Even outside a dungeon.\n\nClick a dungeon to unfold its bosses. Click a boss to unfold its loot and prices." } },
  { view = "dungeon", at = function() return UI.dungeonTabs.loot, UI.dungeonTabs.history end,
    fr = { "Butin, Conso et Historique", "Butin : les objets ramassés pendant la session, avec leurs prix. Échange du butin avec un membre du groupe : GFT le compte et calcule la part de chacun.\n\nConso : les élixirs, potions et autres consommables utilisés. Leur prix à l'HV est retiré de l'or gagné.\n\nHistorique : les runs de la session en cours, puis chaque donjon avec son or par heure et son meilleur temps." },
    en = { "Loot, Consumes and History", "Loot: the items looted during the session, with their prices. Trade loot with a group member: GFT counts it and works out each share.\n\nConsumes: the elixirs, potions and other consumables used. Their AH price is taken off the gold earned.\n\nHistory: the runs of the current session, then each dungeon with its gold per hour and best time." } },
  { view = "dungeon", at = function() return UI.resetBar end,
    fr = { "La barre des resets", "Le jeu autorise 5 resets par heure, tous donjons confondus, raids compris. Une case pleine est disponible ; les autres affichent le temps d'attente.\n\nUn clic réinitialise le donjon dans le jeu, et le chrono continue : parfait pour enchaîner les runs." },
    en = { "The resets bar", "The game allows 5 resets per hour, all dungeons together, raids included. A full slot is available; the others show the waiting time.\n\nOne click resets the dungeon in the game and the timer keeps going: perfect for back-to-back runs." } },
  { view = "craft", at = function() return UI.views.craft end,
    fr = { "L'onglet Métiers", "Pour ceux qui enchantent ou fabriquent pour les autres, posés en capitale.\n\nClique sur Démarrer : l'or reçu en échange et l'or pris dans le courrier sont comptés, avec le nom du client. Les composants qu'il fournit ne comptent pas.\n\nUn paiement en trop ? La croix rouge le retire." },
    en = { "The Crafting tab", "For those who enchant or craft for other players, standing in a city.\n\nClick Start: the gold you receive in trades and take from the mailbox is counted, with the customer's name. The materials they provide are not counted.\n\nA payment that should not be there? The red cross removes it." } },
  { view = "farm", at = function() return UI.gear end,
    fr = { "Les options", "Fond, taille des portraits, taille générale, langue, thème, et ce tutoriel. Un clic droit sur la fenêtre les ouvre aussi.\n\nLa fenêtre se déplace à la souris et se redimensionne par ses bords." },
    en = { "Options", "Background, portrait size, overall size, language, theme, and this tutorial. Right-clicking the window opens them too.\n\nDrag the window to move it, and drag its edges to resize it." } },
  { view = "farm", at = function() return UI.closeBtn end,
    fr = { "Fermer et rouvrir", "La croix cache la fenêtre, mais Gold Farm Tool continue de compter.\n\nPour la rouvrir : |cffffd100/gft|r dans le chat. Toutes les commandes : |cffffd100/gft aide|r.\n\nBon farm !" },
    en = { "Close and reopen", "The cross hides the window, but Gold Farm Tool keeps counting.\n\nTo open it again: |cffffd100/gft|r in chat. All commands: |cffffd100/gft help|r.\n\nHappy farming!" } },
}
UI.STEPS, UI.WELCOME_TEXT = STEPS, TEXT

local function tr(k) return TEXT[ns.Lang()][k] end

--------------------------------------------------------------------------------
-- Cadre qui clignote autour du vrai bouton
--------------------------------------------------------------------------------
local function visible(f) return f and f:IsVisible() and f or nil end

local function spotlight(step)
  local s = UI.spot
  if not s then
    s = _G.CreateFrame("Frame", nil, _G.UIParent)
    UI.spot = s
    s:SetFrameStrata("HIGH")
    s.box = T.Box(s, "OVERLAY", 2)
    s.pulse = s:CreateAnimationGroup()
    s.pulse:SetLooping("BOUNCE")
    local fade = s.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.6)
  end
  if not step then s:Hide(); return end
  local a, b, other = step.at() -- de a jusqu'à b ; a caché : other, sinon toute la fenêtre
  if not visible(a) then a, b = visible(other) or UI.frame, nil end
  s.target = a
  s:ClearAllPoints()
  s:SetPoint("TOPLEFT", a, "TOPLEFT", -4, 4)
  s:SetPoint("BOTTOMRIGHT", visible(b) or a, "BOTTOMRIGHT", 4, -4)
  T.PaintBox(s.box, { 1, 0.25, 0.2 }, 1)
  s:Show()
  s.pulse:Play()
end

--------------------------------------------------------------------------------
-- Fenêtre
--------------------------------------------------------------------------------
-- Petit aperçu d'un thème, toujours dessiné avec ses propres couleurs.
local function themeCard(parent, key, x, y)
  local th = T.THEMES[key]
  local c = _G.CreateFrame("Button", nil, parent)
  c:SetSize(78, 94)
  c:SetPoint("TOPLEFT", x, y)
  c.box = T.Box(c, "OVERLAY", 2)
  local p = _G.CreateFrame("Frame", nil, c)
  p:SetSize(68, 54)
  p:SetPoint("TOP", 0, -8)
  p.bg = p:CreateTexture(nil, "BACKGROUND")
  p.bg:SetAllPoints(p)
  T.Decorate(p, 1, key)
  local function text(size, color, str, y)
    local fs = p:CreateFontString(nil, "OVERLAY", "GPHFontBold")
    pcall(fs.SetFont, fs, T.FONT, size, "")
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetPoint("TOPLEFT", 6, y)
    fs:SetText(str)
  end
  text(13, th.text, "01:24:36", -5)
  text(10, th.green, "42 / h", -21)
  c.preview = p
  local b = T.Button(p, "Reset", 40, 15, key)
  b:SetPoint("BOTTOMLEFT", 6, 6)
  b:EnableMouse(false) -- le clic va à la carte
  c.name = T.Text(c, "Small")
  c.name:SetPoint("CENTER", c, "BOTTOM", 0, 17)
  c.name:SetJustifyH("CENTER")
  c:SetScript("OnClick", function() UI.SetTheme(key) end)
  return c
end

local function wrapped(parent, font, color, y, center)
  local fs = T.Text(parent, font, color)
  fs:SetPoint("TOPLEFT", 22, y)
  fs:SetWidth(W - 44)
  fs:SetJustifyH(center and "CENTER" or "LEFT")
  if fs.SetWordWrap then fs:SetWordWrap(true) end
  return fs
end

local function create()
  if UI.welcome then return UI.welcome end
  local f = _G.CreateFrame("Frame", "GPHWelcome", _G.UIParent)
  UI.welcome = f
  f:SetSize(W, H)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints(f)
  T.Close(f, function() f:Hide() end):SetPoint("TOPRIGHT", -6, -6)
  if type(_G.UISpecialFrames) == "table" then table.insert(_G.UISpecialFrames, "GPHWelcome") end -- Échap la ferme

  -- Page 1 : merci + langue, dans les deux langues
  local hello = _G.CreateFrame("Frame", nil, f)
  f.hello = hello
  hello:SetAllPoints(f)
  wrapped(hello, "Timer", T.gold, -34, true):SetText("Gold Farm Tool")
  wrapped(hello, "Tab", nil, -72, true):SetText("Thank you for installing Gold Farm Tool!\nMerci d'avoir installé Gold Farm Tool !")
  wrapped(hello, "Body", T.muted, -126, true):SetText("Choose your language\nChoisissez votre langue")
  f.lang = {}
  for i, k in ipairs({ "en", "fr" }) do
    local b = T.Button(hello, k == "en" and "English" or "Français", 130, 32)
    b:SetPoint("TOP", i == 1 and -72 or 72, -178)
    b:SetScript("OnClick", function() UI.SetLang(k); UI.ShowPage(1) end)
    f.lang[k] = b
  end

  -- Page 2 : thème
  local look = _G.CreateFrame("Frame", nil, f)
  f.look = look
  look:SetAllPoints(f)
  f.lookTitle = wrapped(look, "Big", T.gold, -26, true)
  f.cards = {}
  for i, k in ipairs(T.KEYS) do -- deux rangées de cinq
    local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
    f.cards[k] = themeCard(look, k, 16 + col * 80, -58 - row * 98)
  end
  f.lookTip = wrapped(look, "Body", nil, -258, true)
  f.lookLater = wrapped(look, "Tiny", T.muted, -280, true)

  -- Tutoriel : un bouton par page
  local tour = _G.CreateFrame("Frame", nil, f)
  f.tour = tour
  tour:SetAllPoints(f)
  f.title = wrapped(tour, "Big", T.gold, -24)
  f.title:SetWidth(W - 60)
  f.text = wrapped(tour, "Body", nil, -58)
  if f.text.SetSpacing then f.text:SetSpacing(3) end

  f.back = T.Button(f, "", 84, 24)
  f.back:SetPoint("BOTTOMLEFT", 20, 18)
  f.back:SetScript("OnClick", function() UI.ShowPage(UI.page - 1) end)
  f.skip = T.Button(f, "", 70, 24)
  f.skip:SetPoint("BOTTOMRIGHT", -126, 18)
  f.skip:SetScript("OnClick", function() f:Hide() end)
  f.next = T.Button(f, "", 100, 24)
  f.next:SetPoint("BOTTOMRIGHT", -20, 18)
  f.next:SetScript("OnClick", function()
    if UI.page > #STEPS then f:Hide() else UI.ShowPage(UI.page + 1) end
  end)
  f.count = T.Text(f, "Small", T.muted)
  f.count:SetPoint("BOTTOMLEFT", 116, 24)
  f:SetScript("OnHide", function()
    if f:IsShown() then return end -- toute l'interface est cachée (Alt+Z) : ce n'est pas une fermeture
    ns.db.welcomed = true
    spotlight(nil)
    UI.EndTour()
  end)
  f:Hide()
  UI.ApplyStyle()
  return f
end

-- Textes et couleurs, dans la langue et le thème en cours.
function UI.MarkWelcome()
  local f, n = UI.welcome, UI.page
  if not f or not n then return end
  local step = STEPS[n - 1]
  f.back:SetText(tr("back"))
  f.skip:SetText(tr("skip"))
  f.next:SetText(tr(n == 1 and "tour" or n > #STEPS and "done" or "next"))
  f.next:SetTint(T.green)
  f.count:SetText(step and (n - 1) .. " / " .. #STEPS or "")
  if step then
    f.title:SetText(step[ns.Lang()][1])
    f.text:SetText(step[ns.Lang()][2])
  end
  for k, b in pairs(f.lang) do b:SetTint(k == ns.Lang() and T.gold or nil) end
  for k, c in pairs(f.cards) do
    T.PaintBox(c.box, T.gold, k == T.key and 1 or 0)
    c.name:SetText((ns.L(T.NAMES[k]):gsub(" ", "\n"))) -- deux mots : deux lignes
    T.Color(c.name, k == T.key and T.gold or T.muted)
  end
  f.lookTitle:SetText(tr("theme"))
  f.lookTip:SetText(tr(T.key .. "Tip"))
  f.lookLater:SetText(tr("later"))
end

-- L'onglet du haut d'avant le tutoriel revient à la fin (sauf si on est entré dans un donjon).
function UI.EndTour()
  local view = UI.tourView
  UI.tourView = nil
  if view then UI.SetView(ns.char.inDungeon and "dungeon" or view) end
end

-- Page 0 : bienvenue, 1 : thème, 2 et plus : tutoriel.
function UI.ShowPage(n)
  local f = create()
  UI.page = n
  for p, on in pairs({ [f.hello] = n == 0, [f.look] = n == 1, [f.tour] = n > 1, [f.back] = n > 0, [f.next] = n > 0, [f.skip] = n > 0 and n <= #STEPS }) do
    if on then p:Show() else p:Hide() end
  end
  UI.MarkWelcome()
  local step = STEPS[n - 1]
  f:Show()
  if not step then
    spotlight(nil)
    UI.EndTour()
    if not f.placed then f:ClearAllPoints(); f:SetPoint("CENTER", 0, 60); f.placed = "center" end
    return
  end
  if not UI.tourView then
    UI.tourView = UI.View()
    UI.Show()
    UI.PlaceBeside(f, W + 20) -- à côté de GFT, pour voir les boutons entourés
    f.placed = "beside"
  end
  UI.SetView(step.view)
  spotlight(step)
end

function UI.StartTour() UI.ShowPage(2) end

-- Première connexion après l'installation. Jamais en plein combat.
function UI.CheckWelcome()
  if ns.db.welcomed or UI.welcome and UI.welcome:IsShown() or ns.Call("InCombatLockdown") then return end
  UI.ShowPage(0)
end

ns.Module("Welcome").Init = function()
  ns.On("PLAYER_ENTERING_WORLD", function()
    if not ns.db.welcomed and _G.C_Timer then _G.C_Timer.After(2, UI.CheckWelcome) end
  end)
  ns.On("PLAYER_REGEN_ENABLED", function() UI.CheckWelcome() end)
end
