-- The minimap icon. Run from the repository root: lua5.1 tests/mapicon.lua
-- Uses the stand-in for the game in tests/gathering.lua; it checks the add-on's logic, not the real client.
local src = assert(io.open("tests/gathering.lua")):read("*a")
local head = assert(src:match("^(.-)\nlocal KEYS = "), "tests/gathering.lua has changed: its stand-in for the game isn't where it was")
head = head:gsub("G%.UIParent%.h = 2000", "%0; if who.setup then who.setup(G, Widget) end", 1)
local Login = assert(loadstring(head .. "\nreturn Login"))()

local count, failed = 0, 0
local function Is(what, got, want)
  count = count + 1
  if got ~= want then failed = failed + 1; print("FAIL  " .. what .. ": expected " .. tostring(want) .. ", got " .. tostring(got)) end
end

local cursor = { 0, 0 }
local function Setup(saved, shape)
  return function(G, Widget)
    G.LevelSmithDB = saved
    G.Minimap = Widget()
    G.Minimap.w, G.Minimap.h = 198, 198
    G.Minimap.GetCenter = function() return 500, 400 end
    G.Minimap.GetEffectiveScale = function() return 2 end
    G.GetCursorPosition = function() return cursor[1] * 2, cursor[2] * 2 end
    G.GetMinimapShape = shape and function() return shape end or nil
  end
end
local glowing
local function Start(saved, shape)
  local s = Login({ live = {}, setup = Setup(saved, shape) })
  local b = s.LS.mapIcon
  b.SetPoint = function(self, _, _, _, x, y) self.x, self.y = math.floor(x + 0.5), math.floor(y + 0.5) end
  glowing = nil
  local glow = b.Glow
  b.Glow = function(on) glowing = on; glow(on) end
  s.LS.MapIconUpdate()
  return s, b
end
local function DragTo(b, x, y)
  b.scripts.OnDragStart(b); cursor = { x, y }; b.scripts.OnUpdate(b); b.scripts.OnDragStop(b)
end

local s, b = Start({})
Is("shown at first", b:IsShown(), true)
Is("glows until clicked", glowing, true)
b.scripts.OnClick(b, "LeftButton"); Is("click opens the picker", s.LS.pickerFrame:IsShown(), true)
Is("a click ends the glow", glowing, false)
b.scripts.OnClick(b, "LeftButton"); Is("click again closes it", s.LS.pickerFrame:IsShown(), false)
b.scripts.OnClick(b, "RightButton"); Is("right-click opens settings", s.LS.settings:IsShown(), true)
s.LS.settings:Hide()

DragTo(b, 500, 900); Is("dragged to the top, x", b.x, 0); Is("dragged to the top, y", b.y, 104)
Is("drag ends", b.scripts.OnUpdate, nil)
DragTo(b, 100, 400); Is("dragged left", b.x, -104)
s.LS.ShowMapIcon(false); Is("hidden", b:IsShown(), false)

local saved = s.G.LevelSmithDB
local s2, b2 = Start(saved)
Is("next login: still hidden", b2:IsShown(), false)
Is("next login: no glow", glowing, false)
Is("next login: same place", b2.x, -104)
s2.LS.ShowMapIcon(true); Is("shown again", b2:IsShown(), true)
s2.Slash("reset"); Is("reset puts it back", saved.mapIcon.angle, nil); Is("reset moves it", b2.x, -98)

local _, sq = Start({ mapIcon = { angle = 45 } }, "SQUARE")
Is("square map: in the corner, x", sq.x, 104); Is("square map: in the corner, y", sq.y, 104)

-- a game without a minimap to sit on: everything else works
local none = Login({ live = {} })
Is("no minimap, no icon", none.LS.mapIcon, nil)
none.LS.ToggleSettings(); none.Slash("reset")

print(count .. " checks, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
