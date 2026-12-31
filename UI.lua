-- The guide: draws whatever LS.GetState() returns. On top the road (Road.lua), under it what to do now on the left and your next stop with
-- its map on the right, and a small view with only the step. Layout is computed top to bottom, so every block grows with its text.
local _, LS = ...
local T = LS.T
local C = T.C
local TS = C_TradeSkillUI
local floor, max, min = math.floor, math.max, math.min

local W, SMALL, PAD = 640, 256, 14
local LW, RW = 340, 264           -- the two cards
local TX, TW = 18, LW - 36        -- text inset and width inside the left card
local HX, HW = TX + 68, TW - 68   -- beside the big icon
local RT = RW - 36                -- text width inside the right card
local MAXMATS, MAXNOTES, MAXOPTS = 5, 7, 4
local BODY_Y, CARDH = 122, 282
local SW, SX, ST = SMALL - 20, 14, SMALL - 20 - 28   -- the small view: its card, inset and text width

-- Main frame --------------------------------------------------------------------------------------------------
local f = T.Box(UIParent, "LevelSmithFrame")
LS.frame = f
f:SetWidth(W)
f.surface = "dark"
f:SetFrameStrata("MEDIUM")
f:SetClampedToScreen(true)
T.Skin(f, C.bg, C.border, true)
f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
f:Hide()

local function StartDrag()
  local db = LS.DB()
  if (LS.Mode() == "float" or LS.Tracking()) and not db.locked then f.isMoving = true; f:StartMoving() end
end
local function StopDrag()
  if not f.isMoving then return end
  f:StopMovingOrSizing()
  f.isMoving = false
  local l, t = f:GetLeft(), f:GetTop()
  if l and t then
    local s = f:GetScale() or 1
    local db = LS.DB()
    db.left, db.top = l * s, t * s
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
  end
end
local function ToggleCompact()
  local db = LS.DB(); db.compact = not db.compact; LS.Refresh()
end
f:SetScript("OnDragStart", StartDrag)
f:SetScript("OnDragStop", StopDrag)
f:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then ToggleCompact() end end)

function LS.ApplyPosition()
  if f.isMoving then return end
  local db = LS.DB()
  local s = (db.scale or 1) * (f.fit or 1)
  f:SetScale(s)
  f:ClearAllPoints()
  local anchor = LS.OpenWindowFrame and LS.OpenWindowFrame()
  local spot = LS.dockTarget
  if LS.Mode() == "dock" and anchor and type(spot) == "table" and spot.GetLeft and spot:GetLeft() then
    -- a companion add-on gave the panel a place of its own while a profession is open (LevelSmith: DS Forever: Polestar's spot)
    f:SetFrameStrata(anchor:GetFrameStrata() or "HIGH")
    f:SetFrameLevel((anchor:GetFrameLevel() or 1) + 30)
    f:SetPoint("TOPLEFT", spot, "TOPLEFT", 0, 0)
  elseif LS.Mode() == "dock" and anchor then
    -- the profession tabs hang off the right edge, so sit past them (adjust with /ls dockx N)
    f:SetFrameStrata(anchor:GetFrameStrata() or "HIGH")
    f:SetFrameLevel((anchor:GetFrameLevel() or 1) + 30)
    f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", ((db.dockX or 50) + T.OUT) / s, -T.STRIP / s)
  else
    f:SetFrameStrata("MEDIUM")
    if db.left and db.top then
      f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.left / s, db.top / s)
    else
      f:SetPoint("CENTER", UIParent, "CENTER", 300 / s, 0)
    end
  end
end

-- Header ----------------------------------------------------------------------------------------------------------
local hdr = CreateFrame("Frame", nil, f)
hdr:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
hdr:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
hdr:SetHeight(38)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", StartDrag)
hdr:SetScript("OnDragStop", StopDrag)
hdr:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then ToggleCompact() end end)

f.picon = T.Icon(hdr, 28)
f.picon:SetPoint("TOPLEFT", hdr, "TOPLEFT", PAD + 2, -7)
f.title = T.Text(hdr, 17, C.text)
f.title:SetPoint("LEFT", f.picon, "RIGHT", 9, 0); f.title:SetWordWrap(false)
f.sub = T.Text(hdr, 13, C.dim)
f.sub:SetPoint("LEFT", f.title, "RIGHT", 10, 0); f.sub:SetWordWrap(false)

local strip = f.grip                                           -- the window's own buttons sit on its top strip
f.bClose = T.IconButton(strip, 20, "close", "Hide", "Type /ls to choose a profession again.")
f.bClose:SetPoint("RIGHT", strip, "RIGHT", -7, 0)
T.OnClick(f.bClose, function() LS.Hide() end)
f.bCompact = T.IconButton(strip, 20, "min", "Compact view", "Or right-click the panel.")
f.bCompact:SetPoint("RIGHT", f.bClose, "LEFT", -4, 0)
T.OnClick(f.bCompact, ToggleCompact)
f.bExpand = T.IconButton(strip, 20, "max", "Full view", "Or right-click the panel.")
f.bExpand:SetPoint("RIGHT", f.bClose, "LEFT", -4, 0)
T.OnClick(f.bExpand, ToggleCompact)
f.bExpand:Hide()
f.bCog = T.IconButton(strip, 20, "cog", "Settings")            -- the small view has no tabs, so it keeps these two
f.bCog:SetPoint("LEFT", strip, "LEFT", 7, 0)
T.OnClick(f.bCog, function() if LS.ToggleSettings then LS.ToggleSettings() end end)
f.bPick = T.IconButton(strip, 20, "grid", "Change profession")
f.bPick:SetPoint("LEFT", f.bCog, "RIGHT", 2, 0)
T.OnClick(f.bPick, function() LS.TogglePicker() end)
f.iconHit = CreateFrame("Button", nil, hdr)
f.iconHit:SetAllPoints(f.picon)
f.iconHit:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", "Change profession") end)
f.iconHit:SetScript("OnLeave", T.HideTip)
f.iconHit:SetScript("OnClick", function() T.Click(); LS.TogglePicker() end)

local road = LS.NewRoad(f, W - PAD * 2)
road:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -36)

-- The small view's progress bar: one segment per rank (the gaps sit on the training gates).
local bar = CreateFrame("Frame", nil, f)
bar:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -40)
bar:SetSize(SW, 8)
bar:EnableMouse(true)
bar.bg = bar:CreateTexture(nil, "BACKGROUND"); bar.bg:SetAllPoints()
T.Fill(bar.bg, C.line)
bar.fill = bar:CreateTexture(nil, "ARTWORK")
bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0); bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
bar.fill:SetWidth(1)
bar.gaps = {}
for i, gate in ipairs({ 75, 150, 225 }) do
  local g = bar:CreateTexture(nil, "OVERLAY")
  T.Fill(g, C.border)
  g:SetSize(2, 8)
  g:SetPoint("TOPLEFT", bar, "TOPLEFT", floor(SW * gate / 300) - 1, 0)
  bar.gaps[i] = g
end
bar:SetScript("OnEnter", function(self)
  local st = LS.state
  if not st then return end
  local lines = { "Skill " .. st.skill .. " of " .. st.total .. "." }
  if st.rank then lines[#lines + 1] = "Current rank: " .. st.rank .. "." end
  lines[#lines + 1] = "The gaps mark where you train the next rank (75, 150, 225)."
  T.ShowTip(self, "ANCHOR_BOTTOM", st.prof or "Progress", unpack(lines))
end)
bar:SetScript("OnLeave", T.HideTip)

local function SetBar(frac)
  local target = max(0, min(1, frac)) * SW
  if bar.cur == nil or not f:IsVisible() then
    bar.cur = target; bar.fill:SetWidth(max(1, target)); return
  end
  local from = bar.cur
  if math.abs(from - target) < 0.5 then bar.cur = target; bar.fill:SetWidth(max(1, target)); return end
  T.Tween("bar", 0.4, function(p)
    local e = 1 - (1 - p) * (1 - p)
    local w = from + (target - from) * e
    bar.cur = w; bar.fill:SetWidth(max(1, w))
  end, function() bar.cur = target; bar.fill:SetWidth(max(1, target)) end)
end

-- Cards ---------------------------------------------------------------------------------------------------------------
local function NewCard(w)
  local c = T.Card(f)
  c:SetWidth(w)
  c.flash = c:CreateTexture(nil, "OVERLAY"); c.flash:SetAllPoints(); c.flash:SetColorTexture(1, 1, 1, 0)
  return c
end

local function Rule(card)
  local h = T.Hairline(card)
  h:Hide()
  return h
end
local function PlaceRule(h, card, y)
  h:ClearAllPoints()
  h:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -y)
  h:SetPoint("TOPRIGHT", card, "TOPRIGHT", -TX, -y)
  h:Show()
end

local function ShowMatTip(row)
  if not GameTooltip or not row.itemID then return end
  GameTooltip:SetOwner(row, "ANCHOR_LEFT")
  local ok = false
  LS.suppressMatTip = true                    -- this tooltip adds its own farming lines below
  if GameTooltip.SetItemByID then ok = pcall(GameTooltip.SetItemByID, GameTooltip, row.itemID) end
  if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. row.itemID) end
  LS.suppressMatTip = nil
  LS.Tip():AddLine(" ")
  if row.need then LS.Tip():AddLine("This step needs " .. T.Commas(row.need) .. " and you have " .. T.Commas(row.have) .. " (bags and bank).", 0.8, 0.82, 0.9, true) end
  LS.AddErrandTip(row)
  if LS.AddFarmTip then LS.AddFarmTip(GameTooltip, row.itemID) end
  GameTooltip:Show()
