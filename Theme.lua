-- Theme: the look of LevelSmith. Colors, fonts and the small flat widgets every window shares.
-- Nothing here depends on game data, and every risky call (fonts, sounds) has a fallback.
local _, LS = ...
local T = {}
LS.T = T
do
  local fn = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(fn or function() end, "LevelSmith", "Version")
  LS.version = (ok and v) or "1.18.0"
end
local floor, min, max = math.floor, math.min, math.max

-- Palette ---------------------------------------------------------------------------------------------
T.C = {
  bg     = { 0.043, 0.047, 0.063, 0.97 },  -- window
  panel  = { 0.078, 0.086, 0.110, 1 },     -- cards
  raised = { 0.114, 0.126, 0.162, 1 },     -- buttons, chips
  hover  = { 0.158, 0.174, 0.222, 1 },
  line   = { 0.142, 0.157, 0.200, 1 },     -- hairlines
  border = { 0.200, 0.218, 0.275, 1 },
  text   = { 0.925, 0.937, 0.961, 1 },
  dim    = { 0.600, 0.631, 0.702, 1 },
  faint  = { 0.420, 0.450, 0.522, 1 },
  good   = { 0.384, 0.839, 0.522, 1 },
  bad    = { 1.000, 0.400, 0.400, 1 },
  warn   = { 1.000, 0.780, 0.310, 1 },
  gold   = { 1.000, 0.820, 0.310, 1 },
  info   = { 0.400, 0.690, 1.000, 1 },
}
local C = T.C

-- Same meaning as the game's skill colors, slightly refined.
T.DIFF = {
  optimal = { 1.00, 0.52, 0.22, 1, name = "Orange", hint = "Every craft should skill you up." },
  medium  = { 1.00, 0.82, 0.20, 1, name = "Yellow", hint = "Most crafts skill you up." },
  easy    = { 0.38, 0.82, 0.42, 1, name = "Green",  hint = "Skill-ups are getting rare." },
  trivial = { 0.62, 0.62, 0.62, 1, name = "Grey",   hint = "No skill-ups from this recipe." },
}

T.accent = { 0.64, 0.45, 1.0, 1 }
T.QUESTION = 134400   -- INV_Misc_QuestionMark

-- Colour helpers -------------------------------------------------------------------------------------------
function T.Mix(a, b, t)
  local a4, b4 = a[4] or 1, b[4] or 1
  return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a4 + (b4 - a4) * t }
end
function T.Alpha(c, a) return { c[1], c[2], c[3], a } end
local function byte(v) return floor(max(0, min(1, v)) * 255 + 0.5) end
function T.Hex(c) return string.format("%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3])) end
function T.Paint(c, s) return "|cff" .. T.Hex(c) .. tostring(s) .. "|r" end

-- Fonts -----------------------------------------------------------------------------------------------------------
local LATIN = { enUS = true, enGB = true, deDE = true, frFR = true, esES = true, esMX = true, itIT = true, ptBR = true }
local function PickFont()
  local loc = GetLocale and GetLocale() or "enUS"
  if LATIN[loc] then return "Fonts\\ARIALN.TTF" end
  return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end
T.FONT = PickFont()

-- Always keeps a working font: the FontString is created from a template, and we only replace it if the new one took.
function T.SetFont(fs, size, flags)
  local ok, res = pcall(fs.SetFont, fs, T.FONT, size, flags or "")
  if not ok or res == false then
    pcall(fs.SetFont, fs, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, flags or "")
  end
end

function T.Text(parent, size, color, layer, flags)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlightSmall")
  T.SetFont(fs, size or 12, flags)
  fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
  local c = color or C.text
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  return fs
end

function T.Color(fs, c) fs:SetTextColor(c[1], c[2], c[3], c[4] or 1) end

-- Puts a text block at (x, y) below the parent's top-left, optionally with a fixed width. Returns its height.
function T.Place(fs, parent, x, y, width)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  if width then fs:SetWidth(width) end
  if fs:GetText() == "" then return 0 end
  return fs:GetStringHeight()
end

-- Flat surfaces --------------------------------------------------------------------------------------------------
local FLAT = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1,
               insets = { left = 1, right = 1, top = 1, bottom = 1 } }
local tracked = {}     -- frames whose background follows the opacity setting
T.opacity = 1

local function SetBg(frame, c)
  local a = (c[4] or 1) * T.opacity
  frame:SetBackdropColor(c[1], c[2], c[3], min(1, a))
end

