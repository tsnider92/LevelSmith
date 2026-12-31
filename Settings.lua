-- Settings (desktop only): style, guide, arrow, layout and size, on one page of LevelSmith's window. The tab beside the guide or
-- /ls settings opens it.
local _, LS = ...
local T = LS.T
local C = T.C
local floor = math.floor

local S = T.Box(UIParent, "LevelSmithSettings")
LS.settings = S
local SW, CW = 640, 290
S:SetWidth(SW)
S:SetFrameStrata("DIALOG")
S:SetClampedToScreen(true)
S:SetMovable(true); S:EnableMouse(true)
T.Skin(S, C.bg, C.border, true)
S:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
S:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithSettings") end

local X, y = 20, 14                                            -- where the next thing goes
local function Heading(text)
  local fs = T.Text(S, 12, C.head)
  fs:SetText(text)
  fs:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
  y = y + 20
  return fs
end
S.close = T.IconButton(S, 20, "close", "Close")
S.close:SetPoint("TOPRIGHT", S, "TOPRIGHT", -8, -10)
T.OnClick(S.close, function() S:Hide() end)

-- the styles, each a piece of what its windows are made of
Heading("Style")
S.styles = {}
for i, l in ipairs(LS.STYLES) do
  local b = CreateFrame("Button", nil, S, "BackdropTemplate")
  b:SetSize(144, 62); b:SetPoint("TOPLEFT", S, "TOPLEFT", X + (i - 1) * 152, -y)
  b.surface = "dark"
  T.Skin(b, { 0, 0, 0, 1 }, { 0, 0, 0, 1 })
  b.key = l.key
  local art = b:CreateTexture(nil, "ARTWORK"); art:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2); art:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
  if l.key == "forge" then art:SetTexture(374155); art:SetTexCoord(0, 0.5, 0, 0.21); art:SetVertexColor(0.86, 0.80, 0.75, 1)
  elseif l.key == "book" then T.Art(art, "ui-frame-neutral-cardparchmentwider", 0.12, 0.32, 0.88, 0.70)
  elseif l.key == "classic" then T.Art(art, "profession-background-overview-c60", 0.1, 0.1, 0.9, 0.5)
  else b.plain = art end
  b.name = T.Text(b, 13, l.key == "book" and { 0.18, 0.08, 0.01, 1 } or l.key == "classic" and { 1, 0.82, 0, 1 } or C.text)
  b.name:SetPoint("CENTER", b, "CENTER", 0, 0); b.name:SetWidth(136); b.name:SetJustifyH("CENTER"); b.name:SetWordWrap(false); b.name:SetText(l.name)
  if l.key == "book" then b.name.lsFlat = true; b.name:Redo() end   -- dark ink on parchment takes no shadow, in every style
  if l.key == "forge" then
    local heat = b:CreateTexture(nil, "ARTWORK", nil, 1); heat:SetPoint("TOPLEFT", art, "LEFT", 0, 0); heat:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", 0, 0)
    T.Shade(heat, "VERTICAL", 1, 0.42, 0.08, 0.45, 1, 0.42, 0.08, 0)
  end
  b:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", l.name, l.tip) end)
  b:SetScript("OnLeave", T.HideTip)
  b:SetScript("OnClick", function(self)
    T.Click()
    LS.DB().style = self.key
    LS.SetStyle(self.key); LS.Refresh(); LS.RefreshSettings()
  end)
  S.styles[i] = b
end
y = y + 62 + 10

-- Plain's colors; choosing one chooses Plain
S.looks = {}
S.lookLabel = T.Text(S, 12, C.dim); S.lookLabel:SetText("Colors for Plain"); S.lookLabel:SetWordWrap(false); S.lookLabel:SetWidth(170)
S.lookLabel:SetPoint("TOPLEFT", S, "TOPLEFT", X, -(y + 4))
for i, l in ipairs(LS.LOOKS) do
  local b = CreateFrame("Button", nil, S, "BackdropTemplate")
  b:SetSize(23, 23); b:SetPoint("TOPLEFT", S, "TOPLEFT", X + 178 + (i - 1) * 28, -y)
  T.Skin(b, { 0, 0, 0, 1 }, { 0, 0, 0, 1 })
  b.key = l.key
  b:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", l.name, l.key == "class" and "Windows and buttons in your class color." or nil) end)
  b:SetScript("OnLeave", T.HideTip)
  b:SetScript("OnClick", function(self)
    T.Click()
    LS.DB().look, LS.DB().style = self.key, "plain"
    LS.SetLook(self.key); LS.Refresh(); LS.RefreshSettings()
  end)
  S.looks[i] = b
end
S.lookName = T.Text(S, 12, C.dim); S.lookName:SetPoint("TOPLEFT", S, "TOPLEFT", X + 178 + 8 * 28 + 8, -(y + 4)); S.lookName:SetWidth(180); S.lookName:SetWordWrap(false)
y = y + 23 + 14
local rowY = y

