-- Disenchant.lua : ce que donne le désenchantement d'un objet (matériaux, chances, valeur moyenne à l'HV).
-- Taux connus de WoW Classic, par niveau d'objet (guides publics, les mêmes pour Forever). Le jeu ne les donne pas aux addons.
local _, ns = ...
local L = ns.L
local De = ns.Module("Disenchant")
local T = ns.Theme or {}

-- Verts : jusqu'à ce niveau d'objet, { poussière, min, max }, { essence, min, max }, éclat,
-- puis les chances (%) de chacun : armure { poussière, essence, éclat }, arme { ... }.
De.GREEN = {
  { 15, { 10940, 1, 2 }, { 10938, 1, 2 }, nil, { 80, 20, 0 }, { 20, 80, 0 } },
  { 20, { 10940, 2, 3 }, { 10939, 1, 2 }, 10978, { 75, 20, 5 }, { 20, 75, 5 } },
  { 25, { 10940, 4, 6 }, { 10998, 1, 2 }, 10978, { 75, 15, 10 }, { 15, 75, 10 } },
  { 30, { 11083, 1, 2 }, { 11082, 1, 2 }, 11084, { 75, 20, 5 }, { 20, 75, 5 } },
  { 35, { 11083, 2, 5 }, { 11134, 1, 2 }, 11138, { 75, 20, 5 }, { 20, 75, 5 } },
  { 40, { 11137, 1, 2 }, { 11135, 1, 2 }, 11139, { 75, 20, 5 }, { 20, 75, 5 } },
  { 45, { 11137, 2, 5 }, { 11174, 1, 2 }, 11177, { 75, 20, 5 }, { 20, 75, 5 } },
  { 50, { 11176, 1, 2 }, { 11175, 1, 2 }, 11178, { 75, 20, 5 }, { 20, 75, 5 } },
  { 55, { 11176, 2, 5 }, { 16202, 1, 2 }, 14343, { 75, 20, 5 }, { 22, 75, 3 } },
  { 60, { 16204, 1, 2 }, { 16203, 1, 2 }, 14344, { 75, 20, 5 }, { 22, 75, 3 } },
  { 65, { 16204, 2, 5 }, { 16203, 2, 3 }, 14344, { 75, 20, 5 }, { 22, 75, 3 } },
}
-- Bleus et violets : jusqu'à ce niveau d'objet, puis { matériau, min, max, chance }...
De.BLUE = {
  { 25, { 10978, 1, 1, 100 } }, { 30, { 11084, 1, 1, 100 } }, { 35, { 11138, 1, 1, 100 } }, { 40, { 11139, 1, 1, 100 } },
  { 45, { 11177, 1, 1, 100 } }, { 50, { 11178, 1, 1, 100 } }, { 55, { 14343, 1, 1, 100 } },
  { 99, { 14344, 1, 1, 99.5 }, { 20725, 1, 1, 0.5 } },
}
De.EPIC = {
  { 39 }, -- résultat inconnu
  { 45, { 11177, 2, 4, 100 } }, { 50, { 11178, 2, 4, 100 } }, { 55, { 14343, 2, 4, 100 } },
  { 60, { 20725, 1, 1, 100 } }, { 99, { 20725, 1, 2, 100 } },
}

local function bracket(list, ilvl)
  for _, b in ipairs(list) do if ilvl <= b[1] then return b end end
end