end

-- The small "Farm" button on a material's row (also in Shop.lua): shown when there is a round you can do (FarmRun.lua)
function LS.FarmButton(row)
  local b = T.Button(row, 44, 16, "Farm")
  b.tipTitle, b.tipText, b.tipAnchor = "Farm now", "Leads you to a farming round for this and keeps leading you round it. Press again to stop.", "ANCHOR_RIGHT"
  b:Hide()
  T.OnClick(b, function() LS.GoFarm(row.itemID) end)
  function b.Show_(on) b:SetShown(on and LS.FarmNow(row.itemID) ~= nil) return b:IsShown() end
  return b
end
local function NewMatRow(card)
  local r = CreateFrame("Frame", nil, card)
  r:SetSize(TW, 38)
  r:EnableMouse(true)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07); r.hl:Hide()
  r.icon = T.Icon(r, 36); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 45, -4)
  r.count = T.Text(r, 12, C.text); r.count:SetWordWrap(false); r.count:SetPoint("TOPLEFT", r, "TOPLEFT", 45, -20)
  r:SetScript("OnEnter", function(self) self.hl:Show(); ShowMatTip(self) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnMouseUp", function(self, button) LS.ErrandClick(button, self.itemID, (self.need or 0) - (self.have or 0)) end)
  r.farm = LS.FarmButton(r); r.farm:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -2, 2)
  r:Hide()
  return r
end
-- One below the other, or in two columns when there are many
local card
local function PlaceRow(r, i, n, cy)
  local two = n > 3
  local w = two and floor((TW - 8) / 2) or TW
  local x = two and 35 or 45                                   -- two columns: smaller icons leave more room for the names
  r.icon:SetSize(two and 28 or 36, two and 28 or 36)
  r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", x, -4)
  r.count:ClearAllPoints(); r.count:SetPoint("TOPLEFT", r, "TOPLEFT", x, -20)
  r:SetWidth(w); r.name:SetWidth(w - x); r.count:SetWidth(w - x - 2 - (r.farm:IsShown() and 46 or 0))
  T.Shrink(r.name, 12, 10)
  r:ClearAllPoints()
  if two then r:SetPoint("TOPLEFT", card, "TOPLEFT", TX + ((i - 1) % 2) * (w + 8), -(cy + floor((i - 1) / 2) * 42))
  else r:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -(cy + (i - 1) * 42)) end
end
local function RowsHeight(n) return (n > 3 and math.ceil(n / 2) or n) * 42 end

-- Other recipes that give points: a colored dot, the name, and a short status; the tooltip explains, a click puts it on the card.
local OPTWORD = { sure = "sure", likely = "likely", low = "rarely" }
local function NewOptRow(card)
  local r = CreateFrame("Button", nil, card)
  r:SetSize(TW, 19)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.05); r.hl:Hide()
  r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetSize(7, 7); r.dot:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.name = T.Text(r, 11, C.text); r.name:SetWordWrap(false); r.name:SetJustifyV("MIDDLE")
  r.name:SetPoint("LEFT", r, "LEFT", 16, 0); r.name:SetWidth(TW - 16 - 112)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetJustifyH("RIGHT"); r.info:SetJustifyV("MIDDLE")
  r.info:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.info:SetWidth(110)
  r:SetScript("OnEnter", function(self) self.hl:Show(); if self.tip then T.ShowTip(self, "ANCHOR_RIGHT", self.tipTitle or "", self.tip) end end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    if T.Click then T.Click() end
    if self.zone then LS.GoZone(self.zone) elseif self.guide then LS.PickOption(nil) elseif self.rid then LS.PickOption(self.rid) end
  end)
  r:Hide()
  return r
end

-- Craft card
card = NewCard(LW)
card.label = T.Text(card, 12, C.head); card.label:SetWordWrap(false)
card.chip = T.Chip(card)
card.icon = T.Icon(card, 56)
card.name = T.Text(card, 20, C.text)
card.sub = T.Text(card, 12, C.dim)
card.rule1, card.rule2 = Rule(card), Rule(card)
card.mlabel = T.Text(card, 12, C.head); card.mlabel:SetText("Materials")
card.price = T.Text(card, 12, C.text); card.price:SetJustifyH("RIGHT")
card.buy = T.Text(card, 12, C.text); card.buy:SetWordWrap(false); card.rule4 = Rule(card)
card.rows = {}
for i = 1, MAXMATS do card.rows[i] = NewMatRow(card) end
card.more = T.Text(card, 10, C.faint)
card.notes = {}
for i = 1, MAXNOTES do card.notes[i] = T.Text(card, 11, C.dim) end
card.rule3 = Rule(card)
card.olabel = T.Text(card, 12, C.head); card.olabel:SetText("Other options")
card.oall = CreateFrame("Button", nil, card)
card.oall:SetSize(130, 16)
card.oall.text = T.Text(card.oall, 10, C.info); card.oall.text:SetJustifyH("RIGHT"); card.oall.text:SetAllPoints()
card.oall:SetScript("OnClick", function() if T.Click then T.Click() end; if LS.ShowMore then LS.ShowMore("next") end end)
card.oall:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", "More recipes", "Every other recipe that still gives you points, with what each earns or costs.") end)
card.oall:SetScript("OnLeave", T.HideTip)
card.opts = {}
for i = 1, MAXOPTS do card.opts[i] = NewOptRow(card) end
local function HideOptions() card.rule3:Hide(); card.olabel:Hide(); card.oall:Hide(); for _, r in ipairs(card.opts) do r:Hide() end end
-- how many option rows the card shows: all of them, 0 (one "other options" line) or -1 (none) when the screen is short
local optRows = MAXOPTS

card.chip:SetScript("OnEnter", function(self)
  local d = self.diff
  if d then T.ShowTip(self, "ANCHOR_TOP", d.title or (d.name .. " recipe"), d.hint) end
end)
card.chip:SetScript("OnLeave", T.HideTip)
card.chip:EnableMouse(true)

-- Clicking a recipe shows it in the profession window. A soft highlight on hover says it can be clicked, a flash confirms it.
-- Route complete: where to go from here
card.again = T.Button(card, 190, 28, "Choose a profession", "primary")
T.OnClick(card.again, function() LS.OpenPage("picker") end)
card.gear = T.Button(card, 110, 28, "Gear")
card.gear.tipTitle, card.gear.tipText = "Gear", "Gear and enchants your professions can make for you and your alts."
T.OnClick(card.gear, function() LS.OpenPage("gear") end)
card.earn = T.Button(card, 170, 28, "Earn gold with it")
T.OnClick(card.earn, function() LS.OpenPage("earn") end)
T.OnAccent(function() card.again:Restyle() end)

local function RightClickCompact(_, btn) if btn == "RightButton" then ToggleCompact() end end

local function FlashHit(hit)
  if not (hit.flash and hit:IsVisible()) then return end
  local a = T.accent
  T.Tween("openflash" .. tostring(hit), 0.7, function(p) hit.flash:SetColorTexture(a[1], a[2], a[3], 0.30 * (1 - p)) end,
    function() hit.flash:SetColorTexture(1, 1, 1, 0) end)
end

-- id / label may be nil (the step is not matched to a recipe yet): the selector says so in chat instead of staying silent.
local function OpenFrom(hit, id, label)
  local ok, err = pcall(LS.OpenRecipe, id, label, function(good) if good then FlashHit(hit) end end)
  if not ok then LS.Say("could not open that recipe (" .. tostring(err):gsub("^.-:%d+: ", "") .. ").") end
end

local function NewHit(parent)
  local h = CreateFrame("Button", nil, parent)
  h:RegisterForClicks("LeftButtonUp")
  h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", StartDrag)
  h:SetScript("OnDragStop", StopDrag)
  h:SetScript("OnMouseUp", RightClickCompact)
  h.hl = h:CreateTexture(nil, "BACKGROUND"); h.hl:SetAllPoints(); h.hl:SetColorTexture(1, 1, 1, 0)
  h.flash = h:CreateTexture(nil, "OVERLAY"); h.flash:SetAllPoints(); h.flash:SetColorTexture(1, 1, 1, 0)
  h:SetScript("OnEnter", function(self)
    self.hl:SetColorTexture(1, 1, 1, 0.06)
    if self.tipTitle then T.ShowTip(self, "ANCHOR_RIGHT", self.tipTitle, self.tipText) end
  end)
  h:SetScript("OnLeave", function(self)
    self.hl:SetColorTexture(1, 1, 1, 0)
    if self.tipTitle then T.HideTip() end
  end)
  h:Hide()
  return h