Heading("Guide")
S.overtime = T.Check(S, CW, "I have Working Overtime (Legacy perk)", function(v)
  LS.DB().overtime = v or nil
  LS.Refresh()
end)
S.overtime:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
y = y + 22 + 4

-- Which way the route goes where both work (Trainer.lua)
S.vendors = T.Check(S, CW, "Vendor recipes, even far away", function(v)
  LS.DB().vendorRecipes = v or nil
  for prof in pairs(LS.PROFS) do LS.TrainerFirst(prof) end
  LS.Refresh()
end)
S.vendors:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.vendors.tipTitle = "Vendor recipes, even far away"
S.vendors.tipText = "Off: the route uses trainer recipes and only sends you to a vendor when no trainer recipe works. On: fewer or cheaper crafts, with trips to the vendors who sell those recipes."
y = y + 22 + 4

-- Disenchant advice in item tooltips (Disenchant.lua): likely results, their worth, sell or disenchant
S.detips = T.Check(S, CW, "Disenchant advice in item tooltips", function(v)
  LS.DB().deTips = v and true or false
end)
S.detips:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.detips.tipTitle = "Disenchant advice"
S.detips.tipText = "Item tooltips show what the item likely disenchants into, what that's worth at Auctionator's prices, and whether selling or disenchanting pays more."
y = y + 22 + 4

-- Farming help in material tooltips (Farm.lua): how to get it, where, and what else to farm on the same trip
S.mattips = T.Check(S, CW, "Farming help in material tooltips", function(v)
  LS.DB().matTips = v and true or false
end)
S.mattips:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.mattips.tipTitle = "Farming help"
S.mattips.tipText = "Hover any material your professions use (in your bags, the auction house or a link) to see how many you still need, how to get it, the best place, and what else you can farm on the same trip. Hold Shift for every spot."
y = y + 22 + 4

S.mapicon = T.Check(S, CW, "Icon on the minimap", function(v) LS.ShowMapIcon(v) end)
S.mapicon:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.mapicon.tipTitle = "Minimap icon"
S.mapicon.tipText = "Click it to choose a profession, right-click it for these settings, or drag it around the minimap. Without it, the add-on menu by the minimap's calendar button still has LevelSmith."

-- Only in a game we have a translation for (Locale.lua): English texts for players who prefer them
if LS.L10N.code then
  y = y + 22 + 4
  S.english = T.Check(S, CW, "Show LevelSmith in English", function(v)
    LS.DB().english = v or nil
    LS.L10N.Switch(v)
    LS.Refresh(); LS.RefreshSettings()
  end)
  S.english:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_LOGIN")                                          -- the saved choice is loaded by now
  ev:SetScript("OnEvent", function() if LS.DB().english then LS.L10N.Switch(true) end end)
end
y = y + 22 + 4
S.quiet = T.Check(S, CW, "Quiet chat", function(v) LS.SetQuiet(v) end)
S.quiet:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.quiet.tipTitle = "Quiet chat"
S.quiet.tipText = "Only answers to what you click or type, and errors. No update notices, vendor tips or What's new."
y = y + 22 + 4
y = y + 8

Heading("Size")
S.scale = T.Stepper(S, 160, 24, function(d)
  local db = LS.DB()
  local v = floor(((db.scale or 1) + d * 0.05) * 100 + 0.5) / 100
  db.scale = math.max(0.7, math.min(1.5, v))
  LS.Refresh(); LS.RefreshSettings()
end)
S.scale:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
y = y + 24 + 8

Heading("Background opacity")
S.alpha = T.Stepper(S, 160, 24, function(d)
  local db = LS.DB()
  local v = floor(((db.alpha or 1) + d * 0.05) * 100 + 0.5) / 100
  db.alpha = math.max(0.4, math.min(1, v))
  LS.Refresh(); LS.RefreshSettings()
end)
S.alpha:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
y = y + 24 + 10

local leftY = y

-- the right side
X, y = 330, rowY
local NAVS = { "arrow", "tomtom", "blizzard" }                          -- not chosen yet: our own arrow (Journey.lua)
Heading("Arrow")
S.nav = T.Segmented(S, { "LevelSmith", "TomTom", "Map pin" }, CW, 24, function(i)
  LS.DB().nav = NAVS[i]
  LS.RefreshSettings()
end)
S.nav:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
y = y + 24 + 5
S.navHint = T.Text(S, 10, C.faint)
S.navHint:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y); S.navHint:SetWidth(CW)
y = y + 28
S.arrows = {}
for i, l in ipairs(LS.ARROWS) do
  local b = CreateFrame("Button", nil, S, "BackdropTemplate")
  b:SetSize(51, 44); b:SetPoint("TOPLEFT", S, "TOPLEFT", X + (i - 1) * 55, -y)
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
S.path = T.Check(S, CW, "Path on the map and minimap", function(v) LS.DB().path = v and true or false; if LS.DrawWay then LS.DrawWay() end end)
S.path:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.path.tipTitle = "Path on the map and minimap"
S.path.tipText = "Draws the way to a trainer or spot: on foot in your accent color, flights and ships in blue."
y = y + 22 + 4
S.shortest = T.Check(S, CW, "Use Shortest Path Forever", function(v) LS.DB().shortest = v and true or false end)
S.shortest:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
S.shortest.tipTitle = "Use Shortest Path Forever"
S.shortest.tipText = "With this free add-on installed, Go there uses its paths around hills, walls and water. It counts while Arrow is set to LevelSmith."
y = y + 22 + 12