-- Résultats possibles, du plus au moins probable : { id, lo, hi, pct }. nil : pas désenchantable, ou inconnu.
function De.Results(quality, ilvl, weapon)
  if type(ilvl) ~= "number" or ilvl < 1 then return nil end
  local out = {}
  if quality == 2 then
    local b = bracket(De.GREEN, ilvl)
    if not b then return nil end
    local pct = weapon and b[6] or b[5]
    local mats = { b[2], b[3], b[4] and { b[4], 1, 1 } or false }
    for i, m in ipairs(mats) do if m and pct[i] > 0 then out[#out + 1] = { id = m[1], lo = m[2], hi = m[3], pct = pct[i] } end end
    table.sort(out, function(x, y) return x.pct > y.pct end)
  else
    local b = quality == 3 and bracket(De.BLUE, ilvl) or quality == 4 and bracket(De.EPIC, ilvl)
    for i = 2, b and #b or 0 do local m = b[i]; out[#out + 1] = { id = m[1], lo = m[2], hi = m[3], pct = m[4] } end
  end
  return #out > 0 and out or nil
end

-- Le jeu marque « ne peut pas être désenchanté » certains objets dans leur infobulle.
local function refused(item)
  local text, api = _G.ITEM_DISENCHANT_NOT_DISENCHANTABLE, _G.C_TooltipInfo
  if type(text) ~= "string" or type(api) ~= "table" then return false end
  local tip = ns.Call(api.GetHyperlink, item)
  for _, line in ipairs(type(tip) == "table" and type(tip.lines) == "table" and tip.lines or {}) do
    local left = line.leftText
    if not ns.IsSecret(left) and left == text then return true end
  end
  return false
end

-- Tout ce qu'on sait du désenchantement d'un objet : { mats = { { id, lo, hi, pct, price } }, value, missing }.
-- price : prix HV net d'un seul ; value : valeur moyenne d'un désenchantement ; missing : un prix manque, value est un minimum.
function De.Of(id, link)
  if not ns.Session.IsGear(id) then return nil end
  local C = _G.C_Item or {}
  local _, _, quality, ilvl = ns.Call(C.GetItemInfo or _G.GetItemInfo, link or id)
  local mats = De.Results(quality, ilvl, select(6, ns.Call(C.GetItemInfoInstant or _G.GetItemInfoInstant, id)) == 2)
  if not mats or refused(link or "item:" .. id) then return nil end
  local r = { mats = mats, value = 0, missing = false }
  for _, m in ipairs(mats) do
    m.price = ns.Prices.Net((ns.Prices.AuctionPrice(m.id)))
    if m.price then r.value = r.value + m.price * (m.lo + m.hi) / 2 * m.pct / 100 else r.missing = true end
  end
  return r
end

local function percent(p)
  local s = p == math.floor(p) and ("%d"):format(p) or ("%.1f"):format(p)
  return ns.Lang() == "fr" and s:gsub("%.", ",") .. " %" or s .. "%"
end

-- Sous l'infobulle d'un objet : la valeur moyenne, puis une ligne par matériau possible.
function De.AddTip(G, id, link)
  local r = De.Of(id, link)
  if not r then return end
  local function money(c) return ns.FormatMoney(c, true) end
  local head = r.value > 0 and (r.missing and L"au moins %s en moyenne" or L"%s en moyenne"):format(money(r.value)) or L"prix inconnu"
  G:AddLine(" ")
  G:AddDoubleLine(L"Désenchantement", head, 1, 0.82, 0, 1, 1, 1)
  for _, m in ipairs(r.mats) do
    local name, mLink, quality = ns.Prices.ItemInfo(m.id)
    local count = m.lo == m.hi and tostring(m.lo) or m.lo .. "-" .. m.hi
    G:AddDoubleLine(("|T%s:14|t %s× %s"):format(tostring(T.ItemIcon(m.id)), count, T.ItemName({ id = m.id, link = mLink, quality = quality }, name)),
      (m.price and (L"%s pièce"):format(money(m.price)) or L"prix inconnu") .. "   " .. percent(m.pct), 1, 1, 1, 1, 1, 1)
  end
  -- Comparé à la meilleure vente possible de l'objet lui-même.
  local e = { id = id, link = link }
  ns.Prices.Refresh(e)
  local sale = math.max(ns.Prices.AHUnit(e) or 0, e.vendor or 0)
  if r.value > sale then G:AddLine((L"Désenchanter rapporte plus que le vendre (%s)."):format(money(sale)), 0.25, 1, 0.25, true) end
  return true
end

-- Noms des matériaux demandés au jeu dès la connexion : prêts au premier survol.
function De.Init()
  T = ns.Theme or T
  for _, list in ipairs({ De.GREEN, De.BLUE, De.EPIC }) do
    for _, b in ipairs(list) do
      for i = 2, 4 do
        local m = b[i]
        local id = type(m) == "table" and m[1] or m
        if type(id) == "number" then ns.Prices.ItemInfo(id) end
      end
    end
  end
end
