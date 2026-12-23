-- The guide on the game's own screen, to use with a finger: a LevelSmith button that opens a window with the step, the recipes it can
-- be done with and the shopping list. DS Forever's Guide tab shows the step on the bottom screen but has almost nothing to press, and
-- only DS Forever can add buttons there; these are ours. Nothing opens by itself: the player taps the button.
-- Everything to press is 34 or more high and lists turn by page: there is no mouse wheel and no hovering on a handheld.
local _, LS = ...
local T = LS.T
local C, Paint = T.C, T.Paint
local floor, max, min = math.floor, math.max, math.min

local W, PAD, ROWH, ROWS = 400, 14, 38, 6

-- THE BUTTON ----------------------------------------------------------------------------------------------------------------------
local B = CreateFrame("Button", "LevelSmithGuideButton", UIParent)
LS.guideButton = B
B:SetSize(44, 44)
B:SetFrameStrata("MEDIUM"); B:SetClampedToScreen(true)
B:SetMovable(true); B:EnableMouse(true); B:RegisterForClicks("LeftButtonUp"); B:RegisterForDrag("LeftButton")
B.icon = B:CreateTexture(nil, "ARTWORK"); B.icon:SetAllPoints(B)
B.icon:SetTexture("Interface\\AddOns\\LevelSmith\\Art\\LevelSmith")
B:Hide()
B:SetScript("OnDragStart", function(self) self:StartMoving() end)
B:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local l, t = self:GetLeft(), self:GetTop()
  if l and t then LS.DB().buttonLeft, LS.DB().buttonTop = l, t end
end)
function LS.GuideButtonUpdate()
  local db = LS.DB()
  B:ClearAllPoints()
  if db.buttonLeft and db.buttonTop then B:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.buttonLeft, db.buttonTop)
  else B:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -60) end
  B:SetShown(not db.noButton)
end
function LS.ShowGuideButton(on)
  LS.DB().noButton = not on or nil
  LS.GuideButtonUpdate()
  if not on then LS.Say("the LevelSmith button is hidden. Type /ls button to bring it back, or /ls guide to open the guide.") end
end

-- THE WINDOW ----------------------------------------------------------------------------------------------------------------------
local F = T.Box(UIParent, "LevelSmithGuideWindow")
LS.guideWindow = F
F:SetWidth(W); F:SetHeight(300)
F:SetFrameStrata("HIGH"); F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton")
T.Skin(F, C.bg, C.border, true)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithGuideWindow") end
F:SetScript("OnDragStart", function(self) self:StartMoving() end)
F:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local l, t = self:GetLeft(), self:GetTop()
  if l and t then LS.DB().guideLeft, LS.DB().guideTop = l, t end
end)
F.page, F.offset = "step", 0

local function Btn(label, style)
  local b = T.Button(F, 10, 36, label, style)
  b.label:SetFont(T.FONT, 13, "")
  return b
end
F.icon = T.Icon(F, 34); F.icon:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -12)
F.name = T.Text(F, 16, C.text); F.name:SetWordWrap(false); F.name:SetWidth(W - 110); F.name:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + 44, -12)
F.skill = T.Text(F, 12, C.dim); F.skill:SetWordWrap(false); F.skill:SetWidth(W - 110); F.skill:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + 44, -32)
F.close = T.IconButton(F, 34, "close"); F.close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -6, -6)
F.tabs = T.Segmented(F, { "Step", "Recipes", "Shopping" }, W - PAD * 2, 34, function(i) LS.OpenGuide(({ "step", "recipes", "shop" })[i]) end)
F.tabs:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -56)
F.label = T.Text(F, 12, C.gold); F.title = T.Text(F, 17, C.text); F.text = T.Text(F, 13, C.dim); F.foot = T.Text(F, 13, C.dim)
F.main, F.second = Btn("", "primary"), Btn("")
F.prev, F.next = Btn("Previous"), Btn("Next")
T.OnAccent(function() F.main:Restyle(); F.tabs:Restyle() end)
F.where = T.Text(F, 12, C.dim); F.where:SetJustifyH("CENTER")
F.scope = T.Segmented(F, { "", "" }, W - PAD * 2, 34, function(i)
  LS.DB().shopScope = i == 1 and "rank" or "all"; F.offset = 0; LS.GuideUpdate()
end)
for _, seg in ipairs({ F.tabs, F.scope }) do for _, b in ipairs(seg.items) do b.label:SetFont(T.FONT, 13, "") end end
F.change, F.advice, F.hide = Btn("Professions"), Btn(""), Btn("Hide button")

