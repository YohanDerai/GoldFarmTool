-- Parse.lua : lecture des messages de chat localisés (butin, argent, expérience).
-- Les motifs sont construits à partir des chaînes globales du client (français en jeu).
local _, ns = ...
local P = ns.Module("Parse")

-- Transforme un format WoW ("Vous recevez le butin : %sx%d.") en motif Lua.
-- %s -> (.+), %d -> (%d+) ; gère aussi les formes positionnelles %1$s.
function P.FormatToPattern(fmt, anchorEnd)
  if type(fmt) ~= "string" then return nil end
  local out = {}
  local i = 1
  while i <= #fmt do
    local c = fmt:sub(i, i)
    if c == "%" then
      local spec = fmt:match("^%%%d*%$?([sd])", i)
      local whole = fmt:match("^(%%%d*%$?[sd])", i)
      if spec == "s" then out[#out + 1] = "(.+)"; i = i + #whole
      elseif spec == "d" then out[#out + 1] = "(%d+)"; i = i + #whole
      elseif fmt:sub(i + 1, i + 1) == "%" then out[#out + 1] = "%%"; i = i + 2
      else out[#out + 1] = "%%"; i = i + 1 end
    elseif c:match("[%^%$%(%)%.%[%]%*%+%-%?]") then
      out[#out + 1] = "%" .. c; i = i + 1
    else
      out[#out + 1] = c; i = i + 1
    end
  end
  return "^" .. table.concat(out) .. (anchorEnd == false and "" or "$")
end

local function G(name, default)
  local v = _G[name]
  if type(v) == "string" and v ~= "" then return v end
  return default
end

function P.Build()
  -- Butin personnel : la forme « multiple » est testée en premier.
  P.lootPatterns = {}
  for _, def in ipairs({
    { "LOOT_ITEM_SELF_MULTIPLE", "You receive loot: %sx%d." },
    { "LOOT_ITEM_SELF", "You receive loot: %s." },
    { "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", nil },
    { "LOOT_ITEM_BONUS_ROLL_SELF", nil },
  }) do
    local fmt = G(def[1], def[2])
    if fmt then P.lootPatterns[#P.lootPatterns + 1] = P.FormatToPattern(fmt) end
  end
  -- Argent ramassé (seul ou en groupe). On garde seulement le premier %s.
  P.moneyPatterns = {}
  for _, def in ipairs({
    { "YOU_LOOT_MONEY", "You loot %s" },
    { "LOOT_MONEY_SPLIT", "Your share of the loot is %s." },
    { "YOU_LOOT_MONEY_GUILD", nil },
    { "LOOT_MONEY_SPLIT_GUILD", nil },
  }) do
    local fmt = G(def[1], def[2])
    if fmt then
      -- Tout ce qui suit le premier %s est optionnel (point final, part guilde...).
      local head = fmt:match("^(.-%%%d*%$?s)")
      if head then P.moneyPatterns[#P.moneyPatterns + 1] = P.FormatToPattern(head, false) end
    end
  end
  P.coinPatterns = {
    { mult = 10000, pat = P.FormatToPattern(G("GOLD_AMOUNT", "%d Gold"), false):sub(2) },
    { mult = 100, pat = P.FormatToPattern(G("SILVER_AMOUNT", "%d Silver"), false):sub(2) },
    { mult = 1, pat = P.FormatToPattern(G("COPPER_AMOUNT", "%d Copper"), false):sub(2) },
  }
  -- « %s meurt, vous gagnez %d points d'expérience » : on garde le début, jusqu'au nombre.
  local xp = G("COMBATLOG_XPGAIN_FIRSTPERSON", "%s dies, you gain %d experience.")
  local head = xp:match("^(.-)%%%d*%$?d")
  P.xpPattern = head and (P.FormatToPattern(head, false) .. "%d") or nil
end

-- Retire les codes couleur et liens pour la lecture des montants.
local function strip(s)
  return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""))
end

-- "Vous recevez le butin : |cff...|Hitem:2589::|h[Lin]|h|rx3." -> link, 3
function P.ParseLoot(msg)
  if type(msg) ~= "string" or ns.IsSecret(msg) then return nil end
  for _, pat in ipairs(P.lootPatterns or {}) do
    local link, qty = msg:match(pat)
    if link then
      -- Le motif simple peut avaler « x3 » : on le récupère si besoin.
      if not qty then
        local l2, q2 = link:match("^(.*|h|r)x(%d+)$")
        if l2 then link, qty = l2, q2 end
      end
      return link, tonumber(qty) or 1
    end
  end
  return nil
end

-- "1 Or, 20 Argent, 5 Cuivre" -> 12005
function P.ParseCoins(text)
  if type(text) ~= "string" then return 0 end
  text = strip(text)
  local total = 0
  for _, c in ipairs(P.coinPatterns or {}) do
    local n = text:match(c.pat)
    if n then total = total + tonumber(n) * c.mult end
  end
  return total
end

function P.ParseMoney(msg)
  if type(msg) ~= "string" or ns.IsSecret(msg) then return 0 end
  for _, pat in ipairs(P.moneyPatterns or {}) do
    local amount = msg:match(pat)
    if amount then return P.ParseCoins(amount) end
  end
  return 0
end

-- "Loup des bois meurt, vous gagnez 120 points d'expérience." -> "Loup des bois"
function P.ParseXPKill(msg)
  if type(msg) ~= "string" or ns.IsSecret(msg) or not P.xpPattern then return nil end
  return msg:match(P.xpPattern)
end

function P.Init() P.Build() end