end

card.hit = NewHit(card)
card.hit:SetScript("OnClick", function(self)
  T.Click()
  local st = LS.state
  if st and st.step and not st.complete then OpenFrom(self, st.step.spell, st.step.name) end
end)

-- Your next stop: a trainer, with the way to them on the map
local tc = NewCard(RW)
tc.glow = tc:CreateTexture(nil, "OVERLAY"); tc.glow:SetAllPoints(); tc.glow:SetColorTexture(0, 0, 0, 0)
tc.label = T.Text(tc, 12, C.head); tc.label:SetWordWrap(false)
tc.chip = T.Chip(tc)
tc.title = T.Text(tc, 16, C.text)
tc.desc = T.Text(tc, 11, C.dim)
tc.map = LS.NewMapView(tc, RT, 142)
tc.tname = T.Text(tc, 13, C.text); tc.tname:SetWordWrap(false)
tc.tcount = T.Text(tc, 10, C.faint); tc.tcount:SetJustifyH("RIGHT")
tc.zone = T.Text(tc, 12, C.dim)
tc.note = T.Text(tc, 10, C.faint)
tc.after = { T.Text(tc, 11, C.dim), T.Text(tc, 11, C.dim), T.Text(tc, 11, C.dim) }     -- not learned yet: what comes after the trainer
tc.go = T.Button(tc, 112, 26, "Go there")
tc.nxt = T.Button(tc, 112, 26, "Next trainer")
T.OnAccent(function() tc.go:Restyle() end)

-- hiding the panel ends the pulse
f:SetScript("OnHide", function()
  T.Cancel("pulse"); tc.pulsing = false
  if LS.MenuPlace and not LS.covered then LS.MenuPlace() end
end)

T.OnClick(tc.go, function()
  if LS.navTarget then LS.NavStop() elseif tc.learn then LS.GoLearn(tc.learn) else LS.GoTrainer(tc.rank) end
end)
T.OnClick(tc.nxt, function()
  if not tc.rank then return end
  if LS.navTarget then LS.NavStop() end
  LS.NextTrainer(tc.rank); LS.Refresh()
end)

-- With no trainer left to visit, the right card says what comes after this step
local nx = NewCard(RW)
nx.label = T.Text(nx, 12, C.head); nx.label:SetText("After this")
nx.rows = {}
for i = 1, 5 do
  local r = CreateFrame("Frame", nil, nx); r:SetSize(RT, 38)
  r.icon = T.Icon(r, 36); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWidth(RT - 47); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 45, -4)
  r.info = T.Text(r, 12, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(RT - 47); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 45, -20)
  r:SetPoint("TOPLEFT", nx, "TOPLEFT", TX, -(36 + (i - 1) * 43))
  nx.rows[i] = r
end

-- The step count in the header, and what the rest costs at the bottom: both open the whole route
local rt = CreateFrame("Frame", nil, f)
rt:SetAllPoints(f)
local function RouteLink(b)
  b:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", "Your route", "Every step ahead, what it costs you and the skill your gold reaches.") end)
  b:SetScript("OnLeave", T.HideTip)
  b:SetScript("OnClick", function() T.Click(); LS.OpenPage("route") end)
end
rt.all = CreateFrame("Button", nil, rt); rt.all:SetSize(150, 20); rt.all:SetPoint("TOPRIGHT", rt, "TOPRIGHT", -PAD - 2, -11)
rt.count = T.Text(rt.all, 12, C.dim); rt.count:SetJustifyH("RIGHT"); rt.count:SetJustifyV("MIDDLE"); rt.count:SetWordWrap(false); rt.count:SetAllPoints()
RouteLink(rt.all)
rt.cost = CreateFrame("Button", nil, rt); rt.cost:SetSize(316, 24)
rt.cost.text = T.Text(rt.cost, 13, C.text); rt.cost.text:SetWordWrap(false); rt.cost.text:SetJustifyV("MIDDLE"); rt.cost.text:SetAllPoints()
RouteLink(rt.cost)
-- when the route and the game disagree (LS.RouteCheck): hover for what it means, click for the list in chat
rt.check = CreateFrame("Button", nil, rt); rt.check:SetSize(130, 16); rt.check:SetPoint("RIGHT", rt.all, "LEFT", -6, 0)
rt.check.text = T.Text(rt.check, 12, C.warn); rt.check.text:SetWordWrap(false); rt.check.text:SetJustifyH("RIGHT"); rt.check.text:SetAllPoints()
rt.check:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", "Route check", self.tip) end)
rt.check:SetScript("OnLeave", function() T.HideTip() end)
rt.check:SetScript("OnClick", function() if SlashCmdList and SlashCmdList.LEVELSMITH then SlashCmdList.LEVELSMITH("check") end end)

f.btnOpen = T.Button(f, 170, 28, "Open recipe")
f.btnOpts = T.Button(f, 100, 28, "Shopping")
f.btnOpts.tipTitle = "Shopping list"
f.btnOpts.tipText = "The recipes to learn and the materials to buy, by skill range."
T.OnClick(f.btnOpts, function() LS.OpenPage("shop") end)
-- The button is dimmed when the recipe cannot be shown right now, but a click is never silent: it says why.
f.btnOpen.flash = f.btnOpen:CreateTexture(nil, "OVERLAY"); f.btnOpen.flash:SetAllPoints(); f.btnOpen.flash:SetColorTexture(1, 1, 1, 0)
f.btnOpen:SetScript("OnClick", function(self)
  T.Click()
  if self.shop then LS.ToggleShop() return end          -- not learned yet: what to bring for the first step
  if self.window then LS.OpenProfession() return end
  if self.train then                                    -- at a skill cap: the same as Go there on the training card
    if LS.navTarget then LS.NavStop() else LS.GoTrainer() end
    return
  end
  if self.learn then LS.GoLearn(LS.state and LS.state.learn) return end
  if self.craft then LS.CraftCurrent() return end      -- "Craft N": the whole step in one press (handy on a controller)
  local st = LS.state
  if st and st.step and not st.complete then OpenFrom(self, st.step.spell, st.step.name) else LS.OpenCurrent() end
end)

-- Gathering professions: one button that keeps the panel up (or stops) in place of Open recipe and More
f.btnTrack = T.Button(f, 170, 28, "Keep on screen", "primary")
T.OnClick(f.btnTrack, function()
  if LS.TrackKey() == LS.prof then LS.Track(nil) else LS.Track(LS.prof) end
end)
T.OnAccent(function() f.btnTrack:Restyle() end)

