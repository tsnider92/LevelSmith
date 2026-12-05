-- Crafting options window: every recipe you know that still gives points at your skill, from your open profession window, with
-- what one craft costs, what it sells for, the profit, and what a skill point costs you that way. Click one to make it the craft
-- card's recipe for this step. Real prices only (Auctionator, or the game's vendor price for what you make). Esc closes it.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local ROWH, VIS = 44, 8
local SW = 440
local HEAD = 62

local F = T.Box(UIParent, "LevelSmithOptionsFrame")
LS.optionsFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:EnableMouseWheel(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 120, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithOptionsFrame") end
F.offset = 0
F.list = {}

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetText("Crafting options")
F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13)
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false)
F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33); F.sub:SetWidth(SW - 60)
F.close = T.IconButton(hdr, 20, "close", "Close")
F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.rule = T.Hairline(F)
F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

local WORD = { optimal = "orange", medium = "yellow", easy = "green" }
local function DiffColour(k) return T.DIFF[k] or C.text end

-- money with its sign kept apart: "+1g 20s" earns, "-35s" costs
local function Signed(v)
  if v == nil then return nil end
  if v < 0 then return "+" .. T.Money(-v) elseif v > 0 then return "-" .. T.Money(v) end
  return T.Money(0)
end

local function MatsLine(o)
  local parts = {}
  for _, m in ipairs(o.mats) do
    local txt = m.per .. " " .. m.name
    if m.have < m.per then txt = T.Paint(C.bad, txt) end
    parts[#parts + 1] = txt
  end
  return (#parts > 0) and table.concat(parts, ", ") or T.Paint(C.faint, "materials not known yet")
end

local function ShowTip(row)
  local o = row.opt
  if not (GameTooltip and o) then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(o.name, 1, 1, 1)
  GameTooltip:AddLine(WORD[o.diff] .. ": about " .. ((o.gain == 1) and "1 point every craft" or (floor(o.gain * 10 + 0.5) .. " points in 10 crafts")), 0.8, 0.82, 0.9, true)
  for _, m in ipairs(o.mats) do
    GameTooltip:AddLine(m.per .. " x " .. m.name .. "   (you have " .. m.have .. ")" .. (m.price and ("   " .. T.Money(m.price) .. " each") or "   no price"), 0.8, 0.82, 0.9, true)
  end
  if o.cost then GameTooltip:AddLine("Materials for one craft: " .. T.Money(o.cost), 0.8, 0.82, 0.9, true) end
  if o.value then GameTooltip:AddLine("It sells for " .. T.Money(o.value) .. (o.valueSrc == "vendor" and " to a vendor" or " at auction"), 0.8, 0.82, 0.9, true) end
  if o.net then GameTooltip:AddLine(((o.net <= 0) and "Profit per craft: " or "Loss per craft: ") .. T.Money(abs(o.net)), 0.8, 0.82, 0.9, true) end
  if o.can then GameTooltip:AddLine("You can make " .. o.can .. " now.", 0.8, 0.82, 0.9, true) end
  GameTooltip:AddLine("Click to make it the craft card's recipe for this step.", 0.6, 0.62, 0.7, true)
  GameTooltip:Show()
end

F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.mark = r:CreateTexture(nil, "ARTWORK"); r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -6); r.mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 6)
  r.mark:SetWidth(3); r.mark:Hide()
  r.icon = T.Icon(r, 24); r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -5)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false)
  r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -5); r.name:SetWidth(220)
  r.mats = T.Text(r, 10, C.dim); r.mats:SetWordWrap(false)
  r.mats:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -24); r.mats:SetWidth(240)
  r.main = T.Text(r, 12, C.text); r.main:SetJustifyH("RIGHT")
  r.main:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -5); r.main:SetWidth(140)
  r.second = T.Text(r, 10, C.dim); r.second:SetJustifyH("RIGHT"); r.second:SetWordWrap(false)
  r.second:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -24); r.second:SetWidth(150)
  r:SetScript("OnEnter", function(self) self.hl:Show(); ShowTip(self) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    if not self.opt then return end
    if T.Click then T.Click() end
    LS.PickOption(self.opt.id)
    LS.Say("crafting " .. self.opt.name .. " for this step. Options > Use the guide's recipe to go back.")
    LS.OptionsUpdate()
  end)
  r:Hide()
  F.rows[i] = r
