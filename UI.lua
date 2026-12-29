-- UI only: draws whatever LS.GetState() returns. Layout is computed top to bottom, so every block grows with its text.
local _, LS = ...
local T = LS.T
local C = T.C
local TS = C_TradeSkillUI
local floor, max, min = math.floor, math.max, math.min

local W, PAD = 304, 10
local CW = W - PAD * 2            -- card width
local TX = 15                     -- text inset inside a card (after the accent bar)
local TW = CW - TX - 10           -- text width inside a card
local MAXMATS, MAXNOTES, ROUTEROWS, MAXOPTS = 5, 7, 3, 4
local BODY_Y = 66

-- Main frame --------------------------------------------------------------------------------------------------
local f = T.Box(UIParent, "LevelSmithFrame")
LS.frame = f
f:SetWidth(W)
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
  local s = db.scale or 1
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
    f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", (db.dockX or 50) / s, -20 / s)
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
hdr:SetHeight(48)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", StartDrag)
hdr:SetScript("OnDragStop", StopDrag)
hdr:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then ToggleCompact() end end)

f.picon = T.Icon(hdr, 28)
f.picon:SetPoint("TOPLEFT", hdr, "TOPLEFT", PAD, -9)
f.title = T.Text(hdr, 15, C.text)
f.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 46, -8)
f.title:SetWidth(154); f.title:SetWordWrap(false)
f.sub = T.Text(hdr, 11, C.dim)
f.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 46, -27)
f.sub:SetWidth(154); f.sub:SetWordWrap(false)

f.bClose = T.IconButton(hdr, 20, "close", "Hide", "Type /ls to choose a profession again.")
f.bClose:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -8, -9)
T.OnClick(f.bClose, function() LS.Hide() end)
f.bCompact = T.IconButton(hdr, 20, "min", "Compact view", "Or right-click the panel.")
f.bCompact:SetPoint("TOPRIGHT", f.bClose, "TOPLEFT", -2, 0)
T.OnClick(f.bCompact, ToggleCompact)
f.bExpand = T.IconButton(hdr, 20, "max", "Full view", "Or right-click the panel.")
f.bExpand:SetPoint("TOPRIGHT", f.bClose, "TOPLEFT", -2, 0)
T.OnClick(f.bExpand, ToggleCompact)
f.bExpand:Hide()
f.bCog = T.IconButton(hdr, 20, "cog", "Settings")
f.bCog:SetPoint("TOPRIGHT", f.bCompact, "TOPLEFT", -2, 0)
T.OnClick(f.bCog, function() if LS.ToggleSettings then LS.ToggleSettings() end end)
f.bPick = T.IconButton(hdr, 20, "grid", "Change profession")
f.bPick:SetPoint("TOPRIGHT", f.bCog, "TOPLEFT", -2, 0)
T.OnClick(f.bPick, function() LS.TogglePicker() end)
f.iconHit = CreateFrame("Button", nil, hdr)
f.iconHit:SetAllPoints(f.picon)
f.iconHit:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", "Change profession") end)
f.iconHit:SetScript("OnLeave", T.HideTip)
f.iconHit:SetScript("OnClick", function() T.Click(); LS.TogglePicker() end)