-- The small view: the step, what it needs, and where to go next
local cp = T.Card(f)
cp:SetWidth(SW)
cp.label = T.Text(cp, 12, C.head); cp.label:SetWordWrap(false)
cp.icon = T.Icon(cp, 40)
cp.name = T.Text(cp, 15, C.text)
cp.left = T.Text(cp, 12, C.dim); cp.left:SetWordWrap(false)
cp.mats = T.Text(cp, 12, C.dim)
cp.rows = {}
for i = 1, MAXMATS do
  local r = CreateFrame("Frame", nil, cp); r:SetSize(ST, 26); r:EnableMouse(true)
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.count = T.Text(r, 12, C.text); r.count:SetJustifyH("RIGHT"); r.count:SetWordWrap(false); r.count:SetPoint("RIGHT", r, "RIGHT", 0, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("LEFT", r, "LEFT", 31, 0); r.name:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
  r:SetScript("OnEnter", ShowMatTip); r:SetScript("OnLeave", T.HideTip)
  r:SetScript("OnMouseUp", function(self, button) LS.ErrandClick(button, self.itemID, (self.need or 0) - (self.have or 0)) end)
  cp.rows[i] = r
end
cp.rule = Rule(cp)
cp.train = T.Text(cp, 12, C.text)
cp.go = T.Button(cp, 86, 22, "Go there")
T.OnClick(cp.go, function() if LS.navTarget then LS.NavStop() else LS.GoTrainer(tc.rank) end end)
f.btnGuide = T.Button(f, 80, 28, "Guide")
f.btnGuide.tipTitle = "Full view"
T.OnClick(f.btnGuide, ToggleCompact)
cp.hit = NewHit(cp)
cp.hit:SetScript("OnClick", function(self)
  T.Click()
  local st = LS.state
  if st and st.step and not st.complete then OpenFrom(self, st.step.spell, st.step.name) end
end)

-- Rendering ------------------------------------------------------------------------------------------------------------
local function Paint(c, s) return T.Paint(c, s) end

local function BuildNotes(st, s)
  local out = {}
  local e = st.learn
  if st.peek then out[#out + 1] = Paint(C.gold, "Open") .. "   " .. Paint(C.text, "Open your " .. st.prof .. " window once, so LevelSmith can see which recipes you know.")
  elseif e and not (e.get and s.formula) then out[#out + 1] = Paint(C.gold, "Learn") .. "   " .. Paint(C.text, LS.LearnText(e))
  elseif not e and not s.learned then out[#out + 1] = Paint(C.bad, "Not learned") .. "   " .. "Learn or buy this recipe first." end
  -- the recipes the next steps need, so one visit to the trainer covers them
  local soon = {}
  for _, n in ipairs(st.learnNext or {}) do soon[#soon + 1] = n.name .. " (by " .. n.by .. ")" end
  if #soon > 0 then out[#out + 1] = Paint(C.gold, "Learn next") .. "   " .. Paint(C.text, table.concat(soon, ", ")) .. "." end
  if s.difficulty == "trivial" then out[#out + 1] = Paint(C.bad, "Grey") .. "   " .. "No skill-ups here. Skip ahead; the route may be off for this realm." end
  if s.train and st.training then out[#out + 1] = Paint(C.gold, "Train") .. "   " .. Paint(C.text, s.train) end
  if s.formula then out[#out + 1] = Paint(C.info, "Get") .. "   " .. Paint(C.text, s.formula) end
  for _, a in ipairs(s.also or {}) do
    local needs = {}
    for _, m in ipairs(a.mats or {}) do needs[#needs + 1] = T.Commas(m.need) .. " " .. m.name end
    out[#out + 1] = Paint(C.info, "Also") .. "   " .. Paint(C.text, "Make " .. T.Commas(a.crafts) .. " " .. a.name)
      .. " in the same stretch" .. (#needs > 0 and (": " .. table.concat(needs, ", ")) or "") .. "."
  end
  local move = LS.MoveNote(st)
  if move then out[#out + 1] = Paint(C.gold, "Better now") .. "   " .. Paint(C.text, move) end
  if s.plan and not move then out[#out + 1] = Paint(C.good, "On plan") .. "   " .. s.plan end
  local alt = LS.AltNote(s.spell)
  if alt then out[#out + 1] = Paint(C.good, "Send") .. "   " .. alt end
  -- one extra hint at most, the most useful one (the rest are in More)
  if s.writ then out[#out + 1] = Paint(C.gold, "Writ") .. "   " .. s.writ
  elseif s.cheaper then out[#out + 1] = Paint(C.good, "Cheaper") .. "   " .. s.cheaper
  elseif s.farm then out[#out + 1] = Paint(C.info, "Farm") .. "   " .. s.farm:gsub(" in %.", ".", 1)   -- no zone known: no "in"
  elseif s.upgrade then out[#out + 1] = Paint(C.good, "Upgrade") .. "   " .. s.upgrade
  elseif s.note then out[#out + 1] = Paint(C.faint, "Tip") .. "   " .. s.note
  elseif s.alt then out[#out + 1] = Paint(C.faint, "Alt") .. "   " .. s.alt end
  return out
end

local function CountColor(m)
  if m.have >= m.need then return C.good end
  if m.have > 0 then return C.warn end
  return C.bad
end

-- What the card says at a skill cap whose next rank isn't trained: crafting gives no points, so training comes first.
local function CappedText(t)
  if t.rank == "Apprentice" then return "Learn it from a trainer to start." end
  return "No skill points from crafting at " .. t.capSkill .. " until you learn " .. t.rank .. "."
end

local GATHER_NOW = { mine = "Mine now", pick = "Pick now", skin = "Skin now", fish = "Fish now" }
-- The top of the card: the big icon, and beside it what this is, its name and what to do. Returns the height after it
local function Head(icon, color, label, name, sub)
  card.icon:ClearAllPoints(); card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -16)
  card.icon:SetIcon(icon); card.icon:SetBorder(color); card.icon:Show()
  card.label:SetText(label)
  card.name:SetText(name); T.Color(card.name, color)
  card.sub:SetText(sub)
  T.Place(card.label, card, HX, 15, HW - (card.chip:IsShown() and card.chip:GetWidth() or 0))
  local nh = T.Place(card.name, card, HX, 31, HW)
  local sh = T.Place(card.sub, card, HX, 31 + nh + 3, HW)
  return max(16 + 56, 31 + nh + 3 + sh) + 12
end
local function Chip(word, color, diff)
  card.chip:SetShown(word ~= nil)
  if not word then return end
  card.chip:Set(word, color); card.chip.diff = diff
  card.chip:ClearAllPoints(); card.chip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -TX + 6, -13)
end
local function HideMats()
  card.rule1:Hide(); card.mlabel:Hide(); card.price:Hide(); card.buy:Hide(); card.rule4:Hide(); card.more:Hide(); card.hit:Hide()
  for _, r in ipairs(card.rows) do r:Hide() end
end
-- the notes from cy down; returns the height after them
local function Notes(list, cy, plain)
  if #list > 0 and not plain then PlaceRule(card.rule2, card, cy); cy = cy + 9 else card.rule2:Hide() end
  for i = 1, MAXNOTES do
    local n = card.notes[i]
    n:SetText(list[i] or ""); n:SetShown(list[i] ~= nil)
    if list[i] then cy = cy + T.Place(n, card, TX, cy, TW) + 6 end
  end
  return cy
end
local function MoveNote(st)
  local move = LS.MoveNote(st)
  return move and (Paint(C.gold, "Better now") .. "   " .. Paint(C.text, move)) or nil
end

-- returns the card's height
local function LayoutCraft(st, y)
  card:ClearAllPoints(); card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  card:SetWidth(st.complete and W - PAD * 2 or LW)
  local done = f.doneUntil and GetTime() < f.doneUntil
  card.again:SetShown(st.complete and true or false); card.gear:SetShown(st.complete and not st.gather and true or false); card.earn:SetShown(st.complete and not st.gather and true or false)

  if st.complete then
    Chip("Complete", C.good)
    HideMats(); HideOptions()
    local cy = Head(st.icon, C.good, "Done", "Route complete", (st.prof or "This profession") .. " is maxed at " .. st.total .. ".")
    cy = Notes({ MoveNote(st) }, cy, true) + 4
    card.again:ClearAllPoints(); card.again:SetPoint("TOPLEFT", card, "TOPLEFT", HX, -cy)
    card.earn:ClearAllPoints(); card.earn:SetPoint("LEFT", card.again, "RIGHT", 8, 0)
    card.gear:ClearAllPoints(); card.gear:SetPoint("LEFT", card.earn, "RIGHT", 8, 0)
    return cy + 28 + 18
  end

  local s = st.step
  if st.capped then
    local t = st.training
    Chip("Skill cap", C.gold)
    HideMats(); HideOptions()
    local cy = Head(st.icon, C.text, done and (Paint(C.good, "Step done") .. Paint(C.faint, "   ·   now train")) or "Train first", t.rank .. " " .. (st.prof or ""), CappedText(t))
    return Notes({ Paint(C.info, "Then") .. "   " .. Paint(C.text, "Craft " .. s.craftsLeft .. " " .. s.name) .. " until skill " .. s.to .. ".", MoveNote(st) }, cy) + 10
  end

  local D = T.DIFF[s.difficulty] or T.DIFF.medium
  local label
  if not st.learn and done then label = Paint(C.good, "Step done") .. Paint(C.faint, "   ·   next up")
  else label = st.peek and "Open your window first" or st.learn and "Learn this first" or s.estimated and "Craft now  " .. Paint(C.faint, "(colour estimated)") or "Craft now" end
  if st.learn then Chip("Not learned", C.gold) else Chip(D.name, D, D) end
  local cy = Head(s.icon or (s.makes and T.ItemIcon(s.makes)) or st.icon, D, label, s.name,
    st.learn and (Paint(C.text, "Then craft " .. s.craftsLeft) .. Paint(C.dim, "   ·   until skill " .. s.to))
      or Paint(C.text, s.craftsLeft .. (s.craftsLeft == 1 and " craft" or " crafts") .. " left") .. Paint(C.dim, "   ·   " .. (s.hold and "for " .. s.holdFor or "until skill " .. s.to)))
  -- the icon and name together are one click target: it shows this recipe in the profession window
  card.hit:ClearAllPoints()
  card.hit:SetPoint("TOPLEFT", card, "TOPLEFT", TX - 4, -10)
  card.hit:SetSize(TW + 8, cy - 16)
  card.hit.tipTitle = s.name
  card.hit.tipText = s.spell and ("Click to show this recipe in your profession window." .. (s.learned and "" or " You haven't learned it yet."))
    or "Open your profession window so I can match this recipe by name."
  card.hit:Show()

  -- materials
  card.rule1:Hide()
  card.mlabel:SetText("Materials"); card.mlabel:Show(); T.Place(card.mlabel, card, TX, cy, 150)
  cy = cy + 19
  local missing, last = 0, nil
  for _, m in ipairs(s.mats) do if m.missing > 0 then missing, last = missing + 1, m end end
  local n = min(#s.mats, MAXMATS)
  for i = 1, MAXMATS do
    local row, m = card.rows[i], s.mats[i]
    if m then
      row.itemID, row.need, row.have = m.id, m.need, m.have
      row.icon:SetIcon(T.ItemIcon(m.id)); row.icon:SetShort(m.have < m.need)
      row.icon:SetBorder(m.have >= m.need and C.border or T.Mix(C.border, CountColor(m), 0.5))
      row.name:SetText(m.name)
      row.count:SetText(Paint(CountColor(m), T.Commas(m.have) .. " / " .. T.Commas(m.need)))
      row.farm.Show_(m.have < m.need)
      PlaceRow(row, i, n, cy)
      row:Show()
    else
      row:Hide()
    end
  end
  cy = cy + RowsHeight(n)
  if #s.mats > n then
    card.more:SetText("+ " .. (#s.mats - n) .. " more in the shopping list")
    cy = cy + 1 + T.Place(card.more, card, TX, cy, TW) + 3
    card.more:Show()
  else
    card.more:SetText(""); card.more:Hide()
  end
  -- what's still to buy, on one line
  card.buy:SetShown(#s.mats > 0); card.price:SetShown(#s.mats > 0); card.rule4:Hide()
  if #s.mats > 0 then
    PlaceRule(card.rule4, card, cy + 2); cy = cy + 10
    card.buy:SetText(missing == 0 and Paint(C.good, "All in bags") or missing == 1 and "Buy " .. T.Commas(last.missing) .. " " .. last.name or missing .. " items to get")
    card.price:SetText(missing > 0 and s.gold and T.Money(s.gold) or "")
    card.price:ClearAllPoints(); card.price:SetPoint("TOPRIGHT", card, "TOPRIGHT", -TX, -cy); card.price:SetWidth(90)
    T.Place(card.buy, card, TX, cy, TW - (missing > 0 and s.gold and 94 or 0))
    cy = cy + 21
  end

  -- other recipes that give points (only while the profession window is open: that's when the game says what gives points)
  local opts = s.options
  if opts and #opts > 0 and optRows >= 0 then
    PlaceRule(card.rule3, card, cy); cy = cy + 8
    card.olabel:SetText("Other options"); card.olabel:Show(); T.Place(card.olabel, card, TX, cy, 150)
    card.oall.text:SetText(#opts .. (#opts == 1 and " more recipe" or " more recipes") .. "  ›")
    card.oall:ClearAllPoints(); card.oall:SetPoint("TOPRIGHT", card, "TOPRIGHT", -TX, -cy); card.oall:Show()
    for _, r in ipairs(card.opts) do r:Hide(); r.rid, r.guide = nil, nil end
    cy = cy + 22
  else
    HideOptions()
  end
  return Notes(BuildNotes(st, s), cy) + 8
end

local function TrainingColor(t)
  if t.status == "ready" then return C.good end
  if t.status == "level" then return C.bad end
  return C.dim
end

local function TrainingChipText(t)
  if t.status == "ready" then return "Ready now" end
  if t.status == "level" then return "Needs level " .. t.minLevel end
  return "At skill " .. t.minSkill
end

-- t.how: what to do when it is not a plain trainer visit ("Buy and read the Expert Cookbook", "Do the Triage quest").
local function TrainingDesc(t)
  if t.desc then return t.desc end
  local past = " before you " .. (t.verb or "craft") .. " past skill "
  local lead = t.how or "Learn it"
  if t.status == "ready" then
    return lead .. past .. t.capSkill .. "."
  elseif t.status == "level" then
    return "You are level " .. t.level .. "; this rank needs level " .. t.minLevel .. ". " .. lead .. past .. t.capSkill .. "."
  end
  local d = (t.how and "Available" or "Train") .. " at skill " .. t.minSkill .. " (" .. t.away .. " away)" .. (t.minLevel > 1 and (" and level " .. t.minLevel) or "") .. ". " .. lead .. past .. t.capSkill .. "."
  if t.level < t.minLevel then d = d .. " " .. Paint(C.bad, "You are level " .. t.level .. ".") end
  return d
end

-- The next rank to train, however far away: the guide always shows where the road leads (LS.TrainingStatus only speaks up shortly before)
local function NextRank(st)
  if st.training then return st.training end
  local cap = LS.PDB().maxSkill
  local level = UnitLevel and UnitLevel("player") or 1
  for _, t in ipairs(LS.TRAINING) do
    if (cap and cap <= t.capSkill) or (not cap and st.skill <= t.capSkill) then
      local out = { rank = t.rank, minSkill = t.minSkill, capSkill = t.capSkill, minLevel = t.minLevel, level = level, how = t.how, status = "later", away = max(0, t.minSkill - st.skill), verb = st.gather }
      out.trainer, out.pick, out.count = LS.PickTrainer(t.rank)
      return out
    end
  end
end

-- Not learned yet: what comes after the trainer.
local function AfterNotes(st)
  local s, out = st.step, {}
  if not st.unlearned or st.gather or not s then return out end
  out[1] = Paint(C.info, "Then") .. "   " .. Paint(C.text, "Craft " .. s.craftsLeft .. " " .. s.name) .. " until skill " .. s.to .. "."
  if #s.mats > 0 then
    local list = {}
    for _, m in ipairs(s.mats) do list[#list + 1] = T.Commas(m.need) .. " " .. m.name .. (m.missing == 0 and Paint(C.good, " (have)") or "") end
    out[#out + 1] = Paint(C.info, "Bring") .. "   " .. Paint(C.text, table.concat(list, ", ")) .. "."
  end
  out[#out + 1] = MoveNote(st)
  return out
end

-- The right card: a trainer and the way there. wide: the profession isn't learned, so it is the only card and as wide as both
local function LayoutTraining(st, t, y, wide)
  local learn = not st.unlearned and not st.capped and st.learn and st.learn.trainer and st.learn or nil
  tc.learn, tc.rank = learn, t and t.rank
  local tr = learn and learn.trainer or t.trainer
  local count = learn and 1 or t.count or 1
  local w = wide and (LW + 8 + RW) or RW
  local tw = wide and LW - 36 or RT
  tc:SetWidth(w)
  tc:ClearAllPoints()
  if wide then tc:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y) else tc:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -y) end
  local cy = 15
  local col = learn and C.gold or TrainingColor(t)
  tc.chip:Set(learn and "Learn" or TrainingChipText(t), col)
  tc.chip:ClearAllPoints(); tc.chip:SetPoint("TOPRIGHT", tc, "TOPLEFT", TX + tw + 6, -13)
  tc.label:SetText(st.unlearned and "Start here" or learn and "Your next stop" or st.capped and "Training" or "Before skill " .. t.capSkill)
  T.Place(tc.label, tc, TX, cy, tw - tc.chip:GetWidth() + 4)
  cy = cy + 17
  tc.title:SetText(learn and learn.name or t.rank .. " " .. (LS.PROFNAME or ""))
  cy = cy + T.Place(tc.title, tc, TX, cy, tw) + 4
  -- plain visits need no more words; books, quests and a level that's too low do
  local say = not learn and (wide or t.how or t.desc or t.status == "level" or t.level < t.minLevel)
  tc.desc:SetText(say and TrainingDesc(t) or ""); tc.desc:SetShown(say and true or false)
  if say then cy = cy + T.Place(tc.desc, tc, TX, cy, tw) + 5 end
  cy = cy + 3

  if tr then
    tc.map:ClearAllPoints()
    if wide then tc.map:SetPoint("TOPRIGHT", tc, "TOPRIGHT", -TX, -20)
    else tc.map:SetPoint("TOPLEFT", tc, "TOPLEFT", TX, -cy); cy = cy + 142 + 8 end
    tc.map:Show(); tc.map:Go(tr, LS.P.icon)
    tc.tname:SetText(tr.name); tc.tname:ClearAllPoints(); tc.tname:SetPoint("TOPLEFT", tc, "TOPLEFT", TX, -cy)
    tc.tname:SetWidth(tw - (count > 1 and 52 or 0))
    tc.tcount:SetText(count > 1 and (t.pick .. " of " .. count) or "")
    tc.tcount:ClearAllPoints(); tc.tcount:SetPoint("TOPRIGHT", tc, "TOPLEFT", TX + tw, -(cy + 1)); tc.tcount:SetWidth(50)
    cy = cy + 17
    tc.zone:SetText(tr.zone)
    cy = cy + T.Place(tc.zone, tc, TX, cy, tw) + 2
    tc.note:SetText(tr.note or ""); tc.note:SetShown(tr.note ~= nil)
    if tr.note then cy = cy + T.Place(tc.note, tc, TX, cy, tw) + 2 end
    tc.tname:Show(); tc.zone:Show(); tc.tcount:SetShown(count > 1)
    cy = cy + 7
    tc.go:ClearAllPoints(); tc.go:SetPoint("TOPLEFT", tc, "TOPLEFT", TX, -cy)
    tc.go:SetLabel(LS.navTarget and "Stop" or "Go there")
    tc.go:SetStyle(LS.navTarget and "danger" or wide and "primary" or nil)
    local below = st.capped and not st.gather                  -- the button under the cards leads there
    tc.go:SetShown(not below)
    tc.nxt:ClearAllPoints()
    if below then tc.nxt:SetPoint("TOPLEFT", tc, "TOPLEFT", TX, -cy) else tc.nxt:SetPoint("LEFT", tc.go, "RIGHT", 4, 0) end
    tc.nxt:SetShown(count > 1)
    cy = cy + 26 + 14
  else
    tc.map:Hide(); tc.tname:Hide(); tc.tcount:Hide(); tc.note:Hide(); tc.go:Hide(); tc.nxt:Hide()
    tc.zone:SetText("No trainer data for your faction.")
    tc.zone:Show()
    cy = cy + T.Place(tc.zone, tc, TX, cy, tw) + 14
  end
  local after = AfterNotes(st)
  for i, n in ipairs(tc.after) do
    n:SetText(after[i] or ""); n:SetShown(after[i] ~= nil)
    if after[i] then cy = cy + T.Place(n, tc, TX, cy, tw) + 6 end
  end
  if #after > 0 then cy = cy + 6 end

  -- when it becomes time to train: three gentle pulses, then a still glow. Never an endless animation: that redrew the panel
  -- every frame for as long as training was due, which a handheld (the AYN Thor) feels as heat
  if not learn and not wide and t.status == "ready" then
    if not tc.pulsing then
      tc.pulsing = true
      T.Tween("pulse", 5.4, function(p)
        if not tc:IsVisible() then return end
        tc.glow:SetColorTexture(1, 0.75, 0.25, 0.02 + 0.08 * (0.5 - 0.5 * math.cos(p * 3 * 2 * math.pi)))
      end, function() tc.glow:SetColorTexture(1, 0.75, 0.25, 0.04) end)
    end
  else
    T.Cancel("pulse"); tc.pulsing = false
    tc.glow:SetColorTexture(0, 0, 0, 0)
  end
  return cy
end

-- The right card when no trainer is left to visit
local function LayoutAfter(st, y)
  nx:ClearAllPoints(); nx:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -y)
  T.Place(nx.label, nx, TX, 15, RT)
  local list, now = LS.RoadPlaces(st)
  local n = 0
  for i = now + 1, #list do
    local p, r = list[i], nx.rows[n + 1]
    if not r then break end
    if not p.train then
      n = n + 1
      r.icon:SetIcon(p.icon); r.name:SetText(p.name); r.info:SetText("Skill " .. p.at .. " to " .. p.to); r.info:SetShown((r.name:GetStringHeight() or 0) < 20)   -- a long name takes both lines
      r:Show()
    end
  end
  for i = n + 1, #nx.rows do nx.rows[i]:Hide() end
  nx:SetShown(n > 0)
  return 36 + n * 43 + 12
end

-- What the rest costs and how far your gold goes. Worked out again only when the guide draws, and at most every other second
local function CostLine(st)
  if st.gather or st.complete then return "" end
  local key = tostring(LS.prof) .. floor(st.skill)
  if rt.costKey == key and GetTime() - rt.costAt < 2 then return rt.costText end
  local target = LS.NextBracket(st.skill)
  if target < LS.TOTAL and (LS.PDB().maxSkill or 0) > target then target = min(LS.TOTAL, target + 75) end
  local ok, R = pcall(LS.RouteTo, target)
  local text = ""
  if ok and R and not R.past then
    text = Paint(C.head, "Cost to " .. target) .. "  " .. (R.cost > 0 and (R.unpriced > 0 and Paint(C.dim, "at least ") or "") .. T.Money(R.cost) or R.unpriced > 0 and Paint(C.dim, "no prices yet") or Paint(C.good, "nothing to buy"))
    if R.cost > 0 and R.unpriced == 0 then text = text .. "     " .. Paint(C.head, "Your gold reaches") .. " " .. (R.reach or R.skill) end
  end
  rt.costKey, rt.costAt, rt.costText = key, GetTime(), text
  return text
end
local function LayoutHeader(st)
  rt.count:SetText(st.stepNo and not st.complete and ("Step " .. st.stepNo .. " of " .. st.stepTotal .. (st.gather and "" or "  ›")) or "")
  rt.all:EnableMouse(not st.gather)
  local ck = st.check
  if ck and ck.grey > 0 then
    rt.check.text:SetText(ck.grey .. (ck.grey == 1 and " step differs" or " steps differ"))
    rt.check.tip = ck.grey .. " step" .. (ck.grey == 1 and "" or "s") .. " of this route go grey earlier in your game than the guide expects. "
      .. "The craft card follows your game there. Click for the list (send it in and the route gets fixed)."
    rt.check:Show()
  else
    rt.check:Hide()
  end
end

-- The small view
local function LayoutCompact(st)
  local y = 56
  cp:ClearAllPoints(); cp:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -y)
  local s = st.step
  local icon, color, label, name, left, note = st.icon, C.gold, nil, nil, "", nil
  local mats = {}
  if st.complete then color, label, name = C.good, "Done", "Route complete"
  elseif st.capped or st.unlearned then
    label, name, note = st.unlearned and "Start here" or "Train first", st.training.rank .. " " .. (st.prof or ""), CappedText(st.training)
  elseif st.gather then
    local first = s.chip and s.targets[1]
    icon, color, label, name, left = first and T.ItemIcon(first.id) or icon, s.chip and T.DIFF[s.difficulty] or C.text, GATHER_NOW[st.gather], s.name, "until skill " .. s.to
    local zones = {}
    for i = 1, min(3, #s.zones) do zones[i] = s.zones[i].zone end
    note = table.concat(zones, ", ")
  else
    icon, color = s.icon or (s.makes and T.ItemIcon(s.makes)) or icon, T.DIFF[s.difficulty] or T.DIFF.medium
    label, name = st.learn and "Learn this first" or "Craft now", s.name
    left = Paint(C.text, s.craftsLeft .. " left") .. "   ·   " .. (s.hold and "for " .. s.holdFor or "until skill " .. s.to)
    note = st.learn and Paint(C.gold, LS.LearnFrom(st.learn)) or nil
    mats = s.mats
  end
  cp.icon:SetIcon(icon); cp.icon:SetBorder(color); cp.icon:ClearAllPoints(); cp.icon:SetPoint("TOPLEFT", cp, "TOPLEFT", SX, -14)
  cp.label:SetText(label); T.Place(cp.label, cp, SX + 50, 13, ST - 50)
  cp.name:SetText(name); T.Color(cp.name, color)
  local cy = 28 + T.Place(cp.name, cp, SX + 50, 28, ST - 50)
  cp.left:SetText(left)
  if left ~= "" then cp.left:SetWidth(ST - 50); T.Shrink(cp.left, 12, 10); cy = cy + 2 + T.Place(cp.left, cp, SX + 50, cy + 2, ST - 50) end
  cy = max(cy, 56) + 8
  cp.hit:SetShown(not (st.complete or st.capped or st.unlearned or st.gather))
  if cp.hit:IsShown() then
    cp.hit:ClearAllPoints(); cp.hit:SetPoint("TOPLEFT", cp, "TOPLEFT", SX - 4, -9); cp.hit:SetSize(ST + 8, cy - 12)
    cp.hit.tipTitle = s.name
    cp.hit.tipText = s.spell and ("Click to show this recipe in your profession window." .. (s.learned and "" or " You haven't learned it yet."))
      or "Open your profession window so I can match this recipe by name."
  end
  cp.mats:SetText(note or ""); cp.mats:SetShown(note ~= nil)
  if note then cy = cy + T.Place(cp.mats, cp, SX, cy, ST) + 6 end
  for i, r in ipairs(cp.rows) do
    local m = mats[i]
    r:SetShown(m ~= nil)
    if m then
      r.itemID, r.need, r.have = m.id, m.need, m.have
      r.icon:SetIcon(T.ItemIcon(m.id)); r.icon:SetShort(m.have < m.need); r.name:SetText(m.name)
      r.count:SetText(Paint(CountColor(m), T.Commas(m.have) .. " / " .. T.Commas(m.need)))
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", cp, "TOPLEFT", SX, -cy)
      cy = cy + 29
    end
  end
  local t = not st.complete and NextRank(st) or nil
  tc.rank = t and t.rank
  if st.capped and not st.gather then t = nil end              -- the card is about the trainer already, and the button below leads there
  cp.rule:Hide(); cp.train:SetShown(t ~= nil); cp.go:SetShown(t ~= nil and t.trainer ~= nil)
  if t then
    cp.rule:ClearAllPoints(); cp.rule:SetPoint("TOPLEFT", cp, "TOPLEFT", SX, -(cy + 1)); cp.rule:SetPoint("TOPRIGHT", cp, "TOPRIGHT", -SX, -(cy + 1)); cp.rule:Show()
    cy = cy + 9
    cp.train:SetText(Paint(C.head, "Before skill " .. t.capSkill) .. "\n" .. t.rank .. " " .. (LS.PROFNAME or ""))
    local h = T.Place(cp.train, cp, SX, cy, ST - 92)
    cp.go:ClearAllPoints(); cp.go:SetPoint("TOPRIGHT", cp, "TOPRIGHT", -SX, -(cy + 3))
    cp.go:SetLabel(LS.navTarget and "Stop" or "Go there"); cp.go:SetStyle(LS.navTarget and "danger" or nil)
    cy = cy + max(h, 28)
  end
  cy = cy + 14
  cp:SetHeight(cy)
  y = y + cy + 9
  local b = st.gather and f.btnTrack or f.btnOpen
  b:SetShown(not st.complete or st.gather and true or false)
  b:SetWidth(SW - 86); b.label:SetWidth(SW - 94); b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -y); b:Restyle()
  f.btnGuide:ClearAllPoints(); f.btnGuide:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -y); f.btnGuide:Show()
  return y + 28 + 9
end

-- Gathering card: what to gather now (in the game's own difficulty colours), where, and what helps. Same card, other rows.
local GATHER_HINT = { optimal = "Every one should give you a point.", medium = "Most give you a point.", easy = "Points are getting rare.",
  trivial = "No more points from these." }
local function GatherCapped(t) return "No skill points past " .. t.capSkill .. " until you learn " .. t.rank .. "." end
local function GatherColor(s) return s.capped and C.gold or (s.chip and T.DIFF[s.difficulty]) or T.accent end

local function GatherNotes(st, s)
  local out = {}
  local function add(col, head, text) out[#out + 1] = Paint(col, head) .. "   " .. text end
  if s.tool then add(C.bad, "Tool", "Carry a " .. s.tool .. ". Trade supply vendors sell it.") end
  if s.trackOff then add(C.warn, "Tracking", s.trackOff .. " is off. Turn it on to see nodes on your minimap.") end
  if s.train and st.training then add(C.gold, "Train", Paint(C.text, s.train)) end
  if s.advice then add(C.info, st.gather == "skin" and "Beasts" or "Lure", s.advice) end
  if s.smelt and #s.smelt > 0 then
    local names = {}
    for _, b in ipairs(s.smelt) do names[#names + 1] = Paint(T.DIFF[b.diff], b.name) end
    add(C.info, "Smelt", table.concat(names, ", ") .. (#names == 1 and " gives" or " give") .. " points too.")
  end
  if s.note then add(C.faint, "Tip", s.note) end
  return out
end

local function ZoneTip(z)
  local out = {}
  if z.text then out[#out + 1] = z.text:sub(1, 1):upper() .. z.text:sub(2) .. "." end
  if z.levels then out[#out + 1] = "Zone levels about " .. z.levels[1] .. "-" .. z.levels[2] .. " (classic-era, may differ on WoW Forever)." end
  out[#out + 1] = z.one and "Unconfirmed: only one of the WoW Forever guides LevelSmith checks names this zone for this skill."
    or "At least two WoW Forever guides name this zone for this skill."
  if z.spot then out[#out + 1] = "You've gathered here: " .. z.spot.n .. " " .. LS.ItemName(z.spot.id) .. ". Click to go back to your spot." end
  return table.concat(out, " ")
end

local function LayoutGather(st, y)
  if st.complete then return LayoutCraft(st, y) end
  local s = st.step
  local D = GatherColor(s)
  card:ClearAllPoints(); card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  card:SetWidth(LW)
  HideMats(); card.oall:Hide()
  local done = f.doneUntil and GetTime() < f.doneUntil
  if s.capped then Chip("Skill cap", C.gold)
  elseif s.chip then Chip(D.name, D, { title = D.name .. " at your skill", hint = GATHER_HINT[s.difficulty] }) else Chip() end
  local first = s.chip and s.targets[1]
  local cy = Head(first and T.ItemIcon(first.id) or st.icon, (s.capped or s.chip) and D or C.text,
    st.unlearned and "Start here" or s.capped and "Train first" or done and (Paint(C.good, "Step done") .. Paint(C.faint, "   ·   next up")) or GATHER_NOW[st.gather], s.name,
    s.capped and GatherCapped(st.training) or (Paint(C.text, s.points .. (s.points == 1 and " point" or " points") .. " to go") .. Paint(C.dim, "   ·   until skill " .. s.to)))

  -- what to gather (for Fishing: the lures you can use)
  local n = min(#s.targets, MAXMATS)
  if n > 0 then
    card.mlabel:SetText(st.gather == "fish" and "Lures" or "What to gather"); card.mlabel:Show(); T.Place(card.mlabel, card, TX, cy, 200)
    cy = cy + 19
  end
  for i = 1, n do
    local row, g = card.rows[i], s.targets[i]
    local col = g.have and (g.best and C.good or C.dim) or (g.diff and T.DIFF[g.diff]) or C.faint
    row.itemID, row.need, row.have = g.id, nil, nil
    row.icon:SetIcon(T.ItemIcon(g.id)); row.icon:SetBorder(T.Mix(C.border, col, 0.5)); row.icon:SetShort(false)
    row.name:SetText((g.diff or g.have) and g.name or Paint(C.faint, g.name))
    row.count:SetText(Paint(col, g.have and ("have " .. T.Commas(g.have)) or g.word))
    row.farm:Hide()
    PlaceRow(row, i, n, cy)
    row:Show()
  end
  cy = cy + RowsHeight(n) + 2

  PlaceRule(card.rule3, card, cy); cy = cy + 8
  card.olabel:SetText("Where to go"); card.olabel:Show(); T.Place(card.olabel, card, TX, cy, 200)
  cy = cy + 18
  for i = 1, MAXOPTS do
    local r, z = card.opts[i], s.zones[i]
    if z then
      local col = z.here and C.good or z.spot and C.info or T.accent
      r.dot:SetColorTexture(col[1], col[2], col[3], 1)
      r.name:SetWidth(130); r.info:SetWidth(TW - 16 - 134)
      r.name:SetText(z.zone)
      r.info:SetText(z.here and Paint(C.good, "you're here") or z.one and Paint(C.warn, "one guide only") or z.spot and Paint(C.info, "your spot")
        or z.text or z.levels and ("levels " .. z.levels[1] .. "-" .. z.levels[2]) or "")
      r.rid, r.guide, r.zone = nil, nil, z
      r.tipTitle, r.tip = z.zone, ZoneTip(z)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy); r:Show()
      cy = cy + 20
    else
      r:Hide(); r.zone = nil
    end
  end
  return Notes(GatherNotes(st, s), cy + 3) + 8
end

local function UpdateTrackButton()
  local on = LS.TrackKey() == LS.prof
  f.btnTrack:SetLabel(on and "Stop following" or "Keep on screen")
  f.btnTrack:SetStyle(not on and "primary" or nil)
  f.btnTrack.tipTitle = on and "Stop following" or "Keep on screen"
  f.btnTrack.tipText = on and "Puts the panel away until you open a profession window."
    or "Keeps this panel up after you close the window, so you can follow it while you gather. Drag it anywhere."
end

local function HideAllBody()
  card:Hide(); tc:Hide(); nx:Hide(); rt:Hide(); cp:Hide(); road:Hide(); bar:Hide()
  f.btnOpen:Hide(); f.btnOpts:Hide(); f.btnTrack:Hide(); f.btnGuide:Hide()
end

-- mode: "full" | "slim" (no other options, when the window would be taller than the screen) | "compact"
local function Layout(st, mode)
  HideAllBody()
  local small = mode == "compact"
  f:SetWidth(small and SMALL or W)
  f.bCog:SetShown(small); f.bPick:SetShown(small)
  f.picon:ClearAllPoints(); f.picon:SetPoint("TOPLEFT", hdr, "TOPLEFT", small and 10 or PAD + 2, -7)
  if small then
    T.Cancel("pulse"); tc.pulsing = false
    cp:Show(); bar:Show()
    return LayoutCompact(st)
  end
  road:Show(); road:Update(st); rt:Show(); LayoutHeader(st)
  local y, left, right = BODY_Y, 0, 0
  local t = not st.complete and NextRank(st) or nil
  local wide = st.unlearned and st.training and not st.gather
  if not wide then card:Show(); left = (st.gather and LayoutGather or LayoutCraft)(st, y) end
  if t then tc:Show(); right = LayoutTraining(st, t, y, wide)
  else
    T.Cancel("pulse"); tc.pulsing = false
    if not st.complete then right = LayoutAfter(st, y) end
  end
  local h = max(st.complete and 176 or CARDH, left, right)
  card:SetHeight(h); tc:SetHeight(h); nx:SetHeight(h)
  y = y + h + 8
  -- the bottom: what the rest costs, and the one thing to press
  rt.cost.text:SetText(CostLine(st)); T.Shrink(rt.cost.text, 13, 10)
  rt.cost:ClearAllPoints(); rt.cost:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 4, -(y + 2)); rt.cost:SetShown(not st.gather)
  local b = st.gather and f.btnTrack or f.btnOpen
  if not st.complete or st.gather then
    b:SetWidth(170); b.label:SetWidth(162); b:ClearAllPoints(); b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD - 2, -y); b:Restyle(); b:Show()
    if not st.gather then f.btnOpts:ClearAllPoints(); f.btnOpts:SetPoint("RIGHT", b, "LEFT", -6, 0); f.btnOpts:Show() end
  end
  return st.complete and not st.gather and y + 8 or y + 28 + 10
end

local function UpdateButtons(st)
  f.btnOpen.train, f.btnOpen.shop, f.btnOpen.window, f.btnOpen.learn = st.capped, nil, nil, nil
  if st.unlearned then
    f.btnOpen.craft, f.btnOpen.shop = nil, true
    f.btnOpen:SetLabel("Shopping list"); f.btnOpen:SetStyle(nil); f.btnOpen:SetOff(false)
    f.btnOpen.tipTitle = "Shopping list"
    f.btnOpen.tipText = "Everything to buy or gather up to your first training, so you can start crafting right after you learn it."
    return
  end
  if st.capped then
    local t = st.training
    f.btnOpen.craft = nil
    f.btnOpen:SetLabel(LS.navTarget and "Stop navigation" or t.trainer and "Go to the trainer" or "Train first")
    f.btnOpen:SetStyle(LS.navTarget and "danger" or (t.status == "ready" and "primary" or nil))
    f.btnOpen:SetOff(not (t.trainer or LS.navTarget))
    f.btnOpen.tipTitle = "Train " .. t.rank .. " first"
    f.btnOpen.tipText = CappedText(t) .. (t.status == "level" and (" It needs character level " .. t.minLevel .. ".") or "")
      .. (t.trainer and (" Click for the way to " .. t.trainer.name .. ", " .. t.trainer.zone .. ".") or "")
    return
  end
  if st.learn and st.learn.trainer then
    f.btnOpen.craft, f.btnOpen.learn = nil, true
    f.btnOpen:SetLabel(LS.navTarget and "Stop navigation" or "Go learn it")
    f.btnOpen:SetStyle(LS.navTarget and "danger" or "primary"); f.btnOpen:SetOff(false)
    f.btnOpen.tipTitle = "Go learn it"
    f.btnOpen.tipText = "Shows the way to " .. LS.LearnFrom(st.learn) .. ", who teaches " .. st.learn.name .. "."
    return
  end
  local win = (LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen
  local can = st.step and st.step.spell and win
  -- with the materials in your bags, the first button crafts the step; otherwise it shows the recipe
  local n = can and not st.complete and st.step.can and st.step.can > 0 and math.min(st.step.can, st.step.craftsLeft or st.step.can) or nil
  f.btnOpen.craft = n and true or nil
  if n then
    f.btnOpen:SetLabel(st.step.enchant and "Enchant" or ("Craft " .. n))
    f.btnOpen:SetStyle("primary")
    f.btnOpen:SetOff(false)
    f.btnOpen.tipTitle = st.step.enchant and "Enchant" or ("Craft " .. n)
    f.btnOpen.tipText = st.step.enchant and ("Casts " .. tostring(st.step.name) .. "; then pick the item to enchant.")
      or ("Crafts " .. n .. " " .. tostring(st.step.name) .. (n < (st.step.craftsLeft or n) and " (all your materials allow)" or " (what this step needs)")
        .. ". Click the recipe on the card to just show it.")
    return
  end
  if not win and not st.complete and LS.CanOpenProfession() then
    f.btnOpen.window = true
    f.btnOpen:SetLabel("Open " .. tostring(st.prof)); f.btnOpen:SetStyle("primary"); f.btnOpen:SetOff(false)
    f.btnOpen.tipTitle = "Open " .. tostring(st.prof)
    f.btnOpen.tipText = "Opens the profession window. With the materials in your bags, this button then crafts the step."
    return
  end
  f.btnOpen:SetLabel("Open recipe")
  f.btnOpen:SetStyle(nil)
  f.btnOpen:SetOff(not can)
  f.btnOpen.tipTitle = "Open recipe"
  if can then
    f.btnOpen.tipText = "Shows " .. tostring(st.step.name) .. " in your profession window."
  elseif not win then
    f.btnOpen.tipText = "Open your profession window first."
  else
    f.btnOpen.tipText = "I can't match this recipe to your window's list yet. It may not be learned (see the Get note on the card)."
  end
end

function LS.Render(st)
  local db = LS.DB()
  T.SetOpacity(db.alpha or 1)
  T.SetAccent(st.accent)
  local acc = T.accent

  -- header
  f.title:SetText(st.prof or "")
  local sub = Paint(C.text, floor(st.skill)) .. Paint(C.dim, " / " .. st.total)
  if st.unlearned then sub = Paint(C.dim, "Not learned yet") end
  f.sub:SetText(sub)
  f.picon:SetIcon(st.icon); f.picon:SetBorder(acc)
  bar.fill:SetColorTexture(acc[1], acc[2], acc[3], 1)
  SetBar(st.skill / st.total)

  if st.gather then UpdateTrackButton() else UpdateButtons(st) end
  -- a step finished in this profession: say so on the card for a few seconds, with a soft sound
  local key = (st.key or "") .. ":" .. tostring(st.stepNo)
  if f.lastKey and f.lastKey ~= key and f.lastProf == st.key and st.stepNo and (f.lastStepNo or 0) < st.stepNo
     and not st.complete and f:IsVisible() then
    f.doneUntil = GetTime() + 4
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE then pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE) end
    if C_Timer and C_Timer.After then C_Timer.After(4.1, function() if f:IsShown() and LS.Refresh then LS.Refresh() end end) end
  end
  f.lastProf, f.lastStepNo = st.key, st.stepNo
  local mode = db.compact and "compact" or "full"
  optRows = 0
  local h = Layout(st, mode)
  local scale = db.scale or 1
  local tall, wide = (UIParent:GetHeight() or 1080) * 0.97, UIParent:GetWidth() or 1920
  -- beside the profession window there may be less room than the guide is wide: then it is drawn a little smaller, and where even that
  -- doesn't do (or the screen is too low), it is the small view
  local room = LS.Mode() == "dock" and not LS.dockTarget and LS.OpenWindowFrame()
  local right = room and room.GetRight and room:GetRight()
  if type(right) ~= "number" then right = nil end
  local fit = 1
  local function Fit()
    fit = 1
    if mode ~= "compact" and right then fit = min(1, (wide - right - (db.dockX or 50) - T.OUT) / ((W + T.OUT + 46) * scale)) end
    if mode ~= "compact" then fit = min(fit, tall / ((h + T.STRIP + T.OUT) * scale)) end
    return fit
  end
  if Fit() < 0.85 and mode == "full" and tall / ((h + T.STRIP + T.OUT) * scale) < 0.85 then optRows = -1; h = Layout(st, mode); Fit() end
  if fit < 0.72 then mode = "compact"; h = Layout(st, mode); Fit() end
  if fit ~= f.fit then f.fit = fit; LS.ApplyPosition() end
  f.layoutMode = mode
  if mode ~= "compact" and st.rank and not st.unlearned then f.sub:SetText(sub .. Paint(C.faint, "   ·   " .. st.rank)) end
  f:SetHeight(h)

  f.bCompact:SetShown(mode ~= "compact")
  f.bExpand:SetShown(mode == "compact")
  -- flash the craft card when the step changes (new recipe to craft)
  if f.lastKey and f.lastKey ~= key and card:IsVisible() and not st.complete then
    local a = st.step and (T.DIFF[st.step.difficulty] or acc) or acc
    T.Tween("flash", 0.8, function(p) card.flash:SetColorTexture(a[1], a[2], a[3], 0.20 * (1 - p)) end,
      function() card.flash:SetColorTexture(1, 1, 1, 0) end)
  end
  f.lastKey = key
end

-- Fade in when the panel appears (a manual fade, so it can never leave the panel stuck invisible).
f:SetScript("OnShow", function()
  f:SetAlpha(0)
  T.Tween("fadein", 0.18, function(p) f:SetAlpha(p) end, function() f:SetAlpha(1) end)
end)

-- Handles for the settings window, tests and tools.
LS.ui = { card = card, training = tc, after = nx, route = rt, road = road, compact = cp, bar = bar, header = hdr, cardHit = card.hit, compactHit = cp.hit }