local MODES = { "dock", "float" }
Heading("Layout")
S.mode = T.Segmented(S, { "Docked to window", "Floating" }, CW, 24, function(i)
  local db = LS.DB()
  db.mode = MODES[i]; db.hidden = false
  LS.Refresh()
  LS.RefreshSettings()
end)
S.mode:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
y = y + 24 + 8

S.lock = T.Check(S, CW, "Lock position when floating", function(v)
  LS.DB().locked = v
end)
S.lock:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
y = y + 22 + 4


S.reset = T.Button(S, CW, 24, "Reset position and layout")
S.reset:SetPoint("TOPLEFT", S, "TOPLEFT", X, -y)
T.OnClick(S.reset, function()
  local db = LS.DB()
  db.left, db.top, db.dockX, db.scale, db.alpha = nil, nil, nil, nil, nil
  db.mode, db.hidden, db.compact, db.locked = "dock", false, false, false
  if db.mapIcon then db.mapIcon.angle = nil end
  LS.MapIconUpdate(); LS.Refresh(); LS.RefreshSettings()
  LS.Say("layout reset.")
end)
y = y + 24 + 10

y = math.max(y, leftY) + 4

S.foot = T.Text(S, 12, C.faint)
S.foot:SetPoint("TOPLEFT", S, "TOPLEFT", 20, -(y + 6)); S.foot:SetWidth(400); S.foot:SetWordWrap(false)
S.foot:SetText("LevelSmith " .. (LS.version or "") .. "   ·   /ls help for commands")
S.wrong = T.Button(S, 170, 26, "Something wrong?")
S.wrong:SetPoint("TOPRIGHT", S, "TOPRIGHT", -20, -y)
T.OnClick(S.wrong, function() LS.ShowReport() end)
y = y + 26 + 14
S:SetHeight(y)

T.OnAccent(function()
  S.mode:Restyle(); S.nav:Restyle(); S.lock:Restyle(); S.overtime:Restyle(); S.detips:Restyle(); S.mattips:Restyle(); S.mapicon:Restyle()
  S.path:Restyle(); S.shortest:Restyle()
  if S.english then S.english:Restyle() end
end)

local function Pct(v) return floor(v * 100 + 0.5) .. "%" end

function LS.RefreshSettings()
  local db = LS.DB()
  for i, l in ipairs(LS.STYLES) do
    local b, on = S.styles[i], l.key == LS.style
    local e = on and T.accent or C.border
    b:SetBackdropBorderColor(e[1], e[2], e[3], 1); b:SetBackdropColor(e[1], e[2], e[3], on and 1 or 0.4)
    b:SetAlpha(on and 1 or 0.8)
    if b.plain then local c = LS.LookColor(LS.look or "slate"); b.plain:SetColorTexture(c[1], c[2], c[3], 1) end
  end
  for i, l in ipairs(LS.LOOKS) do
    local b, on, c = S.looks[i], l.key == (LS.look or "slate"), LS.LookColor(l.key)
    b:SetBackdropColor(c[1], c[2], c[3], 1)
    on = on and T.IsPlain()
    local e = on and T.accent or C.border
    b:SetBackdropBorderColor(e[1], e[2], e[3], 1)
    b:SetAlpha(T.IsPlain() and 1 or 0.6)
    if l.key == (LS.look or "slate") then S.lookName:SetText(l.name) end
  end
  S.lookName:SetShown(T.IsPlain())
  if S.quiet then S.quiet:SetChecked(db.quiet and true or false) end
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
  local prov = LS.NavProviders and LS.NavProviders() or "arrow"
  if idx == 1 and db.shortest and LS.HasShortest() then S.navHint:SetText("Shortest Path Forever leads with its own arrow.")
  elseif idx == 2 and not prov:find("TomTom") then S.navHint:SetText("TomTom isn't installed. LevelSmith leads you another way.")
  else S.navHint:SetText(idx == 1 and "An arrow on your screen leads you from step to step." or idx == 2 and "TomTom's arrow leads you." or "The game's own map pin marks the place.") end
  S.scale:SetValue(Pct(db.scale or 1))
  S.alpha:SetValue(Pct(db.alpha or 1))
end

-- page = true: only ever opens it
function LS.ToggleSettings(page)
  if S:IsShown() then if not page then S:Hide() end return end
  LS.CloseWindows(S)
  LS.RefreshSettings()
  S:Show()
end
