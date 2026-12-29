-- Settings popup: layout, position lock, navigation, scale and opacity. Opened from the cog in the header or /ls settings.
local _, LS = ...
local T = LS.T
local C = T.C
local floor = math.floor

local S = T.Box(UIParent, "LevelSmithSettings")
LS.settings = S
local SW = 244
S:SetWidth(SW)
S:SetFrameStrata("DIALOG")
S:SetClampedToScreen(true)
T.Skin(S, C.bg, C.border, true)
S:EnableMouse(true)
S:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithSettings") end

local y = 12
local function Heading(text)
  local fs = T.Text(S, 10, C.faint)
  fs:SetText(text)
  fs:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
  y = y + 16
  return fs
end

-- title + close
S.title = T.Text(S, 13, C.text); S.title:SetText("Settings")
S.title:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.close = T.IconButton(S, 20, "close", "Close")
S.close:SetPoint("TOPRIGHT", S, "TOPRIGHT", -8, -y + 2)
T.OnClick(S.close, function() S:Hide() end)
y = y + 28

Heading("Look")
S.looks = {}
for i, l in ipairs(LS.LOOKS) do
  local b = CreateFrame("Button", nil, S, "BackdropTemplate")
  b:SetSize(23, 23); b:SetPoint("TOPLEFT", S, "TOPLEFT", 14 + (i - 1) * 27.5, -y)
  T.Skin(b, { 0, 0, 0, 1 }, { 0, 0, 0, 1 })
  b.key = l.key
  b:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", l.name, l.key == "class" and "Windows and buttons in your class color." or nil) end)
  b:SetScript("OnLeave", T.HideTip)
  b:SetScript("OnClick", function(self)
    T.Click()
    LS.DB().look = self.key
    LS.SetLook(self.key); LS.Refresh(); LS.RefreshSettings()
  end)
  S.looks[i] = b
end
S.lookName = T.Text(S, 10, C.dim); S.lookName:SetJustifyH("RIGHT")                  -- beside the heading
S.lookName:SetPoint("TOPRIGHT", S, "TOPLEFT", SW - 14, -(y - 16)); S.lookName:SetWidth(SW - 128)
y = y + 23 + 10

local MODES = { "dock", "float" }
Heading("Layout")
S.mode = T.Segmented(S, { "Docked to window", "Floating" }, SW - 28, 24, function(i)
  local db = LS.DB()
  db.mode = MODES[i]; db.hidden = false
  LS.Refresh()
  LS.RefreshSettings()
end)
S.mode:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 8

S.lock = T.Check(S, SW - 28, "Lock position (floating layout)", function(v)
  LS.DB().locked = v
end)
S.lock:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 22 + 4

-- WoW Forever's Working Overtime Legacy perk: skill-ups come more often, so fewer yellow and green crafts are needed
S.overtime = T.Check(S, SW - 28, "I have Working Overtime (Legacy perk)", function(v)
  LS.DB().overtime = v or nil
  LS.Refresh()
end)
S.overtime:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 22 + 4

-- Which way the route goes where both work (Trainer.lua)
S.vendors = T.Check(S, SW - 28, "Vendor recipes, even far away", function(v)
  LS.DB().vendorRecipes = v or nil
  for prof in pairs(LS.PROFS) do LS.TrainerFirst(prof) end
  LS.Refresh()
end)
S.vendors:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.vendors.tipTitle = "Vendor recipes, even far away"
S.vendors.tipText = "Off: the route uses trainer recipes and only sends you to a vendor when no trainer recipe works. On: fewer or cheaper crafts, with trips to the vendors who sell those recipes."
y = y + 22 + 4

-- Disenchant advice in item tooltips (Disenchant.lua): likely results, their worth, sell or disenchant
S.detips = T.Check(S, SW - 28, "Disenchant advice in item tooltips", function(v)
  LS.DB().deTips = v and true or false
end)
S.detips:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.detips.tipTitle = "Disenchant advice"
S.detips.tipText = "Item tooltips show what the item likely disenchants into, what that's worth at Auctionator's prices, and whether selling or disenchanting pays more."
y = y + 22 + 4

-- Farming help in material tooltips (Farm.lua): how to get it, where, and what else to farm on the same trip
S.mattips = T.Check(S, SW - 28, "Farming help in material tooltips", function(v)
  LS.DB().matTips = v and true or false
end)
S.mattips:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.mattips.tipTitle = "Farming help"
S.mattips.tipText = "Hover any material your professions use (in your bags, the auction house or a link) to see how many you still need, how to get it, the best place, and what else you can farm on the same trip. Hold Shift for every spot."
y = y + 22 + 4