-- Progress bar: one segment per rank (the gaps sit on the training gates).
local bar = CreateFrame("Frame", nil, f)
bar:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -52)
bar:SetSize(CW, 6)
bar:EnableMouse(true)
bar.bg = bar:CreateTexture(nil, "BACKGROUND"); bar.bg:SetAllPoints()
T.Fill(bar.bg, C.line)
bar.fill = bar:CreateTexture(nil, "ARTWORK")
bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0); bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
bar.fill:SetWidth(1)
bar.gaps = {}
for i, gate in ipairs({ 75, 150, 225 }) do
  local g = bar:CreateTexture(nil, "OVERLAY")
  T.Fill(g, C.bg)
  g:SetSize(2, 6)
  g:SetPoint("TOPLEFT", bar, "TOPLEFT", floor(CW * gate / 300) - 1, 0)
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
  local target = max(0, min(1, frac)) * CW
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
local function NewCard()
  local c = T.Box(f)
  c:SetWidth(CW)
  T.Skin(c, C.panel, C.line, true)
  c.bar = c:CreateTexture(nil, "ARTWORK")
  c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", 1, -1); c.bar:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 1, 1)
  c.bar:SetWidth(3)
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
  h:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -y)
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
  r:SetSize(TW, 20)
  r:EnableMouse(true)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.05); r.hl:Hide()
  r.icon = T.Icon(r, 16); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.name = T.Text(r, 11, C.text); r.name:SetJustifyV("MIDDLE"); r.name:SetWordWrap(false)
  r.name:SetPoint("LEFT", r.icon, "RIGHT", 7, 0); r.name:SetWidth(TW - 23 - 76)
  r.count = T.Text(r, 11, C.text); r.count:SetJustifyH("RIGHT"); r.count:SetJustifyV("MIDDLE")
  r.count:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.count:SetWidth(72)
  r:SetScript("OnEnter", function(self) self.hl:Show(); ShowMatTip(self) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnMouseUp", function(self, button) LS.ErrandClick(button, self.itemID, (self.need or 0) - (self.have or 0)) end)
  r.farm = LS.FarmButton(r); r.farm:SetPoint("RIGHT", r, "RIGHT", -78, 0)
  r:Hide()
  return r
end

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
local card = NewCard()
card.label = T.Text(card, 10, C.faint)
card.chip = T.Chip(card)
card.icon = T.Icon(card, 36)
card.name = T.Text(card, 14, C.text)
card.sub = T.Text(card, 11, C.dim)
card.rule1, card.rule2 = Rule(card), Rule(card)
card.mlabel = T.Text(card, 10, C.faint); card.mlabel:SetText("MATERIALS")
card.price = T.Text(card, 11, C.dim); card.price:SetJustifyH("RIGHT")
card.rows = {}
for i = 1, MAXMATS do card.rows[i] = NewMatRow(card) end
card.more = T.Text(card, 10, C.faint)
card.notes = {}
for i = 1, MAXNOTES do card.notes[i] = T.Text(card, 11, C.dim) end
card.rule3 = Rule(card)
card.olabel = T.Text(card, 10, C.faint); card.olabel:SetText("OTHER OPTIONS")
card.oall = CreateFrame("Button", nil, card)
card.oall:SetSize(96, 14)
card.oall.text = T.Text(card.oall, 10, C.info); card.oall.text:SetJustifyH("RIGHT"); card.oall.text:SetAllPoints()
card.oall:SetScript("OnClick", function() if T.Click then T.Click() end; if LS.ShowMore then LS.ShowMore("next") end end)
card.oall:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_TOP", "More recipes", "Every other recipe that still gives you points, with what each earns or costs. Opens More.") end)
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

-- Training card
local tc = NewCard()
tc.glow = tc:CreateTexture(nil, "OVERLAY"); tc.glow:SetAllPoints(); tc.glow:SetColorTexture(0, 0, 0, 0)
tc.label = T.Text(tc, 10, C.faint)
tc.chip = T.Chip(tc)
tc.title = T.Text(tc, 14, C.text)
tc.desc = T.Text(tc, 11, C.dim)
tc.rule = Rule(tc)
tc.tname = T.Text(tc, 12, C.gold); tc.tname:SetWordWrap(false)
tc.tcount = T.Text(tc, 10, C.faint); tc.tcount:SetJustifyH("RIGHT")
tc.zone = T.Text(tc, 11, C.text)
tc.note = T.Text(tc, 10, C.faint)
tc.after = { T.Text(tc, 11, C.dim), T.Text(tc, 11, C.dim), T.Text(tc, 11, C.dim) }     -- not learned yet: what comes after the trainer
tc.go = T.Button(tc, 136, 24, "Go there", "primary")
tc.nxt = T.Button(tc, 100, 24, "Next trainer")
T.OnAccent(function() tc.go:Restyle() end)

-- hiding the panel ends the pulse and closes the settings popup
f:SetScript("OnHide", function()
  T.Cancel("pulse"); tc.pulsing = false
  if LS.CloseSettings then LS.CloseSettings() end
end)

T.OnClick(tc.go, function()
  if LS.navTarget then LS.NavStop() else LS.GoTrainer() end
end)
T.OnClick(tc.nxt, function()
  local t = LS.state and LS.state.training
  if not t then return end
  if LS.navTarget then LS.NavStop() end
  LS.NextTrainer(t.rank); LS.Refresh()
end)

-- Route timeline
local rt = CreateFrame("Frame", nil, f)
rt:SetWidth(CW)
rt.label = T.Text(rt, 10, C.faint); rt.label:SetText("ROUTE")
rt.count = T.Text(rt, 10, C.faint); rt.count:SetJustifyH("RIGHT")
-- the step count opens the whole route with its costs
rt.all = CreateFrame("Button", nil, rt); rt.all:SetSize(120, 16); rt.all:SetPoint("TOPRIGHT", rt, "TOPRIGHT", 0, 2)
rt.all:SetScript("OnEnter", function(self) T.Color(rt.count, C.text); T.ShowTip(self, "ANCHOR_TOP", "Your route", "Every step ahead, what it costs you and the skill your gold reaches.") end)
rt.all:SetScript("OnLeave", function() T.Color(rt.count, C.info); T.HideTip() end)
rt.all:SetScript("OnClick", function() T.Click(); LS.ToggleRoute() end)
-- whether the route matches this game (LS.RouteCheck): hover for what it means, click for the list in chat
rt.check = CreateFrame("Button", nil, rt)
rt.check:SetHeight(14)
rt.check.text = T.Text(rt.check, 10, C.faint); rt.check.text:SetWordWrap(false)
rt.check.text:SetPoint("LEFT", rt.check, "LEFT", 0, 0)
rt.check:SetScript("OnEnter", function(self) T.ShowTip(self, "ANCHOR_RIGHT", "Route check", self.tip) end)
rt.check:SetScript("OnLeave", function() T.HideTip() end)
rt.check:SetScript("OnClick", function() if SlashCmdList and SlashCmdList.LEVELSMITH then SlashCmdList.LEVELSMITH("check") end end)
rt.line = rt:CreateTexture(nil, "BACKGROUND"); T.Fill(rt.line, C.line); rt.line:SetWidth(1)
rt.rows = {}
for i = 1, ROUTEROWS do
  local r = CreateFrame("Button", nil, rt)
  r:SetSize(CW, 22)
  r:RegisterForClicks("LeftButtonUp")
  r:RegisterForDrag("LeftButton")
  r:SetScript("OnDragStart", StartDrag)
  r:SetScript("OnDragStop", StopDrag)
  r:SetScript("OnMouseUp", RightClickCompact)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0)
  r.over = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.over:SetAllPoints(); r.over:SetColorTexture(1, 1, 1, 0)
  r.flash = r:CreateTexture(nil, "OVERLAY"); r.flash:SetAllPoints(); r.flash:SetColorTexture(1, 1, 1, 0)
  r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetColorTexture(1, 1, 1, 1)
  r.dot:SetPoint("LEFT", r, "LEFT", 9, 0)
  r.range = T.Text(r, 11, C.dim); r.range:SetJustifyV("MIDDLE"); r.range:SetWordWrap(false)
  r.range:SetPoint("LEFT", r, "LEFT", 24, 0); r.range:SetWidth(54)
  r.name = T.Text(r, 11, C.text); r.name:SetJustifyV("MIDDLE"); r.name:SetWordWrap(false)
  r.name:SetPoint("LEFT", r, "LEFT", 80, 0)
  r.tag = T.Text(r, 9, C.info); r.tag:SetJustifyH("RIGHT"); r.tag:SetJustifyV("MIDDLE")
  r.tag:SetPoint("RIGHT", r, "RIGHT", -6, 0); r.tag:SetWidth(40)
  r:SetScript("OnEnter", function(self)
    self.over:SetColorTexture(1, 1, 1, 0.06)
    T.ShowTip(self, "ANCHOR_RIGHT", self.recipeName or "Recipe", self.tip)
  end)
  r:SetScript("OnLeave", function(self) self.over:SetColorTexture(1, 1, 1, 0); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    if LS.IsGather() then return end
    T.Click()
    OpenFrom(self, self.spell, self.recipeName)
  end)
  rt.rows[i] = r
end

