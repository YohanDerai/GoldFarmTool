-- Banc d'essai des performances (hors jeu). Lancer depuis GPH : lua development/tests/bench.lua development/tests/run_tests.lua
local testFile = arg[1]
local src = assert(io.open(testFile, "r")):read("a")
local cut = src:find("%-%- Mini framework")
src = src:sub(1, cut - 1)
-- compteur d'appels à l'API des cadres (proxy du coût en jeu)
src = src:gsub('return setmetatable%(f, { __index = function%(_, k%) return methods%[k%]',
  'return setmetatable(f, { __index = function(_, k) API = API + 1; return methods[k]')
src = "API = 0\n" .. src
arg = { [0] = testFile }
src = src .. [[
local function measure(name, n, fn)
  collectgarbage(); collectgarbage("stop")
  local m0, a0, t0 = collectgarbage("count"), API, os.clock()
  for i = 1, n do fn(i) end
  local t1, m1, a1 = os.clock(), collectgarbage("count"), API
  collectgarbage("restart")
  print(("%-34s %8.1f us/op  %8.0f octets/op  %6.1f appels API/op"):format(name, (t1 - t0) * 1e6 / n, (m1 - m0) * 1024 / n, (a1 - a0) / n))
end

local ns = boot()
for i = 1, 80 do W.items[1000 + i] = { name = "Objet " .. i, sell = 100 + i, quality = (i % 4), class = (i % 3 == 0) and 4 or 7 } ; W.ah[1000 + i] = 500 + i * 7 end
ns.Session.Start()
for i = 1, 80 do
  W.loot = { { sources = { mobGUID(i), 1 }, id = 1000 + i } }
  fire("LOOT_READY")
  fire("CHAT_MSG_LOOT", lootMsg(1000 + i, 1 + i % 3))
  fire("CHAT_MSG_MONEY", "Vous ramassez 1 Argent, 5 Cuivre")
  wait(1)
end
flushAfters()
ns.UI.Show()
ns.UI.SetSize("grand")
W.combat = true
W.units.nameplate1 = { guid = mobGUID(500), name = "Loup", threat = 1, combat = true }
W.units.party1 = { guid = "Player-1-0001", name = "Ami", combat = true }
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
measure("UNIT_HEALTH (monstre engagé)", 20000, function() fire("UNIT_HEALTH", "nameplate1") end)
measure("UNIT_HEALTH (joueur du groupe)", 20000, function() fire("UNIT_HEALTH", "party1") end)
measure("Kills.ScanAll (en combat)", 2000, function() ns.Kills.ScanAll() end)
for _, tab in ipairs({ "mobs", "sources", "history" }) do
  ns.db.tab = tab; ns.UI.Layout()
  measure("UI.onTick farming/" .. tab, 300, function() wait(1); ns.UI.onTick() end)
end
ns.db.tab = "mobs"; ns.UI.Layout()
measure("UI.Refresh complet farming", 300, function() ns.UI.Refresh() end)
measure("Session.Stats", 2000, function() ns.Session.Stats() end)
measure("ns.L", 100000, function() ns.L"Or ramassé" end)
measure("FormatMoney", 50000, function(i) ns.FormatMoney(i * 37, true) end)
-- fil de butin : 6 lignes à l'écran, une image
local H = ns.Hud
for i = 1, 6 do H.OnItem(ns.Session.Get().items[1000 + i], 1) end
measure("Hud : une image (fil affiché)", 20000, function() H.clock.scripts.OnUpdate(H.clock) end)
H.feed = {}
measure("Hud : une image (rien affiché)", 100000, function() H.clock.scripts.OnUpdate(H.clock) end)
measure("Butin ramassé (chat)", 2000, function(i) fire("CHAT_MSG_LOOT", lootMsg(1000 + (i % 80) + 1, 1)) end)
measure("Prices.Refresh (80 objets)", 200, function() ns.Session.RefreshPrices() end)
]]
local chunk = assert(load(src, "=bench"))
chunk()
