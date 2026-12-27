-- Looks (desktop only): the colour of LevelSmith's windows, chosen in Settings. Every look is dark, so the texts and the game's
-- skill colours keep their meaning and stay readable; only the surfaces change. "Your class" also takes the class colour for buttons.
-- Loaded right after Theme.lua, before any window is made: it notes which surface colour each frame uses, so a new look repaints them.
local _, LS = ...
local T = LS.T
local C = T.C
local SURFACES = { "bg", "panel", "raised", "hover", "line", "border" }

LS.LOOKS = {
  { key = "slate",  name = "Slate" },
  { key = "coal",   name = "Coal",   tint = { 1, 1, 1 },          strength = 1,    dark = 0.72 },
  { key = "night",  name = "Night",  tint = { 0.50, 0.85, 1.65 }, strength = 0.75 },
  { key = "forge",  name = "Forge",  tint = { 1.55, 0.85, 0.60 }, strength = 0.65 },
  { key = "grove",  name = "Grove",  tint = { 0.65, 1.45, 0.90 }, strength = 0.60 },
  { key = "arcane", name = "Arcane", tint = { 1.10, 0.62, 1.60 }, strength = 0.70 },
  { key = "rose",   name = "Rose",   tint = { 1.60, 0.62, 0.90 }, strength = 0.60 },
  { key = "class",  name = "Your class", strength = 0.60 },
}
local BYKEY = {}
for _, l in ipairs(LS.LOOKS) do BYKEY[l.key] = l end

local BASE = {}
for _, k in ipairs(SURFACES) do BASE[k] = { C[k][1], C[k][2], C[k][3], C[k][4] } end

local function ClassColor()
  local c = UnitClass and select(2, UnitClass("player"))
  local rc = c and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
  return rc and { rc.r, rc.g, rc.b } or { 0.64, 0.45, 1.0 }
end

-- the surface colours of a look: the first design's, tinted, and a little lighter so the tint shows
local LIFT = { bg = 1.75, panel = 1.4, raised = 1.25, hover = 1.2, line = 1.35, border = 1.25 }
local function Surface(look, k)
  local b = BASE[k]
  if look.key == "slate" then return b end
  local t = look.tint or ClassColor()
  local mean, lum, s = (t[1] + t[2] + t[3]) / 3, (b[1] + b[2] + b[3]) / 3 * (look.dark or LIFT[k]), look.strength
  local out = { 0, 0, 0, b[4] }
  for i = 1, 3 do out[i] = math.min(1, lum * ((1 - s) + s * t[i] / mean)) end
  return out
end
function LS.LookColor(key) return Surface(BYKEY[key], "border") end

-- Who uses what ---------------------------------------------------------------------------------------------------------------
local NAMED = {}
for _, k in ipairs(SURFACES) do NAMED[C[k]] = true end
local frames, textures, widgets, glows = {}, {}, {}, {}

local function Note(frame, bg, border)
  local u = frames[frame] or {}
  if bg then u.bg = NAMED[bg] and bg or nil end
  if border then u.border = NAMED[border] and border or nil end
  frames[frame] = u
end

-- a soft light along the top edge of a window, in the profession's colour
local function PaintGlow(t)
  local a = T.accent
  local ok = t.SetGradient and CreateColor
    and pcall(t.SetGradient, t, "VERTICAL", CreateColor(a[1], a[2], a[3], 0), CreateColor(a[1], a[2], a[3], 0.13))
  t:SetShown(ok and true or false)
end

local skin, recolor, hairline, button, check = T.Skin, T.Recolor, T.Hairline, T.Button, T.Check
function T.Skin(frame, bg, border, track)
  skin(frame, bg, border, track)
  Note(frame, bg, border or bg)
  if track and bg == C.bg then
    local t = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    t:SetColorTexture(1, 1, 1, 1)
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1); t:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1); t:SetHeight(46)
    glows[#glows + 1], frame.glow = t, t
    PaintGlow(t)
  end
end
function T.Recolor(frame, bg, border) recolor(frame, bg, border); Note(frame, bg, border) end
-- a plain texture in one of the surface colours
function T.Fill(tex, c) tex:SetColorTexture(c[1], c[2], c[3], 1); textures[tex] = c end
function T.Hairline(...) local t = hairline(...); textures[t] = C.line; return t end
function T.Button(...) local b = button(...); widgets[#widgets + 1] = b; return b end
function T.Check(...) local b = check(...); widgets[#widgets + 1] = b; return b end

-- The buttons' colour: the profession's, or the class colour in that look
local setAccent, profAccent = T.SetAccent, nil
function T.SetAccent(c)
  profAccent = c or profAccent
  if LS.look == "class" then c = T.Mix(ClassColor(), { 1, 1, 1 }, 0.12) end
  setAccent(c)
end
T.OnAccent(function() for _, t in ipairs(glows) do PaintGlow(t) end end)

-- Choosing one ------------------------------------------------------------------------------------------------------------------
function LS.SetLook(key)
  if not BYKEY[key] then key = "slate" end
  LS.look = key
  for _, k in ipairs(SURFACES) do
    local s = Surface(BYKEY[key], k)
    for i = 1, 4 do C[k][i] = s[i] end                             -- the same tables: whoever holds one sees the new colour
  end
  T.SetAccent(profAccent or T.accent)
  for f, u in pairs(frames) do
    if u.bg and f.SetBackdropColor then f:SetBackdropColor(u.bg[1], u.bg[2], u.bg[3], math.min(1, (u.bg[4] or 1) * T.opacity)) end
    if u.border and f.SetBackdropBorderColor then f:SetBackdropBorderColor(u.border[1], u.border[2], u.border[3], u.border[4] or 1) end
  end
  for t, c in pairs(textures) do t:SetColorTexture(c[1], c[2], c[3], 1) end
  for _, b in ipairs(LS.pickerFrame and LS.pickerFrame.tiles or {}) do b.track:SetColorTexture(C.raised[1], C.raised[2], C.raised[3], 1) end
  for _, b in ipairs(widgets) do b:Restyle() end
  LS.lastSig = nil                                                 -- the panel draws again although nothing in the guide changed
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")                                   -- the saved choice and the class are known by now
ev:SetScript("OnEvent", function() if LS.DB().look then LS.SetLook(LS.DB().look) end end)
