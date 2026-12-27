-- How LevelSmith's arrow looks (desktop only): four designs, chosen by picture in Settings or by right-clicking the arrow. Nav.lua makes
-- the arrow and Journey.lua says what it shows; here it is dressed. The pictures in Arrows/ are our own (tools/arrows draws them).
local _, LS = ...
local T, C = LS.T, LS.T.C
local ART = "Interface\\AddOns\\LevelSmith\\Arrows\\"
local TAU = math.pi * 2
local floor, max, min = math.floor, math.max, math.min
local WHITE, SOFT = { 1, 1, 1 }, { 0.86, 0.88, 0.93 }

LS.ARROWS = {
  { key = "forged",   name = "Forged",   tip = "A 3D arrow in steel and gold." },
  { key = "compass",  name = "Compass",  tip = "The red needle points the way." },
  { key = "chevrons", name = "Chevrons", tip = "Three chevrons in your accent color." },
  { key = "slim",     name = "Slim",     tip = "A small strip. The ring fills as you get closer." },
}
function LS.ArrowLook()
  local key = LS.DB().arrowLook
  for _, l in ipairs(LS.ARROWS) do if l.key == key then return key end end
  return "forged"
end

-- one design's picture inside a frame: { Turn(radians against the clock), Near(0 to 1), Point(shown) }
local function Picture(parent, file, size, layer, level)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, level)
  t:SetTexture(ART .. file); t:SetSize(size, size); t:SetPoint("CENTER", parent, "CENTER", 0, 0)
  return t
end
local MAKE = {}
function MAKE.forged(f, size)                                 -- 64 turns in one picture, eight in a row
  local t = Picture(f, "forged", size)
  t:SetHeight(size * 0.75)
  local p = {}
  function p.Turn(r)
    local i = floor((-r % TAU) / TAU * 64 + 0.5) % 64
    local col, row = i % 8, floor(i / 8)
    t:SetTexCoord(col / 8, (col + 1) / 8, (row + 0.12) / 8, (row + 0.87) / 8)
  end
  function p.Point(on) t:SetShown(on) end
  return p
end
function MAKE.compass(f, size)
  Picture(f, "compass", size)
  local n = Picture(f, "needle", size, "OVERLAY")
  return { Turn = function(r) n:SetRotation(r) end, Point = function(on) n:SetShown(on) end }
end
function MAKE.chevrons(f, size)
  local t = Picture(f, "chevrons", size)
  local function Tint(c) t:SetVertexColor(c[1], c[2], c[3], 1) end
  Tint(T.accent); T.OnAccent(Tint)
  return { Turn = function(r) t:SetRotation(r) end, Point = function(on) t:SetShown(on) end }
end
function MAKE.slim(f, size)                                   -- the ring's 32 steps are in one picture, eight in a row
  local ring, n = Picture(f, "ring", size), Picture(f, "pointer", size * 0.62, "OVERLAY")
  local p = { Turn = function(r) n:SetRotation(r) end, Point = function(on) n:SetShown(on) end }
  function p.Near(part)
    local i = floor(max(0, min(1, part)) * 31 + 0.5)
    local col, row = i % 8, floor(i / 8)
    ring:SetTexCoord(col / 8, (col + 1) / 8, row / 4, (row + 1) / 4)
  end
  p.Near(0)
  return p
end
function LS.ArrowPicture(parent, key, size)
  local p = MAKE[key](parent, size)
  p.Turn(0)
  return p
end

-- The arrow itself -------------------------------------------------------------
local SIZE = { forged = 112, compass = 88, chevrons = 92, slim = 40 }
local function Words(a, fs, size, color, bare)                -- on the open screen the words need a shadow
  T.SetFont(fs, size); fs:SetTextColor(color[1], color[2], color[3], 1)
  fs:SetShadowColor(0, 0, 0, bare and 1 or 0); fs:SetShadowOffset(1, -1)
  fs:SetJustifyH(bare and "CENTER" or "LEFT"); fs:ClearAllPoints()
  if bare then fs:SetWidth(240) end
end
local function Strip(a)                                       -- the dark strip behind the slim look: two round ends and a middle
  local s = CreateFrame("Frame", nil, a)
  s:SetAllPoints(a); s:SetFrameLevel(max(0, a:GetFrameLevel() - 1))
  local l, m, r = s:CreateTexture(nil, "BACKGROUND"), s:CreateTexture(nil, "BACKGROUND"), s:CreateTexture(nil, "BACKGROUND")
  l:SetTexture(ART .. "round"); l:SetTexCoord(0, 0.5, 0, 1); l:SetSize(23, 46); l:SetPoint("LEFT", s, "LEFT", 0, 0)
  r:SetTexture(ART .. "round"); r:SetTexCoord(0.5, 1, 0, 1); r:SetSize(23, 46); r:SetPoint("RIGHT", s, "RIGHT", 0, 0)
  m:SetColorTexture(0.04, 0.05, 0.08, 0.88); m:SetPoint("TOPLEFT", l, "TOPRIGHT", 0, 0); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", 0, 0)
  for _, t in ipairs({ l, r }) do t:SetVertexColor(0.04, 0.05, 0.08, 0.88) end
  return s
end

