-- CraftUI.lua : onglet Métiers. Les paiements reçus, les clients, l'historique.
local _, ns = ...
local L = ns.L
local UI, T = ns.UI, ns.Theme

local MUTED, GREEN, SEP
T.OnTheme(function() MUTED, GREEN, SEP = T.MUTED, T.GREEN, T.SEP end)
local TABS = { { key = "pays", label = "Paiements" }, { key = "clients", label = "Clients" }, { key = "history", label = "Historique" } }

local function M(c) return ns.FormatMoney(c, true) end
local function signed(c) return c < 0 and T.RED .. "-|r" .. M(-c) or GREEN .. "+|r" .. M(c) end

function UI.CraftTab()
  local t = ns.db.craftTab
  return (t == "clients" or t == "history") and t or "pays"
end

function UI.CreateCraft(f)
  UI.craftTabs = {}
  for i, t in ipairs(TABS) do
    local b = T.Tab(f, t.label, T.green)
    b:SetScript("OnClick", function() ns.db.craftTab = t.key; UI.Layout(); UI.Refresh() end)
    UI.craftTabs[i], UI.craftTabs[t.key] = b, b
  end
end

-- Suite de UI.Layout pour l'onglet Métiers : trois onglets, puis leur liste sur toute la hauteur restante.
function UI.LayoutCraft(w, h, y)
  local bodyH = h - y - 26 - 10
  UI.mode = bodyH >= 40 and "tabs" or "stats"
  if UI.mode == "tabs" then
    UI.PlaceTabs(UI.craftTabs, w - 24, y)
    y = y + 26
    local list = UI.CraftTab() == "history" and UI.histScroll or UI.bottomScroll
    T.PlaceList(list, 12, y, w - 24, bodyH)
    list:Show()
    y = y + bodyH
  end
  UI.used = y
  UI.PlaceTargets()
end

function UI.CraftTiles(st)
  local c = ns.Craft.Totals()
  local hours = st.elapsed / 3600
  return {
    { L"Commissions", c.n .. (c.n > 0 and st.elapsed >= 30 and SEP .. ("%.0f / h"):format(c.n / hours) or "") },
    { L"Par commission", c.n > 0 and M(c.trade / c.n) or "-" },
    { L"Échanges", M(c.trade) },
    { L"Courrier", M(c.mail) },
    { L"Ventes HV", M(c.sale) },
  }
end

-- Au survol d'un paiement : d'où il vient, et ce que le client a fourni.
local function payTip(G, p)
  G:SetText(ns.Craft.Name(p))
  local function line(a, b) G:AddDoubleLine(a, b, 1, 1, 1, 1, 1, 1) end
  if p.subject then G:AddLine(p.subject, 1, 1, 1, true) end
  line(p.kind == "sale" and L"Vente, taxe déduite" or L"Reçu", M(p.gotMoney))
  if p.gaveMoney > 0 then line(L"Donné", M(-p.gaveMoney)) end
  if p.deposit then line(L"Caution rendue (pas comptée)", M(p.deposit)) end
  for _, side in ipairs({ { L"Objets reçus (pas comptés)", p.mats }, { L"Objets donnés", p.made } }) do
    if side[2] and #side[2] > 0 then
      G:AddLine(side[1], 0.76, 0.79, 0.85)
      for _, r in ipairs(side[2]) do G:AddLine(r.n .. "× " .. (r.link or "?")) end
    end
  end
  if p.off then G:AddLine((L"Pas compté : %s."):format(ns.Craft.Why(p)), 1, 0.82, 0, true) end
end

-- Le plus récent en haut.
function UI.PayRows()
  local out, list = {}, ns.Session.Get().trades or {}
  for i = #list, 1, -1 do
    local p = list[i]
    local detail = p.kind == "sale" and p.subject or p.kind == "mail" and p.who and L"courrier"
    out[#out + 1] = { left = MUTED .. UI.DateText(p.t, "%H:%M") .. "|r  " .. (p.kind == "sale" and detail or ns.Craft.Name(p)) .. (p.kind and MUTED .. "  " .. (p.kind == "sale" and L"HV" or detail or "") .. "|r" or ""),
      right = p.off and L"pas compté" or signed(ns.Craft.Net(p)), muted = p.off,
      tip = function(G) payTip(G, p) end, h = 20,
      del = function() ns.Session.In("craft", ns.Trade.Toggle, p); T.HideTip(); UI.Refresh() end,
      delTip = p.off and L"Compter ce paiement" or L"Ne pas compter ce paiement" }
  end
  return out
end

-- Clients d'une session, en cours ou archivée.
function UI.ClientRows(list)
  local out = {}
  for _, c in ipairs(list or ns.Craft.Clients()) do
    local at = not list and UI.DateText(c.t, "%H:%M") .. "  " or "" -- session en cours : heure du dernier paiement
    out[#out + 1] = { left = MUTED .. at .. c.n .. "×|r " .. ns.Craft.Name(c), right = M(c.money), h = 20 }
  end
  return out
end

-- Détail d'une session archivée : chaque source, puis les clients.
function UI.CraftRows(e)
  local out, p = {}, e.pays
  for _, x in ipairs({ { L"Échanges", p.trade }, { L"Courrier", p.mail }, { L"Ventes HV", p.sale } }) do
    if x[2] ~= 0 then out[#out + 1] = { left = x[1], right = M(x[2]), h = 18 } end
  end
  if #e.clients > 0 then out[#out + 1] = { left = L"Clients", fill = true, font = "GPHFontBold", h = 22 } end
  for _, r in ipairs(UI.ClientRows(e.clients)) do out[#out + 1] = r end
  return out
end

-- Suite de UI.Draw pour l'onglet Métiers.
function UI.DrawCraft()
  local tab = UI.CraftTab()
  for _, t in ipairs(TABS) do T.SetTab(UI.craftTabs[t.key], t.key == tab) end
  if UI.mode ~= "tabs" then return end
  if tab == "history" then UI.RenderHistory()
  elseif tab == "clients" then T.SetRows(UI.bottomScroll, UI.ClientRows(), L"Aucun client.")
  else T.SetRows(UI.bottomScroll, UI.PayRows(), ns.Session.Get().running and L"Aucun paiement." or L"Clique sur Démarrer : l'or reçu en échange et au courrier sera compté.") end
end
