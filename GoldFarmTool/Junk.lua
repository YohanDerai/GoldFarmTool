-- Junk.lua : vente des objets gris en ouvrant un marchand, total dans le chat.
-- Si un autre addon vend déjà les gris (Scrap, Peddler, Leatrix Plus, ElvUI...), GFT lui laisse la main :
-- deux addons qui vendent en même temps se marchent dessus (messages d'erreur, ventes en double dans le chat).
local _, ns = ...
local L = ns.L
local J = ns.Module("Junk")

J.BATCH = 10   -- objets vendus par vague
J.DELAY = 0.3  -- secondes entre deux vagues : le serveur refuse les ventes trop rapides
J.WAIT = 0.5   -- attente après l'ouverture du marchand : un autre addon passe d'abord, GFT vend ce qui reste
J.merchant = false
J.selling = nil

-- Addons qui vendent les gris. check : le réglage est-il activé (addons qui font beaucoup d'autres choses) ?
J.SELLERS = {
  { "Scrap" }, { "Peddler" }, { "Dejunk" }, { "SellJunk" }, { "AutoSellJunk" }, { "AutoVendor" }, { "Vendor" },
  { "JunkSeller" }, { "AutoSell" }, { "SimpleAutoSell" }, { "AutoSellGrey" }, { "AutoSellGray" },
  { "Leatrix_Plus", "Leatrix Plus", function()
    local db = _G.LeaPlusDB
    return type(db) == "table" and db.AutoSellJunk == "On"
  end },
  { "ElvUI", "ElvUI", function()
    local E = type(_G.ElvUI) == "table" and _G.ElvUI[1]
    local g = type(E) == "table" and type(E.db) == "table" and E.db.general
    return type(g) == "table" and g.vendorGrays and true or false
  end },
}

local function loaded(name)
  local A = _G.C_AddOns
  local fn = (A and A.IsAddOnLoaded) or _G.IsAddOnLoaded
  return type(fn) == "function" and ns.Call(fn, name) and true or false
end

-- Nom de l'addon qui vend déjà les gris, ou nil.
function J.Owner()
  for _, s in ipairs(J.SELLERS) do
    if loaded(s[1]) then
      local ok, on = true, true
      if s[3] then ok, on = pcall(s[3]) end
      if ok and on then return s[2] or s[1] end
    end
  end
  return nil
end

function J.OwnerText()
  local other = J.Owner()
  return other and " " .. (L"(laissée à %s, qui vend déjà les gris)"):format(other) or ""
end

-- Objet d'une case des sacs : id, quantité, qualité, sans valeur, verrouillé.
function J.Slot(bag, slot)
  local C = _G.C_Container
  if C and type(C.GetContainerItemInfo) == "function" then
    local info = ns.Call(C.GetContainerItemInfo, bag, slot)
    if type(info) ~= "table" then return nil end
    return info.itemID, info.stackCount or 1, info.quality, info.hasNoValue, info.isLocked
  end
  if type(_G.GetContainerItemInfo) ~= "function" then return nil end
  local _, count, locked, quality, _, _, _, _, noValue, id = ns.Call(_G.GetContainerItemInfo, bag, slot)
  return id, count or 1, quality, noValue, locked
end

-- Les gris des sacs 0 à 4, avec leur prix de vente.
function J.Items()
  local C = _G.C_Container
  local numSlots = (C and C.GetContainerNumSlots) or _G.GetContainerNumSlots
  local list = {}
  if type(numSlots) ~= "function" then return list end
  for bag = 0, 4 do
    for slot = 1, ns.Call(numSlots, bag) or 0 do
      local id, count, quality, noValue, locked = J.Slot(bag, slot)
      if id and not noValue and not locked then
        local _, _, q, price = ns.Prices.ItemInfo(id)
        quality = quality or q
        if quality == 0 and type(price) == "number" and price > 0 then
          list[#list + 1] = { bag = bag, slot = slot, id = id, price = price }
        end
      end
    end
  end
  return list
end

local function use(bag, slot)
  local C = _G.C_Container
  local fn = (C and C.UseContainerItem) or _G.UseContainerItem
  if type(fn) == "function" then return pcall(fn, bag, slot) end
  return false
end

function J.Start()
  if J.selling or not J.merchant or not ns.db.sellJunk then return end
  local other = J.Owner()
  if other then
    if not J.told then -- dit une fois par connexion
      J.told = true
      ns.Print((L"vente des gris laissée à %s, qui le fait déjà."):format(other))
    end
    return
  end
  if _G.IsShiftKeyDown and _G.IsShiftKeyDown() then return end -- Maj en ouvrant le marchand : pas cette fois
  local queue = J.Items()
  if #queue == 0 then return end
  J.selling = { queue = queue, n = 0, copper = 0 }
  J.Step()
end

function J.Step()
  local run = J.selling
  if not run then return end
  if not J.merchant then J.Finish(); return end
  local sold = 0
  while sold < J.BATCH and #run.queue > 0 do
    local it = table.remove(run.queue, 1)
    -- Revérifié juste avant : la case a pu changer (vendue par un autre addon, objet déplacé).
    local id, count, quality, noValue, locked = J.Slot(it.bag, it.slot)
    if id == it.id and not noValue and not locked and (quality == nil or quality == 0) and use(it.bag, it.slot) then
      run.n = run.n + count
      run.copper = run.copper + it.price * count
      sold = sold + 1
    end
  end
  if #run.queue > 0 and _G.C_Timer then
    _G.C_Timer.After(J.DELAY, J.Step)
  else
    J.Finish()
  end
end

function J.Finish()
  local run = J.selling
  J.selling = nil
  if run and run.n > 0 then
    ns.Print((L"gris vendus : %d objet(s) pour %s."):format(run.n, ns.FormatMoney(run.copper)))
  end
end

function J.OnMerchantShow()
  J.merchant = true
  if _G.C_Timer then _G.C_Timer.After(J.WAIT, J.Start) else J.Start() end
end

function J.OnMerchantClosed()
  J.merchant = false
  if J.selling then J.Finish() end
end

function J.Init()
  ns.On("MERCHANT_SHOW", J.OnMerchantShow)
  ns.On("MERCHANT_CLOSED", J.OnMerchantClosed)
end