function T.Skin(frame, bg, border, track)
  if not frame.SetBackdrop then return end
  frame:SetBackdrop(FLAT)
  SetBg(frame, bg)
  local b = border or bg
  frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
  if track then tracked[#tracked + 1] = { frame = frame, color = bg } end
end

function T.Recolor(frame, bg, border)
  if not frame.SetBackdropColor then return end
  if bg then
    SetBg(frame, bg)
    for _, t in ipairs(tracked) do if t.frame == frame then t.color = bg end end
  end
  if border then frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1) end
end

-- 1.0 = as designed; lower makes every tracked background more see-through.
function T.SetOpacity(o)
  T.opacity = max(0.4, min(1, o or 1))
  for _, t in ipairs(tracked) do SetBg(t.frame, t.color) end
end

function T.Box(parent, name)
  return CreateFrame("Frame", name, parent, "BackdropTemplate")
end

function T.Hairline(parent, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  t:SetHeight(1)
  return t
end

-- Chat ------------------------------------------------------------------------------------------------------------------
function LS.Say(msg) print("|cff9fb4ff[LevelSmith]|r " .. tostring(msg)) end

-- Sound -------------------------------------------------------------------------------------------------------------
function T.Click()
  if PlaySound and SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON) end
end

-- Tooltips ------------------------------------------------------------------------------------------------------------
function T.ShowTip(owner, anchor, title, ...)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
  GameTooltip:SetText(title or "", 1, 1, 1)
  for i = 1, select("#", ...) do
    local l = select(i, ...)
    if l and l ~= "" then GameTooltip:AddLine(l, 0.78, 0.8, 0.86, true) end
  end
  GameTooltip:Show()
end
function T.HideTip() if GameTooltip then GameTooltip:Hide() end end

-- Tweens: one tiny OnUpdate driver, running only while something is animating. Errors in a tween end that tween.
local driver, active = nil, {}
local function Tick(_, dt)
  for i = #active, 1, -1 do
    local a = active[i]
    a.t = a.t + dt
    local p = (a.dur > 0) and min(1, a.t / a.dur) or 1
    local ok = pcall(a.fn, p)
    if (not ok) or (p >= 1 and not a.loop) then
      table.remove(active, i)
      if a.done then pcall(a.done) end
    elseif p >= 1 and a.loop then
      a.t = 0
    end
  end
  if #active == 0 and driver then driver:SetScript("OnUpdate", nil) end
end
function T.Cancel(key)
  for i = #active, 1, -1 do if active[i].key == key then table.remove(active, i) end end
end
function T.Tween(key, dur, fn, done, loop)
  T.Cancel(key)
  active[#active + 1] = { key = key, t = 0, dur = dur, fn = fn, done = done, loop = loop }
  if not driver then driver = CreateFrame("Frame") end
  driver:SetScript("OnUpdate", Tick)
end
function T.Tweening() return #active end
function T.IsTweening(key) for _, a in ipairs(active) do if a.key == key then return true end end return false end

-- Formatting -------------------------------------------------------------------------------------------------------
local function Commas(n)
  local s = tostring(floor(n))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end
T.Commas = Commas

local COIN = { g = { 1.00, 0.82, 0.20, 1 }, s = { 0.78, 0.80, 0.84, 1 }, c = { 0.85, 0.52, 0.28, 1 } }
function T.Money(copper)
  copper = floor(copper or 0)
  local g, s, c = floor(copper / 10000), floor((copper % 10000) / 100), copper % 100
  if g > 0 then
    if g >= 1000 or s == 0 then return T.Paint(COIN.g, Commas(g) .. "g") end
    return T.Paint(COIN.g, Commas(g) .. "g") .. " " .. T.Paint(COIN.s, s .. "s")
  end
  if s > 0 then
    if c == 0 then return T.Paint(COIN.s, s .. "s") end
    return T.Paint(COIN.s, s .. "s") .. " " .. T.Paint(COIN.c, c .. "c")
  end
  return T.Paint(COIN.c, c .. "c")
end

function T.ItemIcon(id)
  local tex
  if C_Item and C_Item.GetItemIconByID then
    local ok, v = pcall(C_Item.GetItemIconByID, id)
    if ok then tex = v end
  end
  if not tex and GetItemIcon then
    local ok, v = pcall(GetItemIcon, id)
    if ok then tex = v end
  end
  return tex or T.QUESTION
end

-- Widgets -------------------------------------------------------------------------------------------------------------
-- Icon with a thin border.
function T.Icon(parent, size)
  local f = T.Box(parent)
  f:SetSize(size, size)
  T.Skin(f, { 0, 0, 0, 1 }, C.border)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  f.tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
  f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.tex:SetTexture(T.QUESTION)
  function f:SetIcon(tex) self.tex:SetTexture(tex or T.QUESTION) end
  function f:SetBorder(c) self:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1) end
  return f