f.btnOpen = T.Button(f, floor((CW - 12) / 3), 26, "Open recipe")
f.btnOpts = T.Button(f, floor((CW - 12) / 3), 26, "More")
f.btnShop = T.Button(f, floor((CW - 12) / 3), 26, "Shopping list")
f.btnOpts.tipTitle = "More"
f.btnOpts.tipText = "Next: other recipes, farming and what to sell. Shopping: everything to buy. The menu beside it has every other page."
T.OnClick(f.btnOpts, function() if LS.ToggleMore then LS.ToggleMore() end end)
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
T.OnClick(f.btnShop, function() if LS.ToggleShop then LS.ToggleShop() end end)

-- Gathering professions: one button that keeps the panel up (or stops) in place of Open recipe and More
f.btnTrack = T.Button(f, CW, 26, "Keep on screen", "primary")
T.OnClick(f.btnTrack, function()
  if LS.TrackKey() == LS.prof then LS.Track(nil) else LS.Track(LS.prof) end
end)
T.OnAccent(function() f.btnTrack:Restyle() end)

-- Compact view
local cp = CreateFrame("Frame", nil, f)
cp:SetWidth(CW)
cp.icon = T.Icon(cp, 22)
cp.name = T.Text(cp, 13, C.text); cp.name:SetWordWrap(false)
cp.left = T.Text(cp, 11, C.dim); cp.left:SetJustifyH("RIGHT")
cp.mats = T.Text(cp, 10, C.dim)
cp.train = T.Text(cp, 11, C.text); cp.train:SetWordWrap(false)
cp.go = T.Button(cp, 64, 20, "Go there", "primary")
T.OnClick(cp.go, function() if LS.navTarget then LS.NavStop() else LS.GoTrainer() end end)
cp.hit = NewHit(cp)
cp.hit:SetScript("OnClick", function(self)
  T.Click()
  local st = LS.state
  if st and st.step and not st.complete then OpenFrom(self, st.step.spell, st.step.name) end
end)
T.OnAccent(function() cp.go:Restyle() end)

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