S.mapicon = T.Check(S, SW - 28, "Icon on the minimap", function(v) LS.ShowMapIcon(v) end)
S.mapicon:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.mapicon.tipTitle = "Minimap icon"
S.mapicon.tipText = "Click it to choose a profession, right-click it for these settings, or drag it around the minimap. Without it, the add-on menu by the minimap's calendar button still has LevelSmith."

-- Only in a game we have a translation for (Locale.lua): English texts for players who prefer them
if LS.L10N.code then
  y = y + 22 + 4
  S.english = T.Check(S, SW - 28, "Show LevelSmith in English", function(v)
    LS.DB().english = v or nil
    LS.L10N.Switch(v)
    LS.Refresh(); LS.RefreshSettings()
  end)
  S.english:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_LOGIN")                                          -- the saved choice is loaded by now
  ev:SetScript("OnEvent", function() if LS.DB().english then LS.L10N.Switch(true) end end)
end
y = y + 22 + 12

local NAVS = { "arrow", "tomtom", "blizzard" }                          -- not chosen yet: our own arrow (Journey.lua)
Heading("Arrow")
S.nav = T.Segmented(S, { "LevelSmith", "TomTom", "Map pin" }, SW - 28, 24, function(i)
  LS.DB().nav = NAVS[i]
  LS.RefreshSettings()
end)
S.nav:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 5
S.navHint = T.Text(S, 10, C.faint)
S.navHint:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y); S.navHint:SetWidth(SW - 28)
y = y + 28
S.arrows = {}
for i, l in ipairs(LS.ARROWS) do
  local b = CreateFrame("Button", nil, S, "BackdropTemplate")
  b:SetSize(51, 44); b:SetPoint("TOPLEFT", S, "TOPLEFT", 14 + (i - 1) * 55, -y)
  T.Skin(b, C.raised, C.border)
  b.key = l.key
  local p = LS.ArrowPicture(b, l.key, l.key == "forged" and 54 or 38)
  p.Turn(-0.7); if p.Near then p.Near(0.6) end
  b:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", l.name, l.tip) end)
  b:SetScript("OnLeave", T.HideTip)
  b:SetScript("OnClick", function(self)
    T.Click()
    LS.DB().nav = "arrow"
    LS.SetArrowLook(self.key); LS.RefreshSettings()
  end)
  S.arrows[i] = b
end
y = y + 44 + 7
S.path = T.Check(S, SW - 28, "Path on the map and minimap", function(v) LS.DB().path = v and true or false; if LS.DrawWay then LS.DrawWay() end end)
S.path:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.path.tipTitle = "Path on the map and minimap"
S.path.tipText = "Draws the way to a trainer or spot: on foot in your accent color, flights and ships in blue."
y = y + 22 + 4
S.shortest = T.Check(S, SW - 28, "Use Shortest Path Forever", function(v) LS.DB().shortest = v and true or false end)
S.shortest:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.shortest.tipTitle = "Use Shortest Path Forever"
S.shortest.tipText = "With this free add-on installed, Go there uses its paths around hills, walls and water. It counts while Arrow is set to LevelSmith."
y = y + 22 + 12

Heading("Size")
S.scale = T.Stepper(S, SW - 28, 24, function(d)
  local db = LS.DB()
  local v = floor(((db.scale or 1) + d * 0.05) * 100 + 0.5) / 100
  db.scale = math.max(0.7, math.min(1.5, v))
  LS.Refresh(); LS.RefreshSettings()
end)
S.scale:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 8

Heading("Background opacity")
S.alpha = T.Stepper(S, SW - 28, 24, function(d)
  local db = LS.DB()
  local v = floor(((db.alpha or 1) + d * 0.05) * 100 + 0.5) / 100
  db.alpha = math.max(0.4, math.min(1, v))
  LS.Refresh(); LS.RefreshSettings()
end)
S.alpha:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 10

S.plan = T.Button(S, SW - 28, 24, "Profession planner", "primary")
S.plan:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.plan.tipTitle = "Profession planner"
S.plan.tipText = "What leveling each profession to 300 would cost you at today's prices, cheapest first."
T.OnClick(S.plan, function() if LS.TogglePlanner then LS.TogglePlanner() end end)
y = y + 24 + 6