end

-- Small pill with tinted background, used for status words.
function T.Chip(parent)
  local f = T.Box(parent)
  f:SetHeight(18)
  T.Skin(f, C.raised, C.border)
  f.text = T.Text(f, 10, C.text)
  f.text:SetJustifyH("CENTER"); f.text:SetJustifyV("MIDDLE")
  f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
  function f:Set(text, color, base)
    self.text:SetText(text)
    self.text:SetTextColor(color[1], color[2], color[3], 1)
    self:SetWidth(floor(self.text:GetStringWidth()) + 14)
    local b = T.Mix(base or C.panel, color, 0.2)
    self:SetBackdropColor(b[1], b[2], b[3], 1)
    local e = T.Mix(base or C.panel, color, 0.5)
    self:SetBackdropBorderColor(e[1], e[2], e[3], 1)
  end
  return f
end

-- Buttons: style = nil (secondary) | "primary" (filled with the profession accent) | "danger" | "seg" (segmented option)
local function Restyle(b)
  local st = b.style
  local bg, bd, tx
  if b.off then
    bg, bd, tx = C.panel, C.line, C.faint
  elseif st == "primary" then
    local a = T.accent
    bg = b.hover and T.Mix(a, { 1, 1, 1 }, 0.15) or a
    bd = T.Mix(a, { 0, 0, 0 }, 0.25)
    tx = { 0.05, 0.05, 0.08, 1 }
  elseif st == "danger" then
    bg = b.hover and { 0.31, 0.12, 0.14, 1 } or { 0.21, 0.09, 0.11, 1 }
    bd = { 0.55, 0.22, 0.24, 1 }
    tx = { 1, 0.62, 0.62, 1 }
  elseif st == "seg" then
    if b.selected then
      bg = T.Mix(C.panel, T.accent, b.hover and 0.38 or 0.30)
      bd = T.Mix(C.panel, T.accent, 0.75)
      tx = C.text
    else
      bg = b.hover and C.hover or C.raised
      bd = C.line
      tx = C.dim
    end
  else
    bg = b.hover and C.hover or C.raised
    bd = b.hover and C.faint or C.border
    tx = C.text
  end
  if b.down and not b.off then bg = T.Mix(bg, { 0, 0, 0 }, 0.2) end
  b:SetBackdropColor(bg[1], bg[2], bg[3], 1)
  b:SetBackdropBorderColor(bd[1], bd[2], bd[3], 1)
  b.label:SetTextColor(tx[1], tx[2], tx[3], 1)
  b.label:ClearAllPoints()
  b.label:SetPoint("CENTER", b, "CENTER", 0, (b.down and not b.off) and -1 or 0)
end

function T.Button(parent, w, h, label, style)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  T.Skin(b, C.raised, C.border)
  b.style = style
  b.label = T.Text(b, 11, C.text)
  b.label:SetJustifyH("CENTER"); b.label:SetJustifyV("MIDDLE")
  b.label:SetWidth(w - 8)
  b.label:SetWordWrap(false)
  b.label:SetText(label or "")
  b.Restyle = Restyle
  function b:SetLabel(t) self.label:SetText(t) end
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
  return b
end

-- Click handler that ignores disabled buttons and plays the click sound.
function T.OnClick(b, fn)
  b:SetScript("OnClick", function(self, ...)
    if self.off then return end
    T.Click()
    fn(self, ...)
  end)
end

