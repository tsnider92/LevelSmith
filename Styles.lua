-- Styles (desktop only): what LevelSmith's windows are made of, chosen in Settings. The layout is the same in all of them.
--   Forge        dark stone, riveted iron and hot metal (the first one a new player sees)
--   Recipe Book  parchment pages in a leather cover
--   Classic      the game's own bronze frame and red buttons
--   Plain        flat surfaces in one of the eight colours of Looks.lua
-- All the pictures are the game's own, used by file number or atlas name: nothing of them is copied into the add-on, and a picture the
-- client doesn't have only leaves the flat colour under it. Loaded right after Looks.lua, before any window is made: it takes over the
-- widgets of Theme.lua (which DS LevelSmith shares, so nothing is changed there).
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min = math.floor, math.max, math.min

LS.STYLES = {
  { key = "forge", name = "Forge", tip = "Dark stone, riveted iron and hot metal." },
  { key = "book", name = "Recipe Book", tip = "Parchment pages in a leather cover." },
  { key = "classic", name = "Classic", tip = "The game's own bronze frame and red buttons." },
  { key = "plain", name = "Plain", tip = "Flat windows in a color you choose." },
}
C.head = { 1.000, 0.671, 0.271, 1 }                            -- headings; every style has its own colour for them

-- What each style is made of ----------------------------------------------------------------------------------------------------
-- surfaces: the colours of Theme.lua under the pictures (0 = the picture shows). text: what a text colour becomes on dark, on light
local STYLE = {
  forge = {
    accent = { 1.00, 0.60, 0.22, 1 },
    surfaces = { bg = { 0.10, 0.09, 0.08, 0 }, panel = { 0.075, 0.066, 0.060, 1 }, raised = { 0.195, 0.180, 0.165, 1 }, hover = { 0.270, 0.245, 0.220, 1 },
                 line = { 0.290, 0.265, 0.240, 1 }, border = { 0.420, 0.385, 0.350, 1 } },
    dark = { text = "ffffff", dim = "d8cec2", faint = "b9ada0", head = "ffab45", good = "86e291", bad = "ff8f7e" },
    edge = { file = "Interface\\DialogFrame\\UI-DialogBox-Border", size = 24, out = 4 },
  },
  book = {
    accent = { 0.60, 0.16, 0.08, 1 }, light = true,
    surfaces = { bg = { 0.90, 0.80, 0.61, 0 }, panel = { 0.93, 0.85, 0.68, 1 }, raised = { 0.85, 0.74, 0.54, 1 }, hover = { 0.80, 0.67, 0.45, 1 },
                 line = { 0.66, 0.51, 0.32, 1 }, border = { 0.48, 0.33, 0.18, 1 } },
    dark = { text = "fff3d8", dim = "ead8b0", faint = "d6c092", head = "ffd98a", good = "a5e08a", bad = "ff9c86" },
    page = { text = "2d1503", dim = "4d3013", faint = "664623", head = "6d1408", good = "28520f", bad = "9a140a", gold = "6e4a00" },
    edge = { file = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", size = 22, out = 3 },
  },
  classic = {
    accent = { 1.00, 0.82, 0.00, 1 },
    surfaces = { bg = { 0.06, 0.045, 0.035, 0 }, panel = { 0.045, 0.034, 0.027, 1 }, raised = { 0.150, 0.112, 0.080, 1 }, hover = { 0.220, 0.165, 0.115, 1 },
                 line = { 0.270, 0.200, 0.135, 1 }, border = { 0.450, 0.330, 0.210, 1 } },
    dark = { text = "ffffff", dim = "d2c5ae", faint = "b3a38a", head = "ffd100", good = "4be04b", bad = "ff7a66" },
  },
  plain = { dark = { head = "9aa3b8", faint = "8790a5" } },
}
local cur = STYLE.forge
LS.style = "forge"
function T.IsPlain() return LS.style == "plain" end

-- The game's pictures: atlas name -> file, size, place on it (used when the client doesn't answer; the client's own answer goes first)
local ATLAS = {
  ["ui-frame-metal-cornertopleft-c60-2x"] = { 8069116, 1024, 512, 193, 1, 383, 191 }, ["ui-frame-metal-cornertopright-c60-2x"] = { 8069116, 1024, 512, 193, 193, 383, 383 },
  ["ui-frame-metal-cornerbottomleft-c60-2x"] = { 8069116, 1024, 512, 1, 1, 191, 201 }, ["ui-frame-metal-cornerbottomright-c60-2x"] = { 8069116, 1024, 512, 1, 203, 191, 403 },
  ["ui-frame-portraitmetal-cornertopleft-c60-2x"] = { 8069116, 1024, 512, 385, 193, 575, 383 },
  ["_ui-frame-metal-edgetop-c60-2x"] = { 8069118, 256, 512, 0, 203, 256, 393 }, ["_ui-frame-metal-edgebottom-c60-2x"] = { 8069118, 256, 512, 0, 1, 256, 201 },
  ["!ui-frame-metal-edgeleft-c60-2x"] = { 8069114, 512, 256, 1, 0, 191, 256 }, ["!ui-frame-metal-edgeright-c60-2x"] = { 8069114, 512, 256, 193, 0, 383, 256 },
  ["profession-background-overview-c60"] = { 8164399, 1024, 1024, 1, 1, 666, 571 }, ["common-insideframe-c60"] = { 8124462, 128, 128, 1, 1, 108, 108 },
  ["128-redbutton-left-c60"] = { 8063723, 512, 2048, 391, 781, 505, 909 }, ["_128-redbutton-center-c60"] = { 8063723, 512, 2048, 0, 1, 64, 129 },
  ["128-redbutton-right-c60"] = { 8063723, 512, 2048, 1, 391, 293, 519 }, ["redbutton-exit-c60-2x"] = { 8107305, 512, 256, 67, 1, 131, 65 },
  ["profession-square-frame-c60-2x"] = { 8164397, 1024, 256, 131, 39, 211, 119 }, ["profession-ring-frame-c60-2x"] = { 8164397, 1024, 256, 301, 97, 429, 225 },
  ["profession-button-arrow-left-c60-2x"] = { 8164397, 1024, 256, 1, 1, 45, 45 }, ["profession-button-arrow-right-c60-2x"] = { 8164397, 1024, 256, 47, 47, 91, 91 },
  ["common-sidetab-c60-2x"] = { 8124215, 256, 256, 1, 1, 111, 121 }, ["common-sidetab-selected-c60-2x"] = { 8124215, 256, 256, 113, 1, 223, 121 },
  ["ui-questtracker-tracker-check-c60-2x"] = { 8268353, 1024, 512, 871, 59, 909, 97 },
  ["ui-frame-neutral-cardparchmentwider"] = { 2142239, 1024, 1024, 257, 152, 772, 590 },
}
local found = {}
local function Atlas(name)                                     -- file, left, right, top, bottom, width, height
  local a = found[name]
  if a then return a end
  local ok, i = pcall(function() return C_Texture.GetAtlasInfo(name) end)
  if ok and type(i) == "table" and (i.file or i.filename) and i.leftTexCoord then
    a = { i.file or i.filename, i.leftTexCoord, i.rightTexCoord, i.topTexCoord, i.bottomTexCoord, i.width, i.height }
  else
    local h = ATLAS[name]
    a = { h[1], h[4] / h[2], h[6] / h[2], h[5] / h[3], h[7] / h[3], h[6] - h[4], h[7] - h[5] }
  end
  found[name] = a
  return a
end
-- Shows an atlas picture, or the part of it from (u1, v1) to (u2, v2), each 0 to 1; v1 > v2 turns it upside down
function T.Art(tex, name, u1, v1, u2, v2)
  local a = Atlas(name)
  u1, v1, u2, v2 = u1 or 0, v1 or 0, u2 or 1, v2 or 1
  tex:SetTexture(a[1])
  local w, h = a[3] - a[2], a[5] - a[4]
  tex:SetTexCoord(a[2] + w * u1, a[2] + w * u2, a[4] + h * v1, a[4] + h * v2)
  return tex
end
local function Tile(tex, file, size, w, h)                     -- repeats a whole file across w x h
  tex:SetTexture(file, "REPEAT", "REPEAT")
  tex:SetTexCoord(0, max(1, w) / size, 0, max(1, h) / size)
end
local function Shade(tex, layer, r1, g1, b1, a1, r2, g2, b2, a2)   -- from the bottom colour to the top one
  tex:SetColorTexture(1, 1, 1, 1)
  local ok = tex.SetGradient and CreateColor and pcall(tex.SetGradient, tex, layer or "VERTICAL", CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
  if not ok then tex:SetVertexColor((r1 + r2) / 2, (g1 + g2) / 2, (b1 + b2) / 2, (a1 + a2) / 2) end
end
T.Shade = Shade

-- nine pieces of an atlas picture around a frame: m = the corner's size on the picture (0 to 1 of it), s = its size on the screen
local function Nine(owner, name, layer, sub, mx, my, sx, sy, out, flip, low)   -- low: the bottom's part of the picture, where it isn't my
  local p = {}
  local X, Y = { 0, mx, 1 - mx, 1 }, { 0, my, 1 - (low or my), 1 }
  for row = 1, 3 do for col = 1, 3 do
    local t = owner:CreateTexture(nil, layer, nil, sub)
    if flip then T.Art(t, name, X[col], 1 - Y[row], X[col + 1], 1 - Y[row + 1]) else T.Art(t, name, X[col], Y[row], X[col + 1], Y[row + 1]) end
    local l, r = col == 1 and -out or col == 2 and sx - out or nil, col == 3 and out or col == 2 and out - sx or nil
    local top, bot = row == 1 and out or row == 2 and out - sy or nil, row == 3 and -out or row == 2 and sy - out or nil
    local a1 = (col == 3 and "TOPRIGHT") or "TOPLEFT"
    if row == 3 then a1 = a1:gsub("TOP", "BOTTOM") end
    t:SetPoint(a1, owner, a1, col == 3 and r or l, row == 3 and bot or top)
    if col == 2 then local b = row == 3 and "BOTTOMRIGHT" or "TOPRIGHT"; t:SetPoint(b, owner, b, r, row == 3 and bot or top) end
    if row == 2 then
      local b = col == 3 and "BOTTOMRIGHT" or "BOTTOMLEFT"; t:SetPoint(b, owner, b, col == 3 and r or l, bot)
      if col == 2 then t:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", r, bot) end
    end
    if col ~= 2 then t:SetWidth(sx) end
    if row ~= 2 then t:SetHeight(sy) end
    p[#p + 1] = t
  end end
  return p
end
local function Each(list, on) for _, t in ipairs(list or {}) do t:SetShown(on) end end

-- Texts ---------------------------------------------------------------------------------------------------------------------------
-- The game's own letters. Every text remembers the colour it was given; what the player sees is that colour as the style writes it, so
-- the same texts are light on stone and ink on parchment. Tooltips and chat keep the colours they were given.
T.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local SIZE = { [9] = 11, [10] = 11, [11] = 12, [12] = 12, [13] = 13, [14] = 14, [15] = 16, [16] = 17 }
local setFont = T.SetFont
function T.SetFont(fs, size, flags) setFont(fs, SIZE[size] or size, flags) end

local NAMES = { "text", "dim", "faint", "head", "good", "bad", "gold" }
local function Hex(r, g, b) return string.format("%02x%02x%02x", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5)) end
local KNOWN = {}
for _, n in ipairs(NAMES) do KNOWN[Hex(C[n][1], C[n][2], C[n][3])] = n end
-- a colour as ink: the same hue, dark enough for parchment
local function Ink(r, g, b)
  local hi, lo = max(r, g, b), min(r, g, b)
  local s = hi > 0 and (hi - lo) / hi or 0
  if s < 0.25 then return STYLE.book.page[(hi >= 0.85 and "text") or (hi >= 0.55 and "dim") or "faint"] end
  if hi <= 0.45 then return Hex(r, g, b) end
  local sat = max(s, 0.85)
  local function P(v) return (hi - (hi - v) * sat / s) / hi * (0.30 + 0.14 * (b == hi and 1 or r == hi and g < 0.5 and 1 or 0)) end
  return Hex(max(0, P(r)), max(0, P(g)), max(0, P(b)))
end
local shown = {}                                               -- per style and surface: a colour's hex -> what is shown
local function Show(hex, light)
  local key = LS.style .. (light and "+" or "-")
  local m = shown[key]
  if not m then m = {}; shown[key] = m end
  local v = m[hex]
  if not v then
    local set = light and cur.page or cur.dark or {}
    v = KNOWN[hex] and set[KNOWN[hex]]
    if not v then
      v = hex
      if light then v = Ink(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255) end
    end
    m[hex] = v
  end
  return v
end
local function RGB(hex) return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 end

-- frame.surface: "dark" or "page", for the texts on it and on what lies on it. Without one: a page
local function Light(fs)
  if not cur.light then return false end
  local p, n = fs.lsParent, 0
  while p and n < 12 do
    if p.surface then return p.surface == "page" end
    p = p.lsUp or (p.GetParent and p:GetParent()); n = n + 1
  end
  return true
end
local SENTENCE = { ["MAIN PROFESSIONS"] = "Main professions", ["EXTRA PROFESSIONS"] = "Extra professions" }   -- Picker.lua is shared with DS
local texts = setmetatable({}, { __mode = "k" })
local text = T.Text
function T.Text(parent, size, color, ...)
  local fs = text(parent, size, color, ...)
  local setText, setColor = fs.SetText, fs.SetTextColor
  local c = color or C.text
  fs.lsParent, fs.lsColor = parent, { c[1], c[2], c[3], c[4] }
  function fs:SetTextColor(r, g, b, a)
    local k = self.lsColor
    k[1], k[2], k[3], k[4] = r, g, b, a
    local x, y, z = RGB(Show(Hex(r, g, b), Light(self)))
    setColor(self, x, y, z, a or 1)
  end
  function fs:SetText(s)
    if type(s) == "string" then
      local caps = s:match("^%u+ %u+")
      if caps and SENTENCE[caps] then s = SENTENCE[caps] .. s:sub(#caps + 1) end
    end
    self.lsText = s
    if type(s) == "string" and s:find("|cff", 1, true) then
      local light = Light(self)
      s = s:gsub("|cff(%x%x%x%x%x%x)", function(h) return "|cff" .. Show(h:lower(), light) end)
    end
    setText(self, s)
  end
  function fs:Redo()
    local k = self.lsColor
    self:SetTextColor(k[1], k[2], k[3], k[4])
    if self.lsText then fs.SetText0(self, self.lsText) end
    if self.SetShadowColor then
      local l = Light(self)
      self:SetShadowColor(0, 0, 0, (l or self.lsFlat) and 0 or 0.9); self:SetShadowOffset(1, -1)
    end
  end
  fs.SetText0 = fs.SetText                                     -- Locale.lua puts its own over it: this one takes finished texts
  fs:Redo()
  texts[fs] = true
  return fs
end

-- Windows ---------------------------------------------------------------------------------------------------------------------------
-- Each window (T.Skin with the window's colours) gets a cover that reaches a little past it: a strip along the top, art behind the page and an edge.
local STRIP, OUT = 28, 7
T.STRIP, T.OUT = STRIP, OUT
local windows, cards = {}, {}

local function Build(w, key)                                   -- the art of one style, made the first time it is needed
  local ch = w.cover
  local list = {}
  local function New(layer, sub) local t = ch:CreateTexture(nil, layer, nil, sub); list[#list + 1] = t; return t end
  if key == "forge" then
    local rock = New("BACKGROUND", -8); rock:SetAllPoints(ch); rock:SetVertexColor(0.86, 0.80, 0.75, 1)
    list.fit = function(W, H) Tile(rock, 374155, 300, W, H) end
    local dark = New("BACKGROUND", -7); dark:SetAllPoints(ch); Shade(dark, nil, 0, 0, 0, 0.45, 0, 0, 0, 0.05)
    local heat = New("BACKGROUND", -6); heat:SetPoint("TOPLEFT", ch, "TOPLEFT", 0, -STRIP); heat:SetPoint("RIGHT", ch, "RIGHT", 0, 0); heat:SetHeight(120)
    Shade(heat, nil, 1, 0.42, 0.08, 0, 1, 0.42, 0.08, 0.13)
    local iron = New("BACKGROUND", -5); iron:SetPoint("TOPLEFT", ch, "TOPLEFT", 0, 0); iron:SetPoint("TOPRIGHT", ch, "TOPRIGHT", 0, 0); iron:SetHeight(STRIP + 2)
    iron:SetDesaturated(true)
    local fit = list.fit
    list.fit = function(W, H) fit(W, H); Tile(iron, 128147, 104, W, 104); iron:SetTexCoord(0, W / 104, 0, (STRIP + 2) / 104) end
    local low = New("BACKGROUND", -4); low:SetAllPoints(iron); Shade(low, nil, 0, 0, 0, 0.62, 0, 0, 0, 0.10)
    local cut = New("BACKGROUND", -3); cut:SetPoint("TOPLEFT", iron, "BOTTOMLEFT", 0, 0); cut:SetPoint("TOPRIGHT", iron, "BOTTOMRIGHT", 0, 0); cut:SetHeight(2)
    cut:SetColorTexture(0.03, 0.025, 0.02, 1)
  elseif key == "book" then
    local hide = New("BACKGROUND", -8); hide:SetAllPoints(ch); hide:SetTexture(7950592); hide:SetVertexColor(1, 0.80, 0.60, 1)
    local dark = New("BACKGROUND", -7); dark:SetAllPoints(ch); Shade(dark, nil, 0.08, 0.03, 0, 0.45, 0.08, 0.03, 0, 0.12)
    if w.surface ~= "dark" then                                -- a page fills the window
      list.sheet = Nine(w, "ui-frame-neutral-cardparchmentwider", "BACKGROUND", -8, 0.07, 0.08, 24, 22, 6, true, 0.27)
      for _, t in ipairs(list.sheet) do list[#list + 1] = t end
    end
  elseif key == "classic" then
    local bg = New("BACKGROUND", -8); bg:SetAllPoints(ch); T.Art(bg, "profession-background-overview-c60")
    local function Corner(name, point, x, y, W, H) local t = New("BORDER", 2); T.Art(t, name); t:SetSize(W, H); t:SetPoint(point, ch, point, x, y) return t end
    local tl = Corner("ui-frame-metal-cornertopleft-c60-2x", "TOPLEFT", -8, 9, 95, 95)
    local tr = Corner("ui-frame-metal-cornertopright-c60-2x", "TOPRIGHT", 1, 9, 95, 95)
    local bl = Corner("ui-frame-metal-cornerbottomleft-c60-2x", "BOTTOMLEFT", -8, -2, 95, 100)
    local br = Corner("ui-frame-metal-cornerbottomright-c60-2x", "BOTTOMRIGHT", 1, -2, 95, 100)
    local function Edge(name, p1, r1, q1, p2, r2, q2, wide)
      local t = New("BORDER", 1); T.Art(t, name); t:SetPoint(p1, r1, q1, 0, 0); t:SetPoint(p2, r2, q2, 0, 0)
      if wide then t:SetWidth(95) end
      return t
    end
    local top = Edge("_ui-frame-metal-edgetop-c60-2x", "TOPLEFT", tl, "TOPRIGHT", "BOTTOMRIGHT", tr, "BOTTOMLEFT")
    local bot = Edge("_ui-frame-metal-edgebottom-c60-2x", "TOPLEFT", bl, "TOPRIGHT", "BOTTOMRIGHT", br, "BOTTOMLEFT")
    local le = Edge("!ui-frame-metal-edgeleft-c60-2x", "TOPLEFT", tl, "BOTTOMLEFT", "BOTTOMRIGHT", bl, "TOPRIGHT")
    local ri = Edge("!ui-frame-metal-edgeright-c60-2x", "TOPLEFT", tr, "BOTTOMLEFT", "BOTTOMRIGHT", br, "TOPRIGHT")
    list.corner = tl
  end
  w.art[key] = list
  return list
end

local function DressWindow(w)
  local ch, plain = w.cover, T.IsPlain()
  for key, list in pairs(w.art) do if key ~= LS.style then Each(list, false) end end
  if w.glow then w.glow:SetShown(plain) end
  local b = plain and C.border
  if w.SetBackdropBorderColor then w:SetBackdropBorderColor(plain and b[1] or 0, plain and b[2] or 0, plain and b[3] or 0, plain and 1 or 0) end
  if plain then
    if ch.SetBackdrop then
      ch:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
      ch:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], T.opacity); ch:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1)
    end
  else
    local list = w.art[LS.style] or Build(w, LS.style)
    Each(list, true)
    for _, t in ipairs(list) do t:SetAlpha(T.opacity) end
    if ch.SetBackdrop then
      local e = cur.edge
      ch:SetBackdrop(e and { edgeFile = e.file, edgeSize = e.size } or nil)
      if e then ch:SetBackdropBorderColor(1, 1, 1, 1) end
    end
    if list.fit then list.fit(ch:GetWidth() or 300, ch:GetHeight() or 300) end
  end
  ch.name:SetShown(not w.named)
end
local function Fit(w)
  local list = w.art[LS.style]
  if list and list.fit then list.fit(w.cover:GetWidth() or 300, w.cover:GetHeight() or 300) end
end
function T.FitAll() for _, w in ipairs(windows) do Fit(w) end end

-- The cross sits in the strip's corner, as on every window of the game
function T.CloseOnStrip(w)
  w.close:SetParent(w.grip); w.close:SetFrameLevel((w.grip:GetFrameLevel() or 1) + 3)
  w.close:ClearAllPoints(); w.close:SetPoint("RIGHT", w.grip, "RIGHT", -5, 0)
end

local function Cover(w)
  local ch = CreateFrame("Frame", nil, w, "BackdropTemplate")
  w.cover, w.art = ch, {}
  ch.surface = "dark"
  ch:SetPoint("TOPLEFT", w, "TOPLEFT", -OUT, STRIP); ch:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", OUT, -OUT)
  ch:SetFrameLevel(max(0, (w:GetFrameLevel() or 1) - 1))
  -- the strip moves the window
  local g = CreateFrame("Frame", nil, w)
  w.grip = g
  g.surface = "dark"
  g:SetPoint("TOPLEFT", ch, "TOPLEFT", 0, 0); g:SetPoint("TOPRIGHT", ch, "TOPRIGHT", 0, 0); g:SetHeight(STRIP)
  g:EnableMouse(true); g:RegisterForDrag("LeftButton")
  g:SetScript("OnDragStart", function() local fn = w:GetScript("OnDragStart"); if fn then fn(w) elseif w.IsMovable and w:IsMovable() then w:StartMoving() end end)
  g:SetScript("OnDragStop", function() local fn = w:GetScript("OnDragStop"); if fn then fn(w) else w:StopMovingOrSizing() end end)
  ch.name = T.Text(g, 14, C.head); ch.name:SetPoint("CENTER", g, "CENTER", 0, 0); ch.name:SetText("LevelSmith")
  if w.SetClampRectInsets then w:SetClampRectInsets(-OUT, OUT, STRIP, -OUT) end
  w:HookScript("OnShow", Fit)
  if w.HookScript then w:HookScript("OnSizeChanged", Fit) end
  windows[#windows + 1] = w
  DressWindow(w)
end
local skin, opacity = T.Skin, T.SetOpacity
function T.Skin(frame, bg, border, track)
  local bare = frame.bare or frame.GetName and frame:GetName() == "LevelSmithArrow"      -- a small thing on the screen, not a window
  if bg == C.bg and bare then bg = C.panel end
  skin(frame, bg, border, track)
  if bg == C.bg and track and not frame.cover then Cover(frame) end
end
function T.SetOpacity(o)
  local was = T.opacity
  opacity(o)
  if was ~= T.opacity then for _, w in ipairs(windows) do DressWindow(w) end end
end

-- A card: the block on a window that holds one thing. surface = "page"
local function DressCard(c)
  for key, list in pairs(c.art) do if key ~= LS.style then Each(list, false) end end
  local bg, bd = C.panel, C.line
  if LS.style == "forge" then bg, bd = { 0.03, 0.025, 0.02, 0.55 }, { 0.46, 0.42, 0.38, 0.55 }
  elseif LS.style == "book" then bg, bd = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
  elseif LS.style == "classic" then bg, bd = { 0, 0, 0, 0.50 }, { 0, 0, 0, 0 } end
  if c.SetBackdropColor then
    c:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1); c:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
  end
  local list = c.art[LS.style]
  if not list then
    list = {}
    if LS.style == "book" then list = Nine(c, "ui-frame-neutral-cardparchmentwider", "BACKGROUND", -8, 0.07, 0.08, 20, 20, 3, true, 0.27)
    elseif LS.style == "classic" then list = Nine(c, "common-insideframe-c60", "BORDER", 1, 0.15, 0.15, 16, 16, 0)
    elseif LS.style == "forge" then
      local hot = c:CreateTexture(nil, "BACKGROUND", nil, 2)
      hot:SetPoint("TOPLEFT", c, "TOPLEFT", 1, -1); hot:SetPoint("BOTTOMRIGHT", c, "TOPRIGHT", -1, -90)
      Shade(hot, nil, 1, 0.40, 0.08, 0, 1, 0.40, 0.08, 0.16)
      list[1] = hot
    end
    c.art[LS.style] = list
  end
  Each(list, true)
end
function T.Card(parent)
  local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  c.art, c.surface, c.lsUp = {}, "page", parent
  skin(c, C.panel, C.line)
  cards[#cards + 1] = c
  DressCard(c)
  return c
end

-- Widgets ---------------------------------------------------------------------------------------------------------------------------
local widgets = {}

-- Buttons. style = nil | "primary" (what to do next) | "danger" | "seg" (one of several)
local function Red(b, on)
  if on and not b.red then
    local l, m, r = b:CreateTexture(nil, "ARTWORK", nil, 1), b:CreateTexture(nil, "ARTWORK", nil, 1), b:CreateTexture(nil, "ARTWORK", nil, 1)
    T.Art(l, "128-redbutton-left-c60"); T.Art(m, "_128-redbutton-center-c60"); T.Art(r, "128-redbutton-right-c60")
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT")
    m:SetPoint("TOPLEFT", l, "TOPRIGHT", 0, 0); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", 0, 0)
    b.red = { l, m, r }
  end
  Each(b.red, on)
  if on then
    local h, w = b:GetHeight() or 24, b:GetWidth() or 80
    b.red[1]:SetWidth(min(h * 0.89, w / 2)); b.red[3]:SetWidth(min(h * 2.28, w / 2))
    for _, t in ipairs(b.red) do
      t:SetDesaturated(b.off and true or false)
      local v = b.off and 0.55 or b.down and 0.75 or b.hover and 1.25 or 1
      t:SetVertexColor(min(1, v), min(1, v), min(1, v), 1)
    end
  end
end
local HOT = { { 0.60, 0.17, 0.02 }, { 0.95, 0.52, 0.14 } }
local STEEL = { { 0.17, 0.155, 0.145 }, { 0.36, 0.335, 0.315 } }
local BLOOD = { { 0.26, 0.05, 0.03 }, { 0.52, 0.13, 0.09 } }
-- One line that is too long for its place gets smaller letters before it loses its end
local function Shrink(fs, from, to)
  local w = fs:GetWidth() or 0
  for size = from, to, -1 do
    setFont(fs, size)
    if (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0) <= w then return true end
  end
  return false
end
T.Shrink = Shrink
local function FitLabel(b)
  local s, w = b.label:GetText() or "", b.label:GetWidth() or 0
  if b.fitText == s and b.fitWidth == w then return end
  b.fitText, b.fitWidth = s, w
  Shrink(b.label, 12, 10)
end
local function Restyle(b)
  FitLabel(b)
  local st, light = b.style, cur.light
  local bg, bd, tx, grad, red
  local a = T.accent
  if LS.style == "plain" then
    if b.off then bg, bd, tx = C.panel, C.line, C.faint
    elseif st == "primary" then bg, bd, tx = b.hover and T.Mix(a, { 1, 1, 1 }, 0.15) or a, T.Mix(a, { 0, 0, 0 }, 0.25), { 0.05, 0.05, 0.08, 1 }
    elseif st == "danger" then bg, bd, tx = b.hover and { 0.31, 0.12, 0.14, 1 } or { 0.21, 0.09, 0.11, 1 }, { 0.55, 0.22, 0.24, 1 }, { 1, 0.62, 0.62, 1 }
    elseif st == "seg" and b.selected then bg, bd, tx = T.Mix(C.panel, a, b.hover and 0.38 or 0.30), T.Mix(C.panel, a, 0.75), C.text
    else bg, bd, tx = b.hover and C.hover or C.raised, st == "seg" and C.line or b.hover and C.faint or C.border, st == "seg" and C.dim or C.text end
  elseif st == "seg" then
    if light then
      bg, bd = b.selected and { 0.44, 0.10, 0.05, 1 } or b.hover and C.hover or C.raised, b.selected and { 0.75, 0.55, 0.25, 1 } or C.border
      tx = b.selected and { 1, 0.85, 0.54, 1 } or { 0.30, 0.19, 0.07, 1 }
    else
      bg, bd = b.selected and T.Mix(C.panel, a, 0.22) or b.hover and C.hover or T.Mix(C.panel, C.raised, 0.6), b.selected and T.Mix(C.panel, a, 0.8) or C.line
      tx = b.selected and { 1, 1, 1, 1 } or { 0.85, 0.80, 0.74, 1 }
    end
  elseif LS.style == "forge" then
    grad = b.off and STEEL or st == "primary" and HOT or st == "danger" and BLOOD or STEEL
    bg, bd, tx = C.raised, { 0.03, 0.02, 0.02, 1 }, b.off and { 0.62, 0.58, 0.54, 1 } or { 1, 1, 1, 1 }
  else
    red = true
    bg, bd, tx = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, b.off and { 0.66, 0.62, 0.56, 1 } or b.hover and { 1, 1, 1, 1 } or { 1, 0.82, 0, 1 }
  end
  if b.down and not b.off and not red then bg = T.Mix(bg, { 0, 0, 0, bg[4] }, 0.2) end
  b:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
  b:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
  Red(b, red)
  b.grad:SetShown(grad ~= nil); b.shine:SetShown(grad ~= nil)
  if grad then
    local k = b.off and 0.7 or b.down and 0.75 or b.hover and 1.18 or 1
    local lo, hi = grad[1], grad[2]
    Shade(b.grad, nil, min(1, lo[1] * k), min(1, lo[2] * k), min(1, lo[3] * k), 1, min(1, hi[1] * k), min(1, hi[2] * k), min(1, hi[3] * k), 1)
  end
  b.label:SetTextColor(tx[1], tx[2], tx[3], 1)
  if b.label.SetShadowColor then b.label:SetShadowColor(0, 0, 0, tx[1] < 0.5 and 0 or 0.9) end
  b.label:ClearAllPoints()
  b.label:SetPoint("CENTER", b, "CENTER", 0, (b.down and not b.off) and -1 or 0)
end
function T.Button(parent, w, h, label, style)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  b.surface = "dark"                                           -- its label's colour is chosen here, not by the page under it
  skin(b, C.raised, C.border)
  b.grad = b:CreateTexture(nil, "ARTWORK"); b.grad:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1); b.grad:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
  b.shine = b:CreateTexture(nil, "ARTWORK", nil, 2); b.shine:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1); b.shine:SetPoint("TOPRIGHT", b, "TOPRIGHT", -1, -1); b.shine:SetHeight(1)
  b.shine:SetColorTexture(1, 0.95, 0.85, 0.35)
  b.style = style
  b.label = T.Text(b, 11, C.text)
  b.label:SetJustifyH("CENTER"); b.label:SetJustifyV("MIDDLE")
  b.label:SetWidth(w - 8); b.label:SetWordWrap(false)
  b.label:SetText(label or "")
  b.Restyle = Restyle
  function b:SetLabel(t) self.label:SetText(t); FitLabel(self) end
  function b:SetStyle(s) self.style = s; Restyle(self) end
  function b:SetOff(off) self.off = off and true or false; Restyle(self) end
  function b:SetSelected(v) self.selected = v and true or false; Restyle(self) end
  b:SetScript("OnEnter", function(self)
    self.hover = true; Restyle(self)
    if self.tipTitle then T.ShowTip(self, self.tipAnchor or "ANCHOR_TOP", self.tipTitle, self.tipText) end
  end)
  b:SetScript("OnLeave", function(self)
    self.hover = false; self.down = false; Restyle(self)
    if self.tipTitle then T.HideTip() end
  end)
  b:SetScript("OnMouseDown", function(self) self.down = true; Restyle(self) end)
  b:SetScript("OnMouseUp", function(self) self.down = false; Restyle(self) end)
  Restyle(b)
  widgets[#widgets + 1] = b
  return b
end

-- Close is the game's red cross; the others keep their signs
local iconButton = T.IconButton
function T.IconButton(parent, size, kind, ...)
  local b = iconButton(parent, size, kind, ...)
  b.surface = "dark"
  if kind ~= "close" then return b end
  local x = b:CreateTexture(nil, "ARTWORK"); x:SetPoint("CENTER", b, "CENTER", 0, 0); x:SetSize(size + 3, size + 3)
  T.Art(x, "redbutton-exit-c60-2x")
  function b:Restyle() local p = T.IsPlain(); x:SetShown(not p); for _, g in ipairs(self.glyph) do g:SetShown(p) end end
  b:Restyle()
  widgets[#widgets + 1] = b
  return b
end

-- a soft light around something square: the game's own glow for action buttons
function T.Glow(owner, around, layer, sub)
  local t = owner:CreateTexture(nil, layer or "OVERLAY", nil, sub or 6)
  t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); t:SetBlendMode("ADD")
  function t:Fit(s) self:ClearAllPoints(); self:SetPoint("CENTER", around, "CENTER", 0, 0); self:SetSize(s * 1.78, s * 1.78) end
  t:Hide()
  return t
end

-- Icons sit in the game's own slots. SetShort: you don't have enough of it yet
local icon = T.Icon
local icons = {}
local function DressIcon(f)
  local plain, big = T.IsPlain(), (f:GetWidth() or 0) >= 24
  local s = f:GetWidth() or 20
  f.slot:SetShown(not plain and big and not f.isRound)
  f.tex:SetAlpha(f.isRound and 0 or 1)
  local e = (plain or not big) and 1 or floor(s * 0.08 + 0.5)
  f.tex:ClearAllPoints(); f.tex:SetPoint("TOPLEFT", f, "TOPLEFT", e, -e); f.tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -e, e)
  if not plain then
    if LS.style == "forge" then
      f.slot:SetTexture("Interface\\Buttons\\UI-Quickslot2"); f.slot:SetTexCoord(0.172, 0.828, 0.172, 0.828)
      f.slot:SetVertexColor(1, f.short and 0.45 or 1, f.short and 0.35 or 1, 1)
    else
      T.Art(f.slot, "profession-square-frame-c60-2x")
      f.slot:SetVertexColor(1, f.short and 0.40 or 1, f.short and 0.32 or 1, 1)
    end
    f:SetBackdropBorderColor(0, 0, 0, big and 0 or 1); f:SetBackdropColor(0, 0, 0, big and 0 or 1)
  else
    local c = f.edge or C.border
    f:SetBackdropColor(0, 0, 0, f.isRound and 0 or 1); f:SetBackdropBorderColor(c[1], c[2], c[3], f.isRound and 0 or c[4] or 1)
  end
  f.halo:Hide()
end
function T.Icon(parent, size)
  local f = icon(parent, size)
  f.slot = f:CreateTexture(nil, "OVERLAY"); f.slot:SetAllPoints(f)
  f.halo = T.Glow(f, f); f.halo:SetVertexColor(1, 0.20, 0.08, 1)
  function f:SetBorder(c) self.edge = { c[1], c[2], c[3], c[4] }; if T.IsPlain() and not self.isRound then self:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1) end end
  function f:SetShort(on) on = on and true or false; if self.short ~= on then self.short = on; DressIcon(self) end end
  function f:SetRound(on) on = on and true or false; if self.isRound ~= on then self.isRound = on; DressIcon(self) end end
  f:HookScript("OnSizeChanged", DressIcon)
  icons[#icons + 1] = f
  DressIcon(f)
  return f
end

-- A status word: a pill in Plain, just the word in its colour everywhere else
local chip, chips = T.Chip, {}
function T.Chip(parent)
  local f = chip(parent)
  f.lsUp = parent
  local set = f.Set
  function f:Set(word, color, base)
    self.last = { word, color, base }
    set(self, word, color, base)
    if not T.IsPlain() then self:SetBackdropColor(0, 0, 0, 0); self:SetBackdropBorderColor(0, 0, 0, 0) end
  end
  chips[#chips + 1] = f
  return f
end

-- A check mark in place of a filled square
local check = T.Check
function T.Check(parent, ...)
  local b = check(parent, ...)
  b.lsUp = parent
  b.mark = b.box:CreateTexture(nil, "OVERLAY"); b.mark:SetPoint("CENTER", b.box, "CENTER", 1, 1); b.mark:SetSize(20, 20)
  b.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  local re = b.Restyle
  function b:Restyle()
    re(self)
    local p = T.IsPlain()
    self.mark:SetShown(self.checked and not p and true or false)
    if not p then self.tick:Hide() end
  end
  b:HookScript("OnEnter", function(self) if self.tipTitle then T.ShowTip(self, "ANCHOR_RIGHT", self.tipTitle, self.tipText) end end)
  b:HookScript("OnLeave", function(self) if self.tipTitle then T.HideTip() end end)
  b:Restyle()
  widgets[#widgets + 1] = b
  return b
end

-- Round pictures, for the trainers on the road and the map
function T.Round(tex, owner)
  if not (owner.CreateMaskTexture and tex.AddMaskTexture) then return end
  local m = owner:CreateMaskTexture()
  if not m then return end
  m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  m:SetAllPoints(tex)
  tex:AddMaskTexture(m)
end

-- Chat: every line starts with a capital, except a version number
local say = LS.Say
function LS.Say(msg)
  msg = tostring(msg)
  if not msg:find("^v%d") then msg = msg:gsub("^%l", string.upper) end
  say(msg)
end

-- Choosing one ------------------------------------------------------------------------------------------------------------------------
local setAccent, last = T.SetAccent, nil
function T.SetAccent(c)
  last = c or last
  setAccent(cur.accent or last or T.accent)
end
local after = {}
function T.OnStyle(fn) after[#after + 1] = fn; fn() end        -- called now and after every change of style
function LS.SetStyle(key)
  if not STYLE[key] then key = "forge" end
  LS.style, cur = key, STYLE[key]
  LS.PaintSurfaces(cur.surfaces)                               -- Looks.lua; Plain has the colours of its look
  T.SetAccent(nil)
  for fs in pairs(texts) do fs:Redo() end
  for _, w in ipairs(windows) do DressWindow(w) end
  for _, c in ipairs(cards) do DressCard(c) end
  for _, f in ipairs(icons) do DressIcon(f) end
  for _, f in ipairs(chips) do if f.last then f:Set(unpack(f.last)) end end
  for _, b in ipairs(widgets) do b:Restyle() end
  for _, fn in ipairs(after) do fn() end
  LS.lastSig = nil                                             -- the guide draws again although nothing in it changed
end
LS.SetStyle("forge")

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")                               -- the saved choice is known by now
ev:SetScript("OnEvent", function()
  local s = LS.DB().style
  if s and (s ~= LS.style or s == "plain") then LS.SetStyle(s) end
end)