S.reset = T.Button(S, SW - 28, 24, "Reset position and layout")
S.reset:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
T.OnClick(S.reset, function()
  local db = LS.DB()
  db.left, db.top, db.dockX, db.scale, db.alpha = nil, nil, nil, nil, nil
  db.mode, db.hidden, db.compact, db.locked = "dock", false, false, false
  if db.mapIcon then db.mapIcon.angle = nil end
  LS.MapIconUpdate(); LS.Refresh(); LS.RefreshSettings()
  LS.Say("layout reset.")
end)
y = y + 24 + 10

S.foot = T.Text(S, 10, C.faint)
S.foot:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y); S.foot:SetWidth(SW - 28)
S.foot:SetText("LevelSmith " .. (LS.version or "") .. "   ·   /ls help for commands")
y = y + 14 + 12
S:SetHeight(y); S.h = y

T.OnAccent(function()
  S.mode:Restyle(); S.nav:Restyle(); S.lock:Restyle(); S.overtime:Restyle(); S.detips:Restyle(); S.mattips:Restyle(); S.mapicon:Restyle(); S.plan:Restyle()
  S.path:Restyle(); S.shortest:Restyle()
  if S.english then S.english:Restyle() end
end)

local function Pct(v) return floor(v * 100 + 0.5) .. "%" end

function LS.RefreshSettings()
  local db = LS.DB()
  for i, l in ipairs(LS.LOOKS) do
    local b, on, c = S.looks[i], l.key == (LS.look or "slate"), LS.LookColor(l.key)
    b:SetBackdropColor(c[1], c[2], c[3], 1)
    local e = on and C.text or C.border
    b:SetBackdropBorderColor(e[1], e[2], e[3], 1)
    if on then S.lookName:SetText(l.name) end
  end
  S.mode:Select(db.mode == "float" and 2 or 1)
  S.lock:SetChecked(db.locked and true or false)
  S.overtime:SetChecked(db.overtime and true or false)
  S.detips:SetChecked(db.deTips ~= false)
  S.mattips:SetChecked(db.matTips ~= false)
  S.mapicon:SetChecked(LS.MapIconShown())
  if S.english then S.english:SetChecked(db.english and true or false) end
  local nav = db.nav or "arrow"
  local idx = 1
  for i, n in ipairs(NAVS) do if n == nav then idx = i end end
  S.nav:Select(idx)
  for i, l in ipairs(LS.ARROWS) do
    local on = l.key == LS.ArrowLook()
    local e = on and T.accent or C.border
    S.arrows[i]:SetBackdropBorderColor(e[1], e[2], e[3], 1)
    S.arrows[i]:SetAlpha(idx == 1 and 1 or 0.45)
  end
  S.vendors:SetChecked(db.vendorRecipes and true or false)
  S.path:SetChecked(db.path ~= false)
  S.shortest:SetChecked(db.shortest and true or false)
  local have = {}
  local prov = LS.NavProviders and LS.NavProviders() or "arrow"
  if prov:find("TomTom") then have[#have + 1] = "TomTom" end
  if prov:find("Blizzard") then have[#have + 1] = "map waypoint" end
  have[#have + 1] = "built-in arrow"
  if idx == 1 and db.shortest and LS.HasShortest() then S.navHint:SetText("Shortest Path Forever leads with its own arrow.")
  else S.navHint:SetText("Available here: " .. table.concat(have, ", ") .. ".") end
  S.scale:SetValue(Pct(db.scale or 1))
  S.alpha:SetValue(Pct(db.alpha or 1))
end

-- Beside the panel, to see what you change; or as a page of the menu (Hub.lua) when it was opened from there or the panel is hidden.
function LS.ToggleSettings(page)
  if S:IsShown() then S:Hide(); if not page then return end end
  S:ClearAllPoints()
  S.page = (page or not LS.frame:IsShown()) and true or false
  S:SetHeight(S.h)
  if not S.page then S:SetPoint("TOPLEFT", LS.frame, "TOPRIGHT", 8, 0)
  else LS.CloseWindows(S); S:SetPoint("CENTER", UIParent, "CENTER", 0, 40) end   -- opened from the minimap: a hidden panel may have no place yet
  LS.RefreshSettings()
  S:Show()
end

function LS.CloseSettings() S:Hide() end