end

F.track = F:CreateTexture(nil, "ARTWORK"); F.track:SetColorTexture(C.line[1], C.line[2], C.line[3], 1); F.track:SetWidth(3)
F.thumb = F:CreateTexture(nil, "OVERLAY"); F.thumb:SetWidth(3)

F.empty = T.Text(F, 12, C.dim); F.empty:SetJustifyH("CENTER"); F.empty:SetWidth(SW - 60)

F.rule2 = T.Hairline(F)
F.note = T.Text(F, 10, C.faint); F.note:SetWidth(SW - 32)
F.sort = T.Button(F, 150, 24, "Sort: cheapest points")
T.OnClick(F.sort, function()
  local db = LS.DB()
  db.optSort = (db.optSort == "profit") and "points" or "profit"
  LS.OptionsUpdate()
end)
F.guide = T.Button(F, 160, 24, "Use the guide's recipe")
T.OnClick(F.guide, function() LS.PickOption(nil); LS.OptionsUpdate() end)
F.auto = T.Button(F, SW - 32, 24, "Always use the cheapest recipe at my skill: off")
T.OnClick(F.auto, function() LS.SetCheapest(not LS.DB().cheapest); LS.OptionsUpdate() end)
F.auto.tipTitle = "Cheapest at your skill"
F.auto.tipText = "On: the craft card uses the recipe you know whose skill points cost least at live prices, whenever it beats "
  .. "the guide's recipe by at least a tenth. Orange and yellow recipes only, so leveling stays quick."
F.done = T.Button(F, 80, 24, "Close", "primary")
T.OnClick(F.done, function() F:Hide() end)
T.OnAccent(function() F.done:Restyle() end)

local function Layout()
  local n = #F.list
  local rowsShown = max(3, min(VIS, n))
  local fy = HEAD + rowsShown * ROWH + 8
  F.rule2:ClearAllPoints(); F.rule2:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -fy); F.rule2:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -fy)
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(fy + 10))
  local noteH = (F.note:GetText() or "") ~= "" and F.note:GetStringHeight() or 0
  local by = fy + 10 + noteH + 10
  F.sort:ClearAllPoints(); F.sort:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -by)
  F.guide:ClearAllPoints(); F.guide:SetPoint("LEFT", F.sort, "RIGHT", 8, 0)
  F.done:ClearAllPoints(); F.done:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -by)
  F.auto:ClearAllPoints(); F.auto:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(by + 32))
  F:SetHeight(by + 32 + 24 + 16)
  F.empty:ClearAllPoints(); F.empty:SetPoint("TOP", F, "TOP", 0, -(HEAD + 28))
  return rowsShown
end

local function Scrollbar(rowsShown)
  local n = #F.list
  if n <= rowsShown then F.track:Hide(); F.thumb:Hide() return end
  local h = rowsShown * ROWH
  F.track:ClearAllPoints(); F.track:SetPoint("TOPRIGHT", F, "TOPRIGHT", -5, -(HEAD + 2)); F.track:SetHeight(h - 4); F.track:Show()
  local th = max(18, (h - 4) * rowsShown / n)
  local travel = (h - 4) - th
  local pos = (n - rowsShown > 0) and (F.offset / (n - rowsShown)) or 0
  F.thumb:ClearAllPoints(); F.thumb:SetPoint("TOPRIGHT", F, "TOPRIGHT", -5, -(HEAD + 2 + travel * pos)); F.thumb:SetHeight(th)
  local a = T.accent
  F.thumb:SetColorTexture(a[1], a[2], a[3], 0.9); F.thumb:Show()
end