local function Dress(a)
  local key = LS.ArrowLook()
  if a.look == key then return end
  local d, was, width = a.dress, a.look, a:GetWidth()
  a.look = key
  for k, h in pairs(d.holders) do h:SetShown(k == key) end
  local h = d.holders[key]
  if not h then
    h = CreateFrame("Frame", nil, a)
    h:SetSize(SIZE[key], SIZE[key])
    h.picture = LS.ArrowPicture(h, key, SIZE[key])
    d.holders[key] = h
  end
  h:ClearAllPoints()
  local slim = key == "slim"
  d.strip:SetShown(slim)
  a.dist:SetWordWrap(false); a.sub:SetWordWrap(false); a.hint:SetWordWrap(false)
  Words(a, a.dist, slim and 15 or 20, WHITE, not slim)
  Words(a, a.sub, 12, slim and SOFT or WHITE, not slim)
  Words(a, a.hint, slim and 10 or 11, slim and C.dim or SOFT, not slim)
  a.stop:ClearAllPoints()
  if slim then
    a:SetSize(230, 46); a:SetClampRectInsets(0, 0, 0, 0)
    h:SetPoint("LEFT", a, "LEFT", 3, 0)
    a.dist:SetPoint("TOPLEFT", a, "TOPLEFT", 52, -8); a.dist:SetWidth(0)
    a.sub:SetPoint("BOTTOMLEFT", a.dist, "BOTTOMRIGHT", 7, 1); a.sub:SetWidth(0)
    a.hint:SetPoint("TOPLEFT", a, "TOPLEFT", 52, -27); a.hint:SetWidth(0)
    a.stop:SetPoint("LEFT", a, "RIGHT", 2, 0)
  else                                                        -- only the picture takes clicks; the words hang below it
    a:SetSize(112, 88); a:SetClampRectInsets(-64, 64, 0, -56)
    h:SetPoint("CENTER", a, "CENTER", 0, 0)
    a.dist:SetPoint("TOP", a, "BOTTOM", 0, -1)
    a.sub:SetPoint("TOP", a, "BOTTOM", 0, -24)
    a.hint:SetPoint("TOP", a, "BOTTOM", 0, -40)
    a.stop:SetPoint("TOPRIGHT", a, "TOPRIGHT", 2, 0)
  end
  h.picture.Turn(d.turn); h.picture.Point(d.pointing)
  local db = LS.DB()
  if was and db.arrowLeft and db.arrowTop then                -- changed on the screen: it stays around the same middle
    db.arrowLeft = db.arrowLeft + (width - a:GetWidth()) / 2
    a:ClearAllPoints(); a:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.arrowLeft, db.arrowTop)
  end
end

local function Watch(self, elapsed)                           -- the slim look: how near you are, and a strip as wide as its words
  self.t = (self.t or 0) + elapsed
  if self.t < 0.1 then return end
  self.t = 0
  local a = self:GetParent()
  if a.look ~= "slim" then return end
  local far, what = tonumber((a.dist.lsText or ""):match("^(%d+)")), a.sub.lsText
  if what ~= self.what then self.what, self.start = what, nil end
  if far then
    self.start = max(self.start or 1, far)
    a.dress.holders.slim.picture.Near(1 - far / self.start)
  end
  a:SetWidth(floor(52 + max((a.dist:GetStringWidth() or 0) + 7 + (a.sub:GetStringWidth() or 0), a.hint:GetStringWidth() or 0) + 20))
end

function LS.DressArrow()
  local a = _G[LS.arrowName or "LevelSmithArrow"]
  if not a then return end
  if not a.dress then
    local d = { holders = {}, turn = 0, pointing = true }
    a.dress = d
    if a.SetBackdrop then a:SetBackdrop(nil) end
    a.bar:Hide(); a.tex:Hide()
    if a.glow then a.glow:SetTexture(nil); a.glow:ClearAllPoints() end      -- Looks.lua lights it again with every new color, so it goes for good
    d.strip = Strip(a)
    local function On() return d.holders[a.look].picture end
    a.tex = {                                                 -- Nav.lua and Journey.lua turn and hide "the arrow", whichever it is
      SetRotation = function(_, r) d.turn = r; On().Turn(r) end,
      SetShown = function(_, on) d.pointing = on and true or false; On().Point(d.pointing) end,
      Show = function(s) s:SetShown(true) end, Hide = function(s) s:SetShown(false) end,
      SetVertexColor = function() end,
    }
    a.stop:SetAlpha(0)                                        -- shown while the mouse is on the arrow
    local function Over() a.stop:SetAlpha((a:IsMouseOver() or a.stop:IsMouseOver()) and 1 or 0) end
    a:SetScript("OnEnter", function(self)
      a.stop:SetAlpha(1)
      T.ShowTip(self, "ANCHOR_LEFT", "LevelSmith's arrow", "Drag it to move it. Right-click it to choose another look.")
    end)
    a:SetScript("OnLeave", function() T.HideTip(); Over() end)
    a.stop:HookScript("OnEnter", function() a.stop:SetAlpha(1) end)
    a.stop:HookScript("OnLeave", Over)
    a:SetScript("OnMouseUp", function(_, button) if button == "RightButton" and not LS.settings:IsShown() then LS.ToggleSettings(true) end end)
    CreateFrame("Frame", nil, a):SetScript("OnUpdate", Watch)
  end
  Dress(a)
end
function LS.SetArrowLook(key)
  LS.DB().arrowLook = key
  LS.DressArrow()
end

local NavTo = LS.NavTo                                        -- also when only Nav.lua leads (no place in the world is known)
function LS.NavTo(...) NavTo(...); LS.DressArrow() end