-- Window-control glyphs drawn from plain rectangles, so they never depend on a font having the symbol.
function T.IconButton(parent, size, kind, tipTitle, tipText)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(size, size)
  T.Skin(b, { 1, 1, 1, 0 }, { 1, 1, 1, 0 })
  b.glyph = {}
  local function bar(w, h, x, y, rot)
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetSize(w, h)
    t:SetPoint("CENTER", b, "CENTER", x or 0, y or 0)
    t:SetColorTexture(1, 1, 1, 1)
    if rot then t:SetRotation(rot) end
    b.glyph[#b.glyph + 1] = t
    return t
  end
  if kind == "close" then
    bar(12, 2, 0, 0, math.pi / 4); bar(12, 2, 0, 0, -math.pi / 4)
  elseif kind == "min" then
    bar(10, 2, 0, -1)
  elseif kind == "max" then
    bar(10, 2, 0, 0); bar(2, 10, 0, 0)
  elseif kind == "grid" then
    bar(5, 5, -3.5, 3.5); bar(5, 5, 3.5, 3.5); bar(5, 5, -3.5, -3.5); bar(5, 5, 3.5, -3.5)
  else  -- settings: two sliders
    bar(12, 2, 0, 3); bar(12, 2, 0, -3); bar(4, 6, -2, 3); bar(4, 6, 3, -3)
  end
  local function paint(c) for _, t in ipairs(b.glyph) do t:SetVertexColor(c[1], c[2], c[3], 1) end end
  b.paint = paint
  paint(C.dim)
  b.tipTitle, b.tipText = tipTitle, tipText
  b:SetScript("OnEnter", function(self)
    paint(kind == "close" and C.bad or C.text)
    self:SetBackdropColor(1, 1, 1, 0.07)
    if self.tipTitle then T.ShowTip(self, "ANCHOR_TOP", self.tipTitle, self.tipText) end
  end)
  b:SetScript("OnLeave", function(self)
    paint(C.dim); self:SetBackdropColor(1, 1, 1, 0)
    if self.tipTitle then T.HideTip() end
  end)
  return b
end

-- Checkbox row: [ ] label
function T.Check(parent, width, label, onToggle)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, 22)
  b.box = T.Box(b)
  b.box:SetSize(14, 14); b.box:SetPoint("LEFT", b, "LEFT", 0, 0)
  T.Skin(b.box, C.raised, C.border)
  b.tick = b.box:CreateTexture(nil, "OVERLAY")
  b.tick:SetSize(8, 8); b.tick:SetPoint("CENTER", b.box, "CENTER", 0, 0)
  b.tick:SetColorTexture(1, 1, 1, 1); b.tick:Hide()
  b.text = T.Text(b, 11, C.text)
  b.text:SetJustifyV("MIDDLE"); b.text:SetWordWrap(false)
  b.text:SetPoint("LEFT", b.box, "RIGHT", 8, 0); b.text:SetWidth(width - 24)
  b.text:SetText(label)
  function b:Restyle()
    local a = T.accent
    self.tick:SetVertexColor(a[1], a[2], a[3], 1)
    self.tick:SetShown(self.checked and true or false)
    self.box:SetBackdropBorderColor((self.hover and C.faint or C.border)[1], (self.hover and C.faint or C.border)[2], (self.hover and C.faint or C.border)[3], 1)
  end
  function b:SetChecked(v) self.checked = v and true or false; self:Restyle() end
  b:SetScript("OnEnter", function(self) self.hover = true; self:Restyle() end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Restyle() end)
  b:SetScript("OnClick", function(self)
    T.Click()
    self:SetChecked(not self.checked)
    if onToggle then onToggle(self.checked) end
  end)
  return b
end

-- Segmented control: labels = { "Dock", "Float" }; onSelect(index) is called when the user picks one.
function T.Segmented(parent, labels, width, height, onSelect)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, height)
  f.items = {}
  local n = #labels
  local gap = 3
  local w = floor((width - gap * (n - 1)) / n)
  for i, lab in ipairs(labels) do
    local b = T.Button(f, w, height, lab, "seg")
    b:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (w + gap), 0)
    T.OnClick(b, function() if onSelect then onSelect(i) end end)
    f.items[i] = b
  end
  function f:Select(i) for k, b in ipairs(self.items) do b:SetSelected(k == i) end end
  function f:Restyle() for _, b in ipairs(self.items) do b:Restyle() end end
  return f
end

-- Stepper: [-]  value  [+]
function T.Stepper(parent, width, height, onStep)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, height)
  f.minus = T.Button(f, height + 6, height, "-")
  f.minus:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  f.plus = T.Button(f, height + 6, height, "+")
  f.plus:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
  f.value = T.Text(f, 12, C.text)
  f.value:SetJustifyH("CENTER"); f.value:SetJustifyV("MIDDLE")
  f.value:SetPoint("LEFT", f.minus, "RIGHT", 4, 0); f.value:SetPoint("RIGHT", f.plus, "LEFT", -4, 0)
  T.OnClick(f.minus, function() onStep(-1) end)
  T.OnClick(f.plus, function() onStep(1) end)
  function f:SetValue(t) self.value:SetText(t) end
  return f
end

-- Accent: the colour of the profession being shown. Primary buttons follow it.
local accentUsers = {}
function T.OnAccent(fn) accentUsers[#accentUsers + 1] = fn end
function T.SetAccent(c)
  if not c then return end
  T.accent = { c[1], c[2], c[3], 1 }
  for _, fn in ipairs(accentUsers) do pcall(fn, T.accent) end
end