local function Paint()
  local rowsShown = Layout()
  local n = #F.list
  F.offset = max(0, min(F.offset, max(0, n - rowsShown)))
  local pick = LS.PDB().pick
  local mode = LS.DB().optSort or "points"
  local a = T.accent
  for i = 1, VIS do
    local r = F.rows[i]
    local o = (i <= rowsShown) and F.list[F.offset + i] or nil
    if o then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -(HEAD + (i - 1) * ROWH))
      r.opt = o
      r.icon:SetIcon(o.icon)
      r.name:SetText(T.Paint(DiffColour(o.diff), o.name) .. ((o.can and o.can > 0) and T.Paint(C.faint, "   can make " .. o.can) or ""))
      r.mats:SetText(MatsLine(o))
      if mode == "profit" then
        r.main:SetText(o.net and (Signed(o.net) .. T.Paint(C.faint, " a craft")) or T.Paint(C.faint, "no price"))
        r.second:SetText(o.perPoint and (Signed(o.perPoint) .. " a point") or (o.cost and ("costs " .. T.Money(o.cost)) or ""))
      else
        r.main:SetText(o.perPoint and (Signed(o.perPoint) .. T.Paint(C.faint, " a point")) or T.Paint(C.faint, "no price"))
        r.second:SetText(o.net and (((o.net <= 0) and "profit " or "loss ") .. T.Money(abs(o.net)) .. " a craft")
          or (o.cost and ("costs " .. T.Money(o.cost)) or ""))
      end
      local mine = pick and pick.rid == o.id
      r.mark:SetColorTexture(a[1], a[2], a[3], 1); r.mark:SetShown(mine)
      r:Show()
    else
      r.opt = nil
      r:Hide()
    end
  end
  F.empty:SetShown(n == 0)
  Scrollbar(rowsShown)
end

F:SetScript("OnMouseWheel", function(_, delta)
  local n = #F.list
  local rowsShown = max(3, min(VIS, n))
  F.offset = max(0, min(max(0, n - rowsShown), F.offset - delta))
  Paint()
end)

function LS.OptionsUpdate()
  if not F:IsShown() then return end
  local list = LS.CraftOptions()
  local mode = LS.DB().optSort or "points"
  F.sort:SetLabel(mode == "profit" and "Sort: most profit" or "Sort: cheapest points")
  local st = LS.state
  F.sub:SetText((LS.PROFNAME or "") .. "   ·   skill " .. floor((st and st.skill) or 0) .. "   ·   recipes you know that still give points")
  F.guide:SetOff(LS.PDB().pick == nil)
  F.auto:SetLabel("Always use the cheapest recipe at my skill: " .. (LS.DB().cheapest and "on" or "off"))
  F.auto:SetSelected(LS.DB().cheapest)
  if not list then
    F.list = {}
    F.empty:SetText("Open your " .. tostring(LS.PROFNAME) .. " window: the options come from it.")
    F.note:SetText("")
  else
    F.list = list
    F.empty:SetText("Nothing you know gives points at this skill.\nThe craft card says where to learn the next recipe.")
    if LS.PriceSource() then
      F.note:SetText("Prices from Auctionator (your latest scan) and vendors you visited; what you make is valued at auction, else at its vendor price. "
        .. "Points per craft are the usual odds by colour, so per-point figures are estimates. Red materials: you have too few.")
    else
      F.note:SetText("Install Auctionator and scan the auction house to compare costs and profit. LevelSmith never guesses prices.")
    end
  end
  Paint()
end

function LS.ToggleOptions()
  if F:IsShown() then F:Hide() else
    F.offset = 0
    F:Show()
    LS.OptionsUpdate()
  end
end

F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("optfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- Plain chat version (/ls options chat).
function LS.PrintOptions()
  local list = LS.CraftOptions()
  if not list then LS.Say("open your " .. tostring(LS.PROFNAME) .. " window first: the options come from it.") return end
  LS.Say(#list .. " recipes you know still give points" .. ((LS.DB().optSort == "profit") and " (most profit first):" or " (cheapest points first):"))
  for i, o in ipairs(list) do
    if i > 10 then print("  ...") break end
    print(string.format("  %s (%s)%s%s", o.name, WORD[o.diff], o.perPoint and ("  " .. Signed(o.perPoint) .. " a point") or "",
      o.net and ("  " .. ((o.net <= 0) and "profit " or "loss ") .. T.Money(abs(o.net)) .. " a craft") or ""))
  end
end
