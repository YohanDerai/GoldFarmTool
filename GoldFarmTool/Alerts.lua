-- Alerts.lua : alerte sacs presque pleins, alerte fin du run (objectif d'1 heure), objectif d'or atteint.
local _, ns = ...
local L = ns.L
local A = ns.Module("Alerts")

A.bagWarned = false

function A.Warn(msg)
  ns.Print("|cffff4040" .. msg .. "|r")
  local rw = _G.RaidNotice_AddMessage
  if type(rw) == "function" and _G.RaidWarningFrame and _G.ChatTypeInfo then
    pcall(rw, _G.RaidWarningFrame, msg, _G.ChatTypeInfo["RAID_WARNING"])
  end
  if ns.db.sound and _G.PlaySound then
    local kit = _G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING or 8959
    pcall(_G.PlaySound, kit)
  end
end

-- Places libres dans les sacs 0 à 4 (sacs spéciaux exclus : herbes, minerai...).
function A.FreeSlots()
  local C = _G.C_Container
  local getFree = (C and C.GetContainerNumFreeSlots) or _G.GetContainerNumFreeSlots
  if type(getFree) ~= "function" then return nil end
  local free = 0
  for bag = 0, 4 do
    local n, family = ns.Call(getFree, bag)
    if type(n) == "number" and (family == nil or family == 0) then free = free + n end
  end
  return free
end

function A.CheckBags()
  local limit = ns.db.bagAlert or 0
  local free = A.FreeSlots()
  A.free = free
  if not free or limit <= 0 then return end
  if free <= limit then
    if not A.bagWarned then
      A.bagWarned = true
      A.lastWarn = ns.now()
      A.Warn(free == 0 and L"Gold Farm Tool : sacs PLEINS ! Va vendre." or (L"Gold Farm Tool : plus que %d place(s) dans les sacs !"):format(free))
    end
  elseif free > limit + 1 then
    A.bagWarned = false -- on réarme après un passage chez le marchand
  end
end

function A.CheckGoal()
  if ns.Session.Mode() == "dungeon" then return end -- l'objectif d'une heure ne concerne que le farming
  local s = ns.Session.Get()
  local goal = (ns.db.goalMinutes or 0) * 60
  if goal <= 0 or s.goalAlerted or not s.running then return end
  if ns.Session.Elapsed() >= goal then
    s.goalAlerted = true
    local st = ns.Session.Stats()
    A.Warn((L"Gold Farm Tool : run de %d min terminé ! %s gagnés (%s/h)."):format(
      ns.db.goalMinutes, ns.FormatMoney(st.total, true), ns.FormatMoney(st.gph or 0, true)))
  end
end

function A.CheckTarget()
  if (ns.db.goldGoal or 0) <= 0 then return end
  local s = ns.Session.Get()
  if s.targetAlerted then return end
  local st = ns.Session.Stats()
  if st.target and st.total >= st.target then
    s.targetAlerted = true
    A.Warn((L"Gold Farm Tool : objectif atteint ! %s en %s."):format(ns.FormatMoney(st.total, true), ns.FormatTime(st.elapsed)))
  end
end

function A.Init()
  ns.On("BAG_UPDATE_DELAYED", function() A.CheckBags(); ns.Fire("GPH_UPDATE") end)
  ns.On("PLAYER_ENTERING_WORLD", function() A.CheckBags() end)
  ns.On("UI_ERROR_MESSAGE", function(_, _, msg)
    if msg and msg == _G.ERR_INV_FULL and ns.now() - (A.lastWarn or 0) > 20 then
      A.bagWarned = false; A.CheckBags()
    end
  end)
end
