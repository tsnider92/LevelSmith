-- The LevelSmith icon on the minimap's edge: click for the profession picker, right-click for settings, drag to move it. Settings has
-- a switch to hide it. Where it sits and whether it shows are saved (LS.DB().mapIcon).
local _, LS = ...
local T = LS.T

local DEFAULT = 200                                          -- degrees, counterclockwise from the right: left, a little below the middle
local SIZE = 36                                              -- a little bigger than the usual 31, to be found at a glance
local ART = "Interface\\AddOns\\LevelSmith\\Art\\"
local ICON = "Interface\\AddOns\\LevelSmith\\Icon\\LevelSmith"   -- not in Art, which the DS Forever package copies whole
local OUT = 5                                                -- how far past the map's edge the icon's middle sits
local TIP = { "Click: choose a profession", "Right-click: settings", "Drag: move this icon" }

local map = Minimap
local b
local function Saved()
  local db = LS.DB()
  if type(db.mapIcon) ~= "table" then db.mapIcon = {} end
  return db.mapIcon
end

local function Place()
  local a = math.rad(tonumber(Saved().angle) or DEFAULT)
  local x, y = math.cos(a), math.sin(a)
  local rx, ry = map:GetWidth() / 2 + OUT, map:GetHeight() / 2 + OUT
  local ok, shape = pcall(GetMinimapShape or function() end)  -- add-ons that change the map's shape say so here
  if ok and shape == "SQUARE" then
    local far = math.max(math.abs(x), math.abs(y))
    x, y = x / far, y / far
  end
  b:ClearAllPoints()
  b:SetPoint("CENTER", map, "CENTER", x * rx, y * ry)
end

local function FollowCursor()
  local cx, cy = map:GetCenter()
  local px, py = GetCursorPosition()
  local s = map:GetEffectiveScale()
  if not (cx and px and s and s > 0) then return end
  Saved().angle = math.deg(math.atan2(py / s - cy, px / s - cx)) % 360
  Place()
end

-- Shows, hides and places the icon as saved (Settings, /ls reset).
function LS.MapIconUpdate()
  if not b then return end
  b:SetShown(not Saved().hide)
  b.Glow(not Saved().used)
  Place()
end

function LS.MapIconShown() return not Saved().hide end
function LS.ShowMapIcon(on)
  Saved().hide = not on or nil
  LS.MapIconUpdate()
end

if not map then return end                                   -- no minimap to sit on

b = CreateFrame("Button", "LevelSmithMinimapButton", map)
LS.mapIcon = b
b:SetSize(SIZE, SIZE)
b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
b:RegisterForDrag("LeftButton")
b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(b)
b.icon:SetTexture(ICON)
local hover = b:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(b)   -- brighter under the mouse
hover:SetTexture(ICON); hover:SetBlendMode("ADD"); hover:SetAlpha(0.35)

-- a gold glow behind it, breathing until the icon has been clicked for the first time
b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetSize(SIZE * 1.8, SIZE * 1.8); b.glow:SetPoint("CENTER", b, "CENTER", 0, 0)
b.glow:SetTexture(ART .. "Glow"); b.glow:SetBlendMode("ADD"); b.glow:Hide()
local pulse = b.glow:CreateAnimationGroup()
pulse:SetLooping("BOUNCE")
local fade = pulse:CreateAnimation("Alpha")
fade:SetFromAlpha(0.15); fade:SetToAlpha(1); fade:SetDuration(0.9); fade:SetSmoothing("IN_OUT")
function b.Glow(on)
  b.glow:SetShown(on)
  if on then pulse:Play() else pulse:Stop() end
end

b:SetScript("OnClick", function(_, button)
  T.HideTip()
  if not Saved().used then Saved().used = true; b.Glow(false) end
  if button == "RightButton" then LS.ToggleSettings() else LS.TogglePicker() end
end)
b:SetScript("OnEnter", function(self) if not self.dragging then T.ShowTip(self, "ANCHOR_LEFT", "LevelSmith", TIP[1], TIP[2], TIP[3]) end end)
b:SetScript("OnLeave", function() T.HideTip() end)
b:SetScript("OnDragStart", function(self)
  self.dragging = true; T.HideTip()
  self:SetScript("OnUpdate", FollowCursor)
end)
local function Drop(self) self.dragging = nil; self:SetScript("OnUpdate", nil) end
b:SetScript("OnDragStop", Drop)
b:SetScript("OnHide", Drop)

map:HookScript("OnSizeChanged", Place)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")                             -- the saved place is loaded, and other add-ons have shaped the map
ev:SetScript("OnEvent", LS.MapIconUpdate)