-- returns the card height
local function LayoutCraft(st, y)
  card:ClearAllPoints(); card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  local acc = T.accent
  local cy = 10

  if st.complete then
    card.bar:SetColorTexture(C.good[1], C.good[2], C.good[3], 1)
    card.label:SetText("DONE"); T.Place(card.label, card, TX, cy, 140)
    card.chip:Set("COMPLETE", C.good); card.chip:ClearAllPoints(); card.chip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8); card.chip:Show()
    card.chip.diff = nil
    cy = cy + 18
    card.icon:ClearAllPoints(); card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy); card.icon:SetIcon(st.icon); card.icon:SetBorder(C.good); card.icon:Show()
    card.name:SetText("Route complete")
    local nh = T.Place(card.name, card, TX + 45, cy + 1, TW - 45)
    card.sub:SetText((st.prof or "This profession") .. " is maxed at " .. st.total .. ".")
    local sh = T.Place(card.sub, card, TX + 45, cy + 1 + nh + 2, TW - 45)
    cy = cy + max(36, nh + sh + 3) + 12
    card.rule1:Hide(); card.rule2:Hide(); card.mlabel:Hide(); card.price:Hide(); card.more:Hide(); card.hit:Hide()
    for _, r in ipairs(card.rows) do r:Hide() end
    local move = LS.MoveNote(st)
    for i, n in ipairs(card.notes) do
      n:SetText(i == 1 and move and (Paint(C.gold, "Better now") .. "   " .. Paint(C.text, move)) or ""); n:SetShown(i == 1 and move ~= nil)
      if i == 1 then cy = cy + T.Place(n, card, TX, cy, TW) + (move and 8 or 0) end
    end
    HideOptions()
    card:SetBackdropBorderColor(C.good[1], C.good[2], C.good[3], 0.6)
    card:SetHeight(cy)
    return cy
  end

  local s = st.step
  if st.capped then
    local t = st.training
    card.bar:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
    card:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], 1)
    local done = f.doneUntil and GetTime() < f.doneUntil
    card.label:SetText(done and (Paint(C.good, "STEP DONE") .. Paint(C.faint, "   ·   now train")) or "TRAIN FIRST")
    T.Place(card.label, card, TX, cy, 170)
    card.chip:Set("SKILL CAP", C.gold); card.chip.diff = nil
    card.chip:ClearAllPoints(); card.chip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8); card.chip:Show()
    cy = cy + 18
    card.icon:ClearAllPoints(); card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy)
    card.icon:SetIcon(st.icon); card.icon:SetBorder(C.gold); card.icon:Show()
    card.name:SetText(t.rank .. " " .. (st.prof or "")); card.name:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    local nh = T.Place(card.name, card, TX + 45, cy + 1, TW - 45)
    card.sub:SetText(CappedText(t))
    local sh = T.Place(card.sub, card, TX + 45, cy + 1 + nh + 3, TW - 45)
    cy = cy + max(36, nh + sh + 4) + 10
    card.rule1:Hide(); card.mlabel:Hide(); card.price:Hide(); card.more:Hide(); card.hit:Hide()
    for _, r in ipairs(card.rows) do r:Hide() end
    HideOptions()
    PlaceRule(card.rule2, card, cy); cy = cy + 9
    for i, n in ipairs(card.notes) do
      if i == 1 then
        n:SetText(Paint(C.info, "Then") .. "   " .. Paint(C.text, "Craft " .. s.craftsLeft .. " " .. s.name) .. " until skill " .. s.to .. ".")
        n:Show(); cy = cy + T.Place(n, card, TX, cy, TW) + 5
      elseif i == 3 and LS.MoveNote(st) then
        n:SetText(Paint(C.gold, "Better now") .. "   " .. Paint(C.text, LS.MoveNote(st)))
        n:Show(); cy = cy + T.Place(n, card, TX, cy, TW) + 5
      else
        n:SetText(""); n:Hide()
      end
    end
    cy = cy + 5
    card:SetHeight(cy)
    return cy
  end

  local D = T.DIFF[s.difficulty] or T.DIFF.medium
  card.bar:SetColorTexture(D[1], D[2], D[3], 1)
  card:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], 1)

  if not st.learn and f.doneUntil and GetTime() < f.doneUntil then
    card.label:SetText(Paint(C.good, "STEP DONE") .. Paint(C.faint, "   ·   next up"))
  else
    card.label:SetText(st.peek and "OPEN YOUR WINDOW FIRST" or st.learn and "LEARN THIS FIRST" or s.estimated and "CRAFT NOW  " .. Paint(C.faint, "(colour estimated)") or "CRAFT NOW")
  end
  T.Place(card.label, card, TX, cy, 170)
  if st.learn then card.chip:Set("NOT LEARNED", C.gold); card.chip.diff = nil
  else card.chip:Set(D.name:upper(), D); card.chip.diff = D end
  card.chip:ClearAllPoints(); card.chip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8); card.chip:Show()
  cy = cy + 18

  card.icon:ClearAllPoints(); card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy)
  card.icon:SetIcon(s.icon or (s.makes and T.ItemIcon(s.makes)) or st.icon); card.icon:SetBorder(D); card.icon:Show()
  card.name:SetText(s.name); card.name:SetTextColor(D[1], D[2], D[3], 1)
  local nh = T.Place(card.name, card, TX + 45, cy + 1, TW - 45)
  local sub = st.learn and (Paint(C.text, "Then craft " .. s.craftsLeft) .. Paint(C.dim, "   ·   until skill " .. s.to))
    or Paint(C.text, s.craftsLeft .. (s.craftsLeft == 1 and " craft" or " crafts") .. " left") .. Paint(C.dim, "   ·   until skill " .. s.to)
  card.sub:SetText(sub)
  local sh = T.Place(card.sub, card, TX + 45, cy + 1 + nh + 3, TW - 45)
  -- the icon and name together are one click target: it shows this recipe in the profession window
  card.hit:ClearAllPoints()
  card.hit:SetPoint("TOPLEFT", card, "TOPLEFT", TX - 4, -(cy - 3))
  card.hit:SetSize(TW + 4, max(36, nh + sh + 4) + 6)
  card.hit.tipTitle = s.name
  card.hit.tipText = s.spell and ("Click to show this recipe in your profession window." .. (s.learned and "" or " You haven't learned it yet."))
    or "Open your profession window so I can match this recipe by name."
  card.hit:Show()
  cy = cy + max(36, nh + sh + 4) + 10

  PlaceRule(card.rule1, card, cy); cy = cy + 9

  -- materials
  card.mlabel:SetText("MATERIALS"); card.mlabel:Show(); T.Place(card.mlabel, card, TX, cy, 100)
  local missingCount = 0
  for _, m in ipairs(s.mats) do if m.missing > 0 then missingCount = missingCount + 1 end end
  card.price:SetWidth(TW - 90)
  card.price:ClearAllPoints(); card.price:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -(cy - 1))
  if #s.mats == 0 then card.price:SetText("")
  elseif missingCount == 0 then card.price:SetText(Paint(C.good, "All in bags"))
  elseif s.gold then card.price:SetText(Paint(C.dim, "to buy  ") .. T.Money(s.gold))
  else card.price:SetText(Paint(C.dim, missingCount .. (missingCount == 1 and " item" or " items") .. " to get")) end
  card.price:Show()
  cy = cy + 16

  local shown = min(#s.mats, MAXMATS)
  for i = 1, MAXMATS do
    local row, m = card.rows[i], s.mats[i]
    if m and i <= shown then
      row.itemID, row.need, row.have = m.id, m.need, m.have
      row:ClearAllPoints(); row:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy)
      row.icon:SetIcon(T.ItemIcon(m.id))
      row.name:SetText(m.name)
      local cc = CountColor(m)
      row.icon:SetBorder(m.have >= m.need and C.border or T.Mix(C.border, cc, 0.5))
      row.count:SetText(Paint(cc, T.Commas(m.have)) .. Paint(C.faint, " / ") .. Paint(C.text, T.Commas(m.need)))
      row.name:SetWidth(TW - 23 - 76 - (row.farm.Show_(m.have < m.need) and 50 or 0))
      row:Show()
      cy = cy + 21
    else
      row:Hide()
    end
  end
  if #s.mats > shown then
    card.more:SetText("+ " .. (#s.mats - shown) .. " more in the shopping list")
    cy = cy + 1 + T.Place(card.more, card, TX, cy, TW) + 3
    card.more:Show()
  else
    card.more:SetText(""); card.more:Hide()
  end
  cy = cy + 3

  -- other recipes that give points (only while the profession window is open: that's when the game says what gives points)
  local opts = s.options
  if opts and #opts > 0 and optRows >= 0 then
    PlaceRule(card.rule3, card, cy); cy = cy + 9
    card.olabel:SetText("OTHER OPTIONS"); card.olabel:Show(); T.Place(card.olabel, card, TX, cy, 140)
    card.oall.text:SetText(#opts .. (#opts == 1 and " more recipe" or " more recipes") .. "  ›")
    card.oall:ClearAllPoints(); card.oall:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -(cy - 2)); card.oall:Show()
    cy = cy + 15
    for i = 1, MAXOPTS do
      local r, c = card.opts[i], (i <= optRows) and opts[i] or nil
      if c then
        local o = c.o
        local DC = T.DIFF[(c.kind == "sure" and "optimal") or (c.kind == "likely" and "medium") or "easy"] or T.DIFF.medium
        r.dot:SetColorTexture(DC[1], DC[2], DC[3], 1)
        local best = o.id == s.bestOption
        r.name:SetText((c.upgrade and Paint(C.good, "+ ") or "") .. (best and Paint(T.accent, o.name) or o.name))
        local tail = c.free and ("make " .. o.can) or (c.buy and T.Money(c.buy)) or "no price yet"
        r.info:SetText(Paint(DC, OPTWORD[c.kind] or "") .. Paint(C.dim, " · " .. tail))
        r.name:SetWidth(TW - 16 - 112); r.info:SetWidth(110)
        r.zone, r.rid, r.guide = nil, o.id, (o.id == s.guideSpell) or nil
        r.tipTitle = o.name
        local money = ""
        if o.net then
          money = o.net <= 0 and (" At today's prices it sells for about " .. T.Money(-o.net) .. " more than its materials.")
            or (" At today's prices its materials cost about " .. T.Money(o.net) .. " more than it sells for.")
        end
        r.tip = (best and "What next's pick for your next point. " or "") .. (c.why or c.tag or "") .. money
          .. (c.upgrade and (" It's also gear for you (+): " .. c.upgrade) or "")
          .. (r.guide and " It's the guide's recipe: click to go back to it." or " Click to craft this instead (the card shows its materials).")
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy); r:Show()
        cy = cy + 19
      else
        r:Hide(); r.rid, r.guide = nil, nil
      end
    end
    cy = cy + 3
  else
    HideOptions()
  end

  -- notes
  local notes = BuildNotes(st, s)
  if #notes > 0 then
    PlaceRule(card.rule2, card, cy); cy = cy + 9
  else
    card.rule2:Hide()
  end
  for i = 1, MAXNOTES do
    local n = card.notes[i]
    if notes[i] then
      n:SetText(notes[i]); n:Show()
      cy = cy + T.Place(n, card, TX, cy, TW) + 5
    else
      n:SetText(""); n:Hide()
    end
  end
  cy = cy + 5
  card:SetHeight(cy)
  return cy
end

local function TrainingColor(t)
  if t.status == "ready" then return C.good end
  if t.status == "level" then return C.bad end
  return C.info
end

local function TrainingChipText(t)
  if t.status == "ready" then return "READY NOW" end
  if t.status == "level" then return "NEEDS LEVEL " .. t.minLevel end
  return "AT SKILL " .. t.minSkill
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

-- Not learned yet: this is the only card, so it also says what comes after the trainer.
local function AfterNotes(st)
  local s, out = st.step, {}
  if not st.unlearned or st.gather or not s then return out end
  out[1] = Paint(C.info, "Then") .. "   " .. Paint(C.text, "Craft " .. s.craftsLeft .. " " .. s.name) .. " until skill " .. s.to .. "."
  if #s.mats > 0 then
    local list = {}
    for _, m in ipairs(s.mats) do list[#list + 1] = T.Commas(m.need) .. " " .. m.name .. (m.missing == 0 and Paint(C.good, " (have)") or "") end
    out[#out + 1] = Paint(C.info, "Bring") .. "   " .. Paint(C.text, table.concat(list, ", ")) .. "."
  end
  local move = LS.MoveNote(st)
  if move then out[#out + 1] = Paint(C.gold, "Better now") .. "   " .. Paint(C.text, move) end
  return out
end

local function LayoutTraining(st, y)
  local t = st.training
  local col = TrainingColor(t)
  tc:ClearAllPoints(); tc:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  tc.bar:SetColorTexture(col[1], col[2], col[3], 1)
  local cy = 10
  tc.label:SetText(st.unlearned and "START HERE" or "TRAINING"); T.Place(tc.label, tc, TX, cy, 120)
  tc.chip:Set(TrainingChipText(t), col)
  tc.chip:ClearAllPoints(); tc.chip:SetPoint("TOPRIGHT", tc, "TOPRIGHT", -10, -8)
  cy = cy + 17
  tc.title:SetText(t.rank .. " " .. (LS.PROFNAME or ""))
  cy = cy + T.Place(tc.title, tc, TX, cy, TW) + 3
  tc.desc:SetText(TrainingDesc(t))
  cy = cy + T.Place(tc.desc, tc, TX, cy, TW) + 9

  local tr = t.trainer
  if tr then
    PlaceRule(tc.rule, tc, cy); cy = cy + 9
    tc.tname:SetText(tr.name)
    tc.tname:ClearAllPoints(); tc.tname:SetPoint("TOPLEFT", tc, "TOPLEFT", TX, -cy)
    tc.tname:SetWidth(TW - (t.count > 1 and 46 or 0))
    tc.tcount:SetText(t.count > 1 and (t.pick .. " of " .. t.count) or "")
    tc.tcount:ClearAllPoints(); tc.tcount:SetPoint("TOPRIGHT", tc, "TOPRIGHT", -10, -(cy + 2)); tc.tcount:SetWidth(44)
    cy = cy + 17
    tc.zone:SetText(tr.zone)
    cy = cy + T.Place(tc.zone, tc, TX, cy, TW) + 2
    if tr.note then
      tc.note:SetText(tr.note); cy = cy + T.Place(tc.note, tc, TX, cy, TW) + 2
    else
      tc.note:SetText("")
    end
    tc.rule:Show(); tc.tname:Show(); tc.zone:Show(); tc.note:SetShown(tr.note ~= nil)
    tc.tcount:SetShown(t.count > 1)
    cy = cy + 8
    tc.go:ClearAllPoints(); tc.go:SetPoint("TOPLEFT", tc, "TOPLEFT", TX, -cy)
    tc.go:SetLabel(LS.navTarget and "Stop navigation" or "Go there")
    tc.go:SetStyle(LS.navTarget and "danger" or "primary")
    tc.go:Show()
    tc.nxt:ClearAllPoints(); tc.nxt:SetPoint("LEFT", tc.go, "RIGHT", 6, 0)
    tc.nxt:SetShown(t.count > 1)
    cy = cy + 24 + 12
  else
    tc.tname:Hide(); tc.tcount:Hide(); tc.note:Hide(); tc.go:Hide(); tc.nxt:Hide()
    PlaceRule(tc.rule, tc, cy); cy = cy + 9
    tc.zone:SetText("No trainer data for your faction.")
    tc.zone:Show()
    cy = cy + T.Place(tc.zone, tc, TX, cy, TW) + 12
  end
  local after = AfterNotes(st)
  if #after > 0 then cy = cy - 4 end
  for i, n in ipairs(tc.after) do
    n:SetText(after[i] or ""); n:SetShown(after[i] ~= nil)
    if after[i] then cy = cy + T.Place(n, tc, TX, cy, TW) + 5 end
  end
  if #after > 0 then cy = cy + 5 end
  tc:SetHeight(cy)

  -- when it becomes time to train: three gentle pulses, then a still glow. Never an endless animation: that redrew the panel
  -- every frame for as long as training was due, which a handheld (the AYN Thor) feels as heat
  if t.status == "ready" then
    if not tc.pulsing then
      tc.pulsing = true
      T.Tween("pulse", 5.4, function(p)
        if not tc:IsVisible() then return end
        local a = 0.03 + 0.07 * (0.5 - 0.5 * math.cos(p * 3 * 2 * math.pi))
        tc.glow:SetColorTexture(C.good[1], C.good[2], C.good[3], a)
      end, function() tc.glow:SetColorTexture(C.good[1], C.good[2], C.good[3], 0.06) end)
    end
  else
    T.Cancel("pulse"); tc.pulsing = false
    tc.glow:SetColorTexture(0, 0, 0, 0)
  end
  return cy
end

local function LayoutRoute(st, y)
  rt:ClearAllPoints(); rt:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  rt.label:ClearAllPoints(); rt.label:SetPoint("TOPLEFT", rt, "TOPLEFT", 2, 0)
  rt.count:SetText(st.stepNo and ("Step " .. st.stepNo .. " of " .. st.stepTotal .. (st.gather and "" or "  ›")) or "")
  T.Color(rt.count, st.gather and C.faint or C.info); rt.all:SetShown(not st.gather)
  rt.count:ClearAllPoints(); rt.count:SetPoint("TOPRIGHT", rt, "TOPRIGHT", -2, 0); rt.count:SetWidth(120)
  local ck = st.check
  if ck then
    local txt, tip
    if ck.grey > 0 then
      txt = T.Paint(C.warn, ck.grey .. (ck.grey == 1 and " step differs" or " steps differ"))
      tip = ck.grey .. " step" .. (ck.grey == 1 and "" or "s") .. " of this route go grey earlier in your game than the guide expects. "
        .. "The craft card follows your game there. Click for the list (send it in and the route gets fixed)."
    elseif (ck.greyKnown or 0) == 0 then
      txt = T.Paint(C.dim, "recipes found in your game")
      tip = "Every recipe this route uses is in your game's recipe list. Your game doesn't say where recipes go grey, so that part "
        .. "can't be checked ahead: the craft card warns you the moment a recipe actually turns grey, and names what to make instead."
        .. " Click for details."
    else
      txt = T.Paint(C.good, "matches your game")
      tip = "Every step of this route was checked against your game's own recipe list: none goes grey before it ends."
        .. (ck.missing > 0 and (" " .. ck.missing .. " recipe" .. (ck.missing == 1 and " isn't" or "s aren't") .. " in your list yet, which is normal before you learn them.") or "")
        .. " Click for details."
    end
    rt.check.text:SetText(txt); rt.check.tip = tip
    rt.check:ClearAllPoints(); rt.check:SetPoint("TOPLEFT", rt, "TOPLEFT", 52, 1)
    rt.check:SetWidth(CW - 52 - 124); rt.check.text:SetWidth(CW - 52 - 124); rt.check.text:SetJustifyH("LEFT")
    rt.check:Show()
  else
    rt.check:Hide()
  end
  local ry = 16
  local first, last
  local D = st.step and (T.DIFF[st.step.difficulty] or T.DIFF.medium) or { T.accent[1], T.accent[2], T.accent[3] }
  for i = 1, ROUTEROWS do
    local r, e = rt.rows[i], st.ladder[i]
    if e then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", rt, "TOPLEFT", 0, -ry)
      r.spell, r.recipeName = e.spell, e.name
      r.tip = e.tip or "Skill " .. e.from .. " to " .. e.to .. ". "
        .. (e.spell and "Click to show this recipe in your profession window." or "Open your profession window so I can match this recipe by name.")
      r.range:SetText(e.range)
      r.name:SetText(e.name)
      local tagW = (e.train or e.learn) and 40 or 0
      r.name:SetWidth(CW - 80 - 6 - tagW)
      r.tag:SetText(e.learn and "LEARN" or e.train and "TRAIN" or "")
      r.dot:ClearAllPoints()
      if e.status == "done" then
        r.dot:SetSize(5, 5); r.dot:SetPoint("LEFT", r, "LEFT", 9, 0); r.dot:SetRotation(math.pi / 4)
        r.dot:SetColorTexture(C.faint[1], C.faint[2], C.faint[3], 1)
        T.Color(r.range, C.faint); T.Color(r.name, C.faint)
        r.hl:SetColorTexture(1, 1, 1, 0)
      elseif e.status == "now" then
        r.dot:SetSize(8, 8); r.dot:SetPoint("LEFT", r, "LEFT", 7.5, 0); r.dot:SetRotation(math.pi / 4)
        r.dot:SetColorTexture(D[1], D[2], D[3], 1)
        T.Color(r.range, C.text); T.Color(r.name, C.text)
        r.hl:SetColorTexture(D[1], D[2], D[3], 0.10)
      else
        r.dot:SetSize(5, 5); r.dot:SetPoint("LEFT", r, "LEFT", 9, 0); r.dot:SetRotation(math.pi / 4)
        r.dot:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
        T.Color(r.range, C.dim); T.Color(r.name, C.dim)
        r.hl:SetColorTexture(1, 1, 1, 0)
      end
      r:Show()
      first = first or ry; last = ry
      ry = ry + 22
    else
      r:Hide()
    end
  end
  if first then
    rt.line:ClearAllPoints()
    rt.line:SetPoint("TOPLEFT", rt, "TOPLEFT", 11, -(first + 11))
    rt.line:SetHeight(max(1, last - first))
    rt.line:Show()
  else
    rt.line:Hide()
  end
  rt:SetHeight(ry)
  return ry
end

-- the compact view's training line; returns the height after it
local function CompactTraining(st, cy)
  local t = st.training
  if t then
    local col = TrainingColor(t)
    local word = t.status == "ready" and "ready" or (t.status == "level" and ("level " .. t.minLevel) or ("skill " .. t.minSkill))
    cp.train:SetText(Paint(col, "Train ") .. t.rank .. Paint(C.dim, "  ·  " .. word))
    cp.train:ClearAllPoints(); cp.train:SetPoint("TOPLEFT", cp, "TOPLEFT", 0, -(cy + 3)); cp.train:SetWidth(CW - 70)
    cp.train:Show()
    cp.go:ClearAllPoints(); cp.go:SetPoint("TOPRIGHT", cp, "TOPRIGHT", 0, -cy)
    cp.go:SetLabel(LS.navTarget and "Stop" or "Go there")
    cp.go:SetStyle(LS.navTarget and "danger" or "primary")
    cp.go:SetShown(t.trainer ~= nil)
    cy = cy + 24
  else
    cp.train:Hide(); cp.go:Hide()
  end
  return cy
end

local function LayoutCompact(st, y)
  local cy = y
  cp:ClearAllPoints(); cp:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  if st.complete then
    cp.icon:ClearAllPoints(); cp.icon:SetPoint("TOPLEFT", cp, "TOPLEFT", 0, 0); cp.icon:SetIcon(st.icon); cp.icon:SetBorder(C.good)
    cp.name:SetText("Route complete"); cp.name:SetTextColor(C.good[1], C.good[2], C.good[3], 1)
    cp.name:ClearAllPoints(); cp.name:SetPoint("TOPLEFT", cp, "TOPLEFT", 30, -3); cp.name:SetWidth(CW - 30)
    cp.left:SetText(""); cp.mats:SetText("")
    cp.hit:Hide()
  elseif st.capped or st.unlearned then
    cp.icon:ClearAllPoints(); cp.icon:SetPoint("TOPLEFT", cp, "TOPLEFT", 0, 0); cp.icon:SetIcon(st.icon); cp.icon:SetBorder(C.gold)
    cp.name:SetText(st.unlearned and "Learn it first" or "Train first"); cp.name:SetTextColor(C.gold[1], C.gold[2], C.gold[3], 1)
    cp.name:ClearAllPoints(); cp.name:SetPoint("TOPLEFT", cp, "TOPLEFT", 30, -3); cp.name:SetWidth(CW - 30)
    cp.left:SetText(""); cp.mats:SetText(CappedText(st.training))
    cp.hit:Hide()
  else
    local s = st.step
    local D = T.DIFF[s.difficulty] or T.DIFF.medium
    cp.icon:ClearAllPoints(); cp.icon:SetPoint("TOPLEFT", cp, "TOPLEFT", 0, 0)
    cp.icon:SetIcon(s.icon or (s.makes and T.ItemIcon(s.makes)) or st.icon); cp.icon:SetBorder(D)
    cp.name:SetText(s.name); cp.name:SetTextColor(D[1], D[2], D[3], 1)
    cp.name:ClearAllPoints(); cp.name:SetPoint("TOPLEFT", cp, "TOPLEFT", 30, -3); cp.name:SetWidth(CW - 30 - 62)
    cp.left:SetText(s.craftsLeft .. " left")
    cp.left:ClearAllPoints(); cp.left:SetPoint("TOPRIGHT", cp, "TOPRIGHT", 0, -4); cp.left:SetWidth(60)
    cp.hit:ClearAllPoints(); cp.hit:SetPoint("TOPLEFT", cp, "TOPLEFT", -2, 2); cp.hit:SetSize(CW - 62, 26)
    cp.hit.tipTitle = s.name
    cp.hit.tipText = s.spell and ("Click to show this recipe in your profession window." .. (s.learned and "" or " You haven't learned it yet."))
      or "Open your profession window so I can match this recipe by name."
    cp.hit:Show()
    local parts = {}
    for _, m in ipairs(s.mats) do
      if m.missing > 0 then parts[#parts + 1] = T.Commas(m.missing) .. " " .. m.name end
    end
    cp.mats:SetText(st.learn and Paint(C.gold, "Learn this recipe first: ") .. LS.LearnFrom(st.learn) or #parts > 0 and ("Need " .. table.concat(parts, ", ")) or Paint(C.good, "Materials in bags"))
  end
  cy = 26
  cy = cy + T.Place(cp.mats, cp, 0, cy, CW) + 8
  cy = CompactTraining(st, cy)
  cp:SetHeight(cy)
  return cy
end

-- Gathering card: what to gather now (in the game's own difficulty colours), where, and what helps. Same card, other rows.
local GATHER_NOW = { mine = "MINE NOW", pick = "PICK NOW", skin = "SKIN NOW", fish = "FISH NOW" }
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
  local cy = 10
  card:ClearAllPoints(); card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  card.bar:SetColorTexture(D[1], D[2], D[3], 1)
  card:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], 1)
  card.hit:Hide(); card.price:Hide(); card.more:Hide(); card.oall:Hide()
  local done = f.doneUntil and GetTime() < f.doneUntil
  card.label:SetText(st.unlearned and "START HERE" or s.capped and "TRAIN FIRST"
    or done and (Paint(C.good, "STEP DONE") .. Paint(C.faint, "   ·   next up")) or GATHER_NOW[st.gather])
  T.Place(card.label, card, TX, cy, 170)
  card.chip.diff = (s.chip and not s.capped) and { title = D.name .. " at your skill", hint = GATHER_HINT[s.difficulty] } or nil
  if s.capped then card.chip:Set("SKILL CAP", C.gold) elseif s.chip then card.chip:Set(D.name:upper(), D) end
  card.chip:ClearAllPoints(); card.chip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8)
  card.chip:SetShown((s.capped or s.chip) and true or false)
  cy = cy + 18

  local first = s.chip and s.targets[1]
  card.icon:ClearAllPoints(); card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy)
  card.icon:SetIcon(first and T.ItemIcon(first.id) or st.icon); card.icon:SetBorder(D); card.icon:Show()
  card.name:SetText(s.name); card.name:SetTextColor(D[1], D[2], D[3], 1)
  local nh = T.Place(card.name, card, TX + 45, cy + 1, TW - 45)
  card.sub:SetText(s.capped and GatherCapped(st.training)
    or (Paint(C.text, s.points .. (s.points == 1 and " point" or " points") .. " to go") .. Paint(C.dim, "   ·   until skill " .. s.to)))
  local sh = T.Place(card.sub, card, TX + 45, cy + 1 + nh + 3, TW - 45)
  cy = cy + max(36, nh + sh + 4) + 10

  -- what to gather (for Fishing: the lures you can use)
  if #s.targets > 0 then
    PlaceRule(card.rule1, card, cy); cy = cy + 9
    card.mlabel:SetText(st.gather == "fish" and "LURES" or "WHAT TO GATHER"); card.mlabel:Show(); T.Place(card.mlabel, card, TX, cy, 160)
    cy = cy + 16
  else
    card.rule1:Hide(); card.mlabel:Hide()
  end
  for i = 1, MAXMATS do
    local row, g = card.rows[i], s.targets[i]
    if g then
      local col = g.have and (g.best and C.good or C.dim) or (g.diff and T.DIFF[g.diff]) or C.faint
      row.itemID, row.need, row.have = g.id, nil, nil
      row:ClearAllPoints(); row:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy)
      row.icon:SetIcon(T.ItemIcon(g.id)); row.icon:SetBorder(T.Mix(C.border, col, 0.5))
      row.name:SetText((g.diff or g.have) and g.name or Paint(C.faint, g.name))
      row.count:SetText(Paint(col, g.have and ("have " .. T.Commas(g.have)) or g.word))
      row:Show()
      cy = cy + 21
    else
      row:Hide()
    end
  end
  if #s.targets > 0 then cy = cy + 3 end

  PlaceRule(card.rule3, card, cy); cy = cy + 9
  card.olabel:SetText("WHERE TO GO"); card.olabel:Show(); T.Place(card.olabel, card, TX, cy, 160)
  cy = cy + 15
  for i = 1, MAXOPTS do
    local r, z = card.opts[i], s.zones[i]
    if z then
      local col = z.here and C.good or z.spot and C.info or T.accent
      r.dot:SetColorTexture(col[1], col[2], col[3], 1)
      r.name:SetWidth(110); r.info:SetWidth(TW - 16 - 114)
      r.name:SetText(z.zone)
      r.info:SetText(z.here and Paint(C.good, "you're here") or z.one and Paint(C.warn, "one guide only") or z.spot and Paint(C.info, "your spot")
        or z.text or z.levels and ("levels " .. z.levels[1] .. "-" .. z.levels[2]) or "")
      r.rid, r.guide, r.zone = nil, nil, z
      r.tipTitle, r.tip = z.zone, ZoneTip(z)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", card, "TOPLEFT", TX, -cy); r:Show()
      cy = cy + 19
    else
      r:Hide(); r.zone = nil
    end
  end
  cy = cy + 3

  local notes = GatherNotes(st, s)
  if #notes > 0 then PlaceRule(card.rule2, card, cy); cy = cy + 9 else card.rule2:Hide() end
  for i = 1, MAXNOTES do
    local n = card.notes[i]
    if notes[i] then n:SetText(notes[i]); n:Show(); cy = cy + T.Place(n, card, TX, cy, TW) + 5
    else n:SetText(""); n:Hide() end
  end
  cy = cy + 5
  card:SetHeight(cy)
  return cy
end

local function LayoutGatherCompact(st, y)
  if st.complete then return LayoutCompact(st, y) end
  local s = st.step
  local D = GatherColor(s)
  cp:ClearAllPoints(); cp:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  cp.hit:Hide()
  local first = s.chip and s.targets[1]
  cp.icon:ClearAllPoints(); cp.icon:SetPoint("TOPLEFT", cp, "TOPLEFT", 0, 0)
  cp.icon:SetIcon(first and T.ItemIcon(first.id) or st.icon); cp.icon:SetBorder(D)
  cp.name:SetText(s.capped and "Train first" or s.name); cp.name:SetTextColor(D[1], D[2], D[3], 1)
  cp.name:ClearAllPoints(); cp.name:SetPoint("TOPLEFT", cp, "TOPLEFT", 30, -3); cp.name:SetWidth(CW - 30 - 62)
  cp.left:SetText("to " .. s.to); cp.left:ClearAllPoints(); cp.left:SetPoint("TOPRIGHT", cp, "TOPRIGHT", 0, -4); cp.left:SetWidth(60)
  local zones = {}
  for i = 1, min(3, #s.zones) do zones[i] = s.zones[i].zone end
  cp.mats:SetText(s.capped and GatherCapped(st.training) or table.concat(zones, ", "))
  local cy = CompactTraining(st, 26 + T.Place(cp.mats, cp, 0, 26, CW) + 8)
  cp:SetHeight(cy)
  return cy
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
  card:Hide(); tc:Hide(); rt:Hide(); cp:Hide(); f.btnOpen:Hide(); f.btnShop:Hide(); f.btnOpts:Hide(); f.btnTrack:Hide()
end

local function Buttons(y)
  local w2 = floor((CW - 6) / 2)
  f.btnOpen:SetWidth(w2); f.btnOpts:SetWidth(CW - w2 - 6)
  f.btnOpen:ClearAllPoints(); f.btnOpen:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y); f.btnOpen:Show()
  f.btnOpts:ClearAllPoints(); f.btnOpts:SetPoint("LEFT", f.btnOpen, "RIGHT", 6, 0); f.btnOpts:Show()
  return y + 26 + 12
end

-- mode: "full" | "slim" (no route list, used when the panel would be taller than the screen) | "compact"
local function Layout(st, mode)
  HideAllBody()
  local y = BODY_Y
  if mode == "compact" then
    cp:Show()
    local h = (st.gather and LayoutGatherCompact or LayoutCompact)(st, y)
    return y + h + 12
  end
  if st.unlearned and st.training and not st.gather then
    tc:Show()
    y = y + LayoutTraining(st, y) + 8
    T.Cancel("pulse"); tc.pulsing = false; tc.glow:SetColorTexture(0, 0, 0, 0)       -- nothing to stand out from
    if mode == "full" then rt:Show(); y = y + LayoutRoute(st, y) + 8 end
    return Buttons(y)
  end
  card:Show()
  y = y + (st.gather and LayoutGather or LayoutCraft)(st, y) + 8
  if st.complete then return y + 4 end
  if st.training then
    tc:Show()
    y = y + LayoutTraining(st, y) + 8
  else
    T.Cancel("pulse"); tc.pulsing = false
  end
  if mode == "full" then
    rt:Show()
    y = y + LayoutRoute(st, y) + 8
  end
  if st.gather then
    f.btnTrack:ClearAllPoints(); f.btnTrack:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y); f.btnTrack:Show()
    return y + 26 + 12
  end
  return Buttons(y)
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
    f.btnOpen:SetLabel(LS.navTarget and "Stop navigation" or "Train first")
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
  if st.rank then sub = sub .. Paint(C.faint, "   ·   " .. st.rank) end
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
  optRows = 0                                          -- other options: one line; the list is in More
  local h = Layout(st, mode)
  local limit = (UIParent:GetHeight() or 1080) * 0.94
  local function over() return h * (f:GetScale() or 1) > limit end
  -- a short screen: first fold the other options into one line, then drop them, then the route list, then go compact
  if mode == "full" and over() then optRows = -1; h = Layout(st, mode) end
  if mode == "full" and over() then mode = "slim"; h = Layout(st, mode) end
  if mode ~= "compact" and over() then mode = "compact"; h = Layout(st, mode) end
  f.layoutMode = mode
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
LS.ui = { card = card, training = tc, route = rt, compact = cp, bar = bar, header = hdr, cardHit = card.hit, compactHit = cp.hit }
