-- Dessine GFT hors du jeu : construit la vraie fenêtre avec le faux WoW des tests, puis écrit tout ce qui est affiché
-- dans un fichier que render.py transforme en image.  lua scene.lua <scénario.lua> <sortie.json>
local here = arg[0]:match("^(.*)[/\\]") or "."
local src = assert(io.open(here .. "/../tests/run_tests.lua", "rb")):read("a"):gsub("\r\n", "\n")
src = src:sub(1, assert(src:find("%-%-%-%-[%-]+\n%-%- Lecture des messages")) - 1)
src = src:gsub('local here = [^\n]*', 'local here = "' .. here .. '/../tests"', 1)
-- Ce que le faux WoW des tests n'a pas besoin de retenir, mais que le dessin demande.
src = src:gsub("return setmetatable%(f, {", [[
  f.uid = NEXT(f)
  function methods:SetGradient(dir, a, b) self.grad = { dir, a, b } end
  function methods:SetTexCoord(...) self.coord = { ... } end
  function methods:SetTextureSliceMargins(l, t, r, b) self.slice = { l, t, r, b } end
  function methods:ClearTextureSlice() self.slice = nil end
  function methods:SetDrawLayer(l, s) self.layer, self.sub = l, s end
  function methods:AddMaskTexture(m) self.masks = self.masks or {}; self.masks[#self.masks + 1] = m.uid end
  function methods:SetFrameLevel(n) self.level = n end
  function methods:SetFont(file, size) self.file, self.size = file, size end
  function methods:SetShadowColor(_, _, _, a) self.shadow = a end
  function methods:SetRotation(r) self.rot = r end
  function methods:SetThickness(n) self.thick = n end
  function methods:SetStartPoint(...) self.from = { ... } end
  function methods:SetEndPoint(...) self.to = { ... } end
  function methods:SetBackdrop(b) self.backdrop = b end
  function methods:SetFormattedText(...) self.text = string.format(...) end
  function methods:SetFontString(fs) self.fs = fs end
  function methods:SetText(t) self.text = t; if self.fs then self.fs.text = t end end
  function methods:SetWordWrap(v) self.wrap = v end
  function methods:GetStringWidth() return WIDTH(self) end
  function methods:GetStringHeight() return 13 end
  function methods:CreateTexture(_, layer, _, sub) local t = newFrame("Texture", nil, self, layer); t.sub = sub; return t end
  return setmetatable(f, {]], 1)
local all = {}
function NEXT(f) if f.kind == "Font" then _G[f.name] = f end; all[#all + 1] = f; return #all end
function WIDTH(f)
  local t = (f.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local font = type(f.font) == "string" and _G[f.font] or f.font
  return (utf8.len(t) or #t) * ((font and font.size or 12) * 0.54)
end
function CreateColor(r, g, b, a) return { r, g, b, a } end
C_Map = { GetAreaInfo = function(id) return "zone " .. id end }
ITEM_QUALITY_COLORS = {}
for q, h in pairs({ [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }) do
  ITEM_QUALITY_COLORS[q] = { r = tonumber(h:sub(1, 2), 16) / 255, g = tonumber(h:sub(3, 4), 16) / 255, b = tonumber(h:sub(5, 6), 16) / 255, hex = "|cff" .. h }
end
local env = assert(load(src .. "\nreturn { boot = boot, W = function() return W end, fire = fire, wait = wait, tick = tick, flush = flushAfters, lootMsg = lootMsg }", "tests"))()
local roots, bg = assert(loadfile(arg[1]))(env)

local function str(s) return '"' .. s:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"' end
local function val(v)
  if type(v) == "table" then
    if rawget(v, "uid") and rawget(v, "scripts") then return '{"ref":' .. v.uid .. "}" end
    local n, o = 0, {}
    for k in pairs(v) do if type(k) == "number" and k > n then n = k end end
    for i = 1, n do o[i] = val(v[i]) end
    return "[" .. table.concat(o, ",") .. "]"
  end
  if type(v) == "string" then return str(v) end
  if v == nil then return "null" end
  return tostring(v)
end
local KEYS = { "kind", "layer", "sub", "text", "width", "height", "shown", "alpha", "scale", "strata", "level", "texture", "color", "vertex", "grad", "coord", "slice",
  "masks", "points", "textColor", "justify", "rot", "thick", "from", "to", "shadow", "wrap", "size", "file", "value", "min", "max" }
local out = {}
for i, f in ipairs(all) do
  local o = { '"id":' .. i, '"parent":' .. (rawget(f, "parent") and f.parent.uid or 0) }
  for _, k in ipairs(KEYS) do local v = rawget(f, k); if v ~= nil then o[#o + 1] = str(k) .. ":" .. val(v) end end
  local font = rawget(f, "font"); font = type(font) == "string" and _G[font] or font
  if font then o[#o + 1] = '"fontId":' .. font.uid end
  if rawget(f, "all") then o[#o + 1] = '"all":' .. f.all.uid end
  if rawget(f, "backdrop") then o[#o + 1] = '"backdrop":true' end
  if rawget(f, "scrollChild") then o[#o + 1] = '"child":' .. f.scrollChild.uid end
  if rawget(f, "thumbTexture") then o[#o + 1] = '"thumb":' .. f.thumbTexture.uid end
  out[i] = "{" .. table.concat(o, ",") .. "}"
end
local r = {}
for i, f in ipairs(roots) do r[i] = f.uid end
local h = assert(io.open(arg[2], "wb"))
h:write('{"roots":[' .. table.concat(r, ",") .. '],"ui":' .. UIParent.uid .. ',"bg":' .. val(bg or { 0.17, 0.13, 0.11 }) .. ',"nodes":[' .. table.concat(out, ",\n") .. "]}")
h:close()
