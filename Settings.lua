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

local MODES = { "dock", "float" }
Heading("LAYOUT")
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

local NAVS = { "auto", "tomtom", "blizzard", "arrow" }
Heading("TRAINER NAVIGATION")
S.nav = T.Segmented(S, { "Auto", "TomTom", "Map", "Arrow" }, SW - 28, 24, function(i)
  LS.DB().nav = NAVS[i]
  LS.RefreshSettings()
end)
S.nav:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 5
S.navHint = T.Text(S, 10, C.faint)
S.navHint:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y); S.navHint:SetWidth(SW - 28)
y = y + 28

Heading("SIZE")
S.scale = T.Stepper(S, SW - 28, 24, function(d)
  local db = LS.DB()
  local v = floor(((db.scale or 1) + d * 0.05) * 100 + 0.5) / 100
  db.scale = math.max(0.7, math.min(1.5, v))
  LS.Refresh(); LS.RefreshSettings()
end)
S.scale:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 12

Heading("BACKGROUND OPACITY")
S.alpha = T.Stepper(S, SW - 28, 24, function(d)
  local db = LS.DB()
  local v = floor(((db.alpha or 1) + d * 0.05) * 100 + 0.5) / 100
  db.alpha = math.max(0.4, math.min(1, v))
  LS.Refresh(); LS.RefreshSettings()
end)
S.alpha:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
y = y + 24 + 14

S.plan = T.Button(S, SW - 28, 24, "Profession planner", "primary")
S.plan:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y)
S.plan.tipTitle = "Profession planner"
S.plan.tipText = "What leveling each profession to 300 would cost you at today's prices, cheapest first."
T.OnClick(S.plan, function() if LS.TogglePlanner then LS.TogglePlanner() end end)
y = y + 24 + 8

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
y = y + 24 + 12

S.foot = T.Text(S, 10, C.faint)
S.foot:SetPoint("TOPLEFT", S, "TOPLEFT", 14, -y); S.foot:SetWidth(SW - 28)
S.foot:SetText("LevelSmith " .. (LS.version or "") .. "   ·   /ls help for commands")
y = y + 14 + 12
S:SetHeight(y)

T.OnAccent(function()
  S.mode:Restyle(); S.nav:Restyle(); S.lock:Restyle(); S.overtime:Restyle(); S.detips:Restyle(); S.mattips:Restyle(); S.mapicon:Restyle(); S.plan:Restyle()
  if S.english then S.english:Restyle() end
end)

local function Pct(v) return floor(v * 100 + 0.5) .. "%" end

function LS.RefreshSettings()
  local db = LS.DB()
  S.mode:Select(db.mode == "float" and 2 or 1)
  S.lock:SetChecked(db.locked and true or false)
  S.overtime:SetChecked(db.overtime and true or false)
  S.detips:SetChecked(db.deTips ~= false)
  S.mattips:SetChecked(db.matTips ~= false)
  S.mapicon:SetChecked(LS.MapIconShown())
  if S.english then S.english:SetChecked(db.english and true or false) end
  local nav = db.nav or "auto"
  local idx = 1
  for i, n in ipairs(NAVS) do if n == nav then idx = i end end
  S.nav:Select(idx)
  local have = {}
  local prov = LS.NavProviders and LS.NavProviders() or "arrow"
  if prov:find("TomTom") then have[#have + 1] = "TomTom" end
  if prov:find("Blizzard") then have[#have + 1] = "map waypoint" end
  have[#have + 1] = "built-in arrow"
  S.navHint:SetText("Available here: " .. table.concat(have, ", ") .. ".")
  S.scale:SetValue(Pct(db.scale or 1))
  S.alpha:SetValue(Pct(db.alpha or 1))
end

function LS.ToggleSettings()
  if S:IsShown() then S:Hide() return end
  S:ClearAllPoints()
  if LS.frame:IsShown() then S:SetPoint("TOPLEFT", LS.frame, "TOPRIGHT", 8, 0)
  else LS.CloseWindows(S); S:SetPoint("CENTER", UIParent, "CENTER", 0, 40) end   -- opened from the minimap: a hidden panel may have no place yet
  LS.RefreshSettings()
  S:Show()
end

function LS.CloseSettings() S:Hide() end