F.rows = {}
for i = 1, ROWS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(W - PAD * 2, ROWH)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(r)
  r.icon = T.Icon(r, 26); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 13, C.text); r.name:SetWordWrap(false); r.name:SetWidth(W - PAD * 2 - 140)
  r.info = T.Text(r, 11, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(W - PAD * 2 - 140); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -21)
  r.right = T.Text(r, 13, C.dim); r.right:SetJustifyH("RIGHT"); r.right:SetWidth(94); r.right:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  r:SetScript("OnClick", function(self) if self.fn then T.Click(); self.fn() end end)
  r:Hide()
  F.rows[i] = r
end

-- the parts of a page, from the top down
local y
local function Text(fs, s, gap)
  fs:SetText(s or ""); fs:SetShown((s or "") ~= "")
  if (s or "") ~= "" then y = y + T.Place(fs, F, PAD, y, W - PAD * 2) + (gap or 6) end
end
local function Place(list)                                   -- { button, label, fn }: side by side, as wide as the window
  if #list == 0 then return end
  local gap = 6
  local w = floor((W - PAD * 2 - gap * (#list - 1)) / #list)
  for i, b in ipairs(list) do
    local f = b[1]
    f:SetLabel(b[2]); f:SetWidth(w); f.label:SetWidth(w - 8); f:ClearAllPoints()
    f:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + (i - 1) * (w + gap), -y); f:Show()
    T.OnClick(f, b[3])
  end
  y = y + 36 + 8
end
-- list: { icon, name, info, right, color, on, fn }
local function List(list)
  F.offset = max(0, min(F.offset, floor(max(0, #list - 1) / ROWS) * ROWS))
  for i = 1, ROWS do
    local r, e = F.rows[i], list[F.offset + i]
    r:SetShown(e ~= nil)
    r.fn = e and e.fn or nil
    if e then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -y)
      r.bg:SetColorTexture(1, 1, 1, e.on and 0.12 or (e.fn and 0.05 or 0))
      r.icon:SetIcon(e.icon)
      r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 40, e.info and -5 or -12)
      r.name:SetText(e.name); r.info:SetText(e.info or ""); r.right:SetText(e.right or "")
      y = y + ROWH + 3
    end
  end
  y = y + 5
  if #list > ROWS then
    F.where:ClearAllPoints(); F.where:SetPoint("TOP", F, "TOP", 0, -(y + 11)); F.where:SetWidth(100)
    F.where:SetText((F.offset / ROWS + 1) .. " / " .. math.ceil(#list / ROWS)); F.where:Show()
    for i, b in ipairs({ F.prev, F.next }) do
      b:SetWidth(110); b.label:SetWidth(102); b:ClearAllPoints(); b:Show()
      b:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", F, i == 1 and "TOPLEFT" or "TOPRIGHT", i == 1 and PAD or -PAD, -y)
    end
    F.prev:SetOff(F.offset == 0); F.next:SetOff(F.offset + ROWS >= #list)
    y = y + 36 + 8
  end
end
T.OnClick(F.prev, function() F.offset = F.offset - ROWS; LS.GuideUpdate() end)
T.OnClick(F.next, function() F.offset = F.offset + ROWS; LS.GuideUpdate() end)

local function Open() return LS.ProfessionWindowOpen() and LS.ProfKey(LS.ProfInfo()) == LS.prof end
local function OpenIt(st) return { F.main, "Open " .. st.prof, function() LS.OpenProfession() end } end
local function Way(st, b)
  if LS.navTarget then return { b, "Stop the arrow", function() LS.NavStop() end } end
  return { b, "Show the way", function()
    local t = LS.PickTrainer(st.training.rank)
    if t then F:Hide(); LS.NavTo(t, st.training.rank) end
  end }
end

local Pages = {}
function Pages.step(st)
  local s, t = st.step, st.training
  if st.complete or not s then Text(F.label, "DONE"); Text(F.title, st.prof .. " " .. floor(st.skill)); Text(F.text, "Nothing left to level here.") return end
  local who = t and t.trainer and (Paint(C.text, t.trainer.name) .. ", " .. t.trainer.zone)
  local ready = t and who and (st.unlearned or t.status == "ready")
  local actions = {}
  if st.unlearned then
    Text(F.label, "START HERE"); Text(F.title, "Learn " .. st.prof); Text(F.text, who and ("From " .. who .. ". Bring this for your first crafts:"), 10)
  elseif st.capped then
    Text(F.label, "TRAIN FIRST"); Text(F.title, "Learn " .. t.rank .. " " .. st.prof)
    Text(F.text, "Crafting gives no points until then." .. (t.status == "level" and (" You need to be level " .. t.minLevel .. ".") or "")
      .. (who and (" Trainer: " .. who .. ".") or "") .. "\n\nThen " .. tostring(s.name) .. ":", 10)
  elseif s.grey then
    Text(F.label, "NO MORE POINTS"); Text(F.title, s.name); Text(F.text, s.alt, 10)
  else
    Text(F.label, "CRAFT " .. s.craftsLeft .. " MORE"); Text(F.title, s.name)
    Text(F.text, "Skill " .. s.from .. " to " .. s.to .. "." .. (s.learned == false and (" Not learned yet. " .. (s.formula and ("From: " .. s.formula .. ".") or "A trainer teaches it.")) or ""), 10)
  end
  local mats = {}
  for _, m in ipairs(s.mats or {}) do
    mats[#mats + 1] = { icon = T.ItemIcon(m.id), name = m.name, right = Paint(m.have >= m.need and C.good or C.warn, T.Commas(m.have) .. " / " .. T.Commas(m.need)) }
  end
  List(mats)
  if ready and not st.unlearned and not st.capped then Text(F.foot, "You can train " .. Paint(C.gold, t.rank) .. " now, with " .. who .. ".", 10) end
  if not (st.unlearned or st.capped or s.grey) then
    if not Open() then actions[1] = OpenIt(st)
    elseif (s.can or 0) > 0 then
      local n = min(s.can, s.craftsLeft)
      actions[1] = { F.main, s.enchant and "Craft" or ("Craft " .. n), function() LS.CraftCurrent() end }
    end
  end
  if ready then
    actions[#actions + 1] = Way(st, #actions == 0 and F.main or F.second)
    if #actions == 1 and (t.count or 0) > 1 then
      actions[2] = { F.second, "Other trainer", function() if LS.navTarget then LS.NavStop() end; LS.NextTrainer(t.rank); LS.Refresh() end }
    end
  end
  Place(actions)
end

function Pages.recipes(st)
  local s = st.step
  if st.complete or not s then Text(F.text, "Nothing left to level here.") return end
  if st.unlearned then Text(F.text, "Learn " .. st.prof .. " first. Then the recipes that give points are here.") return end
  if not Open() then
    Text(F.text, "Open " .. st.prof .. " to choose between the recipes that give points now.", 10)
    Place({ OpenIt(st) })
    return
  end
  Text(F.text, "Tap a recipe to use it for this step.", 8)
  local list = {}
  local function Icon(id)
    local ri = C_TradeSkillUI and LS.Safe(C_TradeSkillUI.GetRecipeInfo, id)
    return type(ri) == "table" and ri.icon or nil
  end
  local function Add(id, name, info, pick)
    local on = id == s.spell
    list[#list + 1] = { icon = Icon(id), name = name, info = info, on = on, right = on and Paint(C.gold, "In use") or "Use",
                        fn = function() LS.PickOption(pick) end }
  end
  if s.guideSpell then Add(s.guideSpell, tostring(s.guideName), "The guide's recipe") end
  if s.spell and s.spell ~= s.guideSpell then Add(s.spell, tostring(s.name), s.picked and "Your pick" or "LevelSmith's advice", s.spell) end
  for _, c in ipairs(s.options or {}) do
    if c.o.id ~= s.guideSpell and c.o.id ~= s.spell then Add(c.o.id, c.o.name, c.tag, c.o.id) end
  end
  List(list)
end

function Pages.shop(st)
  local list, skill, totals = LS.ShopList()
  local to = LS.NextBracket(skill)
  if to < LS.TOTAL then
    F.scope.items[1]:SetLabel("To skill " .. to); F.scope.items[2]:SetLabel("To " .. LS.TOTAL)
    F.scope:Select(LS.ShopScope() == "rank" and 1 or 2)
    F.scope:ClearAllPoints(); F.scope:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -y); F.scope:Show()
    y = y + 34 + 10
  end
  if #list == 0 then Text(F.text, "Nothing to buy: you have every material.") return end
  local rows = {}
  for _, e in ipairs(list) do
    rows[#rows + 1] = { icon = T.ItemIcon(e.id), name = T.Commas(e.missing) .. " " .. e.name, info = e.vendor and "Sold by vendors" or nil,
                        right = e.cost and T.Money(e.cost) or Paint(C.faint, "no price") }
  end
  List(rows)
  if totals.priced > 0 then
    Text(F.foot, "About " .. T.Money(totals.cost) .. (totals.unpriced > 0 and (" for the " .. totals.priced .. " items with a price") or "") .. ", minus what you own.", 10)
  end
end

-- Draws the window again when it is open (after every refresh).
function LS.GuideUpdate()
  if not F:IsShown() then return end
  local st = LS.state
  for _, x in ipairs({ F.label, F.title, F.text, F.foot, F.main, F.second, F.prev, F.next, F.where, F.scope }) do x:Hide() end
  for _, r in ipairs(F.rows) do r:Hide() end
  T.SetAccent(st.accent)
  F.icon:SetIcon(st.icon); F.icon:SetBorder(st.accent)
  F.name:SetText(st.prof)
  F.skill:SetText(st.unlearned and "Not learned yet" or ("Skill " .. floor(st.skill) .. (st.maxSkill and (" / " .. st.maxSkill) or "") .. "   ·   step " .. (st.stepNo or st.stepTotal) .. " of " .. st.stepTotal))
  F.tabs:Select(F.page == "step" and 1 or F.page == "recipes" and 2 or 3)
  y = 100
  if st.gather then                                          -- its trade window is open: what to gather is the card's
    Text(F.text, "Smelting and other crafts here have no steps. What to gather and where is on its own card.", 10)
    Place({ { F.main, "Show the " .. st.prof .. " guide", function() LS.ShowCard(st.key) end } })
  else Pages[F.page](st) end
  y = y + 2
  Place({ { F.change, "Professions", function() LS.TogglePicker(true) end },
          { F.advice, LS.SmartOn() and "Auto recipe: on" or "Auto recipe: off", function()
            LS.SetSmart(not LS.SmartOn()); LS.GuideUpdate()
            LS.Say(LS.SmartOn() and "the step switches to a cheaper or surer recipe when there is one." or "the step stays on the guide's own recipe.")
          end },
          { F.hide, LS.DB().noButton and "Show button" or "Hide button", function() LS.ShowGuideButton(LS.DB().noButton); LS.GuideUpdate() end } })
  F:SetHeight(y + 6)
end

function LS.OpenGuide(page)
  if page ~= F.page or not F:IsShown() then F.offset = 0 end
  F.page = page or "step"
  F:ClearAllPoints()
  local db = LS.DB()
  if db.guideLeft and db.guideTop then F:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.guideLeft, db.guideTop)
  else F:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 80, -60) end
  F:Show()
  LS.Refresh()                                               -- draws it, and puts the card and Polestar aside
end
T.OnClick(F.close, function() F:Hide() end)
F:SetScript("OnHide", function() if LS.state then LS.CardUpdate() end end)

-- What the button does: the guide of the profession being leveled; a gathering or not yet learned one has its card; with none, the picker.
function LS.ToggleGuide()
  if F:IsShown() then F:Hide() return end
  local c = LS.CharDB()
  if LS.CardFor(c.last) then
    if LS.startCard:IsShown() then return LS.CloseCard() end
    return LS.ShowCard(c.last)
  end
  local best = LS.KnowsCrafting()
  if best then
    if LS.CardFor(LS.prof) then LS.SetTrack(best) end          -- no crafting profession opened yet since it was learned
    return LS.OpenGuide("step")
  end
  LS.TogglePicker()
end
T.OnClick(B, LS.ToggleGuide)
-- a profession opened on the bottom screen is the one to show from now on
function LS.OnWindowOpen() LS.CharDB().last = nil; LS.SetTrack(nil) end
