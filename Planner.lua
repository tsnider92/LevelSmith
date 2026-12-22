-- Profession planner: every profession's rest-of-route cost at today's prices (Auctionator, and vendor prices you've seen),
-- minus what you own, cheapest first. Click a profession to follow it and see its shopping list. /ls plan or Settings opens it.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max = math.floor, math.max

local ROWH = 40
local SW = 400
local HEAD = 62

local F = T.Box(UIParent, "LevelSmithPlannerFrame")
LS.plannerFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithPlannerFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetText("Profession planner")
F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13)
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60)
F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.sub:SetText("What the rest of each route costs you at today's prices")
F.close = T.IconButton(hdr, 20, "close", "Close")
F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.rule = T.Hairline(F)
F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

local function Tip(row)
  local p = row.plan
  if not (p and GameTooltip) then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(p.name, 1, 1, 1)
  if p.done then GameTooltip:AddLine("Finished: skill " .. floor(p.skill) .. ".", 0.8, 0.82, 0.9, true)
  else
    GameTooltip:AddLine((p.known and ("Skill " .. floor(p.skill) .. (p.live and "" or " (last seen)")) or "Not learned yet: counted from skill 1")
      .. ", " .. p.steps .. " steps left.", 0.8, 0.82, 0.9, true)
    GameTooltip:AddLine(p.items .. " materials to buy or gather, minus what you own.", 0.8, 0.82, 0.9, true)
    if p.unpriced > 0 then
      GameTooltip:AddLine(p.unpriced .. " of them have no price yet, so the real cost is higher. Scan with Auctionator to fill them in.", 1, 0.78, 0.31, true)
    end
    local b = p.back
    if b and (b.vendor > 0 or b.auction > 0) then
      GameTooltip:AddLine("Selling what you make brings back about " .. LS.T.Money(b.vendor) .. " at a vendor"
        .. (b.auction > b.vendor and (", up to " .. LS.T.Money(b.auction) .. " at auction") or "") .. ".", 0.38, 0.84, 0.52, true)
      GameTooltip:AddLine("Net cost: " .. LS.Net(p.cost, b) .. ".", 1, 1, 1, true)
    end
  end
  GameTooltip:AddLine("Click to follow " .. p.name .. " and see its shopping list.", 0.6, 0.62, 0.7, true)
  GameTooltip:Show()
end

F.rows = {}
for i = 1, 8 do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.rank = T.Text(r, 11, C.faint); r.rank:SetPoint("LEFT", r, "LEFT", 6, 0); r.rank:SetWidth(16)
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 26, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 58, -5); r.name:SetWidth(170)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 58, -22); r.info:SetWidth(190)
  r.cost = T.Text(r, 12, C.gold); r.cost:SetJustifyH("RIGHT"); r.cost:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -5); r.cost:SetWidth(130)
  r.note = T.Text(r, 10, C.faint); r.note:SetJustifyH("RIGHT"); r.note:SetWordWrap(false)
  r.note:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -22); r.note:SetWidth(130)
  r:SetScript("OnEnter", function(self) self.hl:Show(); Tip(self) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    local p = self.plan
    if not p then return end
    if T.Click then T.Click() end
    if SlashCmdList and SlashCmdList.LEVELSMITH then SlashCmdList.LEVELSMITH("prof " .. p.name) end
    if LS.prof == p.key and LS.ToggleShop and not (LS.shopFrame and LS.shopFrame:IsShown()) then LS.ToggleShop() end
  end)
  r:Hide()
  F.rows[i] = r
end

-- Gathering professions have no cost to compare: one button each to follow them.
F.gatherLabel = T.Text(F, 11, C.dim); F.gatherLabel:SetText("Or gather: LevelSmith shows what and where, and stays on screen")
F.gather = {}
for i, key in ipairs({ "mining", "herbalism", "skinning", "fishing" }) do
  local b = T.Button(F, floor((SW - 32 - 18) / 4), 24, LS.PROFS[key].name)
  b.key = key
  T.OnClick(b, function(self) SlashCmdList.LEVELSMITH("prof " .. self.key) end)
  F.gather[i] = b
end

F.rule2 = T.Hairline(F)
F.note = T.Text(F, 10, C.faint); F.note:SetWidth(SW - 32)
F.done = T.Button(F, 90, 24, "Close", "primary")
T.OnClick(F.done, function() F:Hide() end)
T.OnAccent(function() F.done:Restyle() end)

function LS.PlannerUpdate()
  if not F:IsShown() then return end
  local plan = LS.Plan()
  local y = HEAD
  local anyUnpriced, anyPrice = false, false
  for i = 1, 8 do
    local r, p = F.rows[i], plan[i]
    if p then
      r.plan = p
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
      r.rank:SetText(p.done and "" or tostring(i))
      r.icon:SetIcon(p.icon)
      r.name:SetText(p.name .. ((p.key == LS.prof) and T.Paint(C.faint, "   following") or ""))
      if p.done then
        r.info:SetText(T.Paint(C.good, "Finished") .. T.Paint(C.faint, "   ·   skill " .. floor(p.skill)))
        r.cost:SetText(""); r.note:SetText("")
      else
        r.info:SetText((p.known and ("skill " .. floor(p.skill) .. " / " .. p.total) or "not learned yet") .. "   ·   " .. p.steps .. " steps left")
        if p.priced > 0 then
          anyPrice = true
          r.cost:SetText((p.unpriced > 0 and T.Paint(C.faint, "at least ") or "") .. T.Money(p.cost))
        else
          r.cost:SetText(T.Paint(C.faint, p.items == 0 and "nothing to buy" or "no prices yet"))
        end
        if p.unpriced > 0 then anyUnpriced = true end
        local b = p.back
        if p.priced > 0 and b and (b.vendor > 0 or b.auction > 0) then
          r.note:SetText(LS.Net(p.cost, b, true))
        else
          r.note:SetText(p.unpriced > 0 and (p.unpriced .. " unpriced") or (p.items .. " materials"))
        end
      end
      r:Show()
      y = y + ROWH
    else
      r.plan = nil; r:Hide()
    end
  end
  y = y + 10
  F.gatherLabel:ClearAllPoints(); F.gatherLabel:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y)
  for i, b in ipairs(F.gather) do
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", F, "TOPLEFT", 16 + (i - 1) * (b:GetWidth() + 6), -(y + 18))
  end
  y = y + 18 + 24 + 10
  F.rule2:ClearAllPoints(); F.rule2:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); F.rule2:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -y)
  local note = "Everything the rest of each route needs, minus what you own, at Auctionator prices and vendor prices you've seen. "
    .. "Net: after selling what you make (a vendor's price, up to the auction price). "
    .. "Professions you haven't learned start at skill 1; open a profession once so its skill is known."
  if not LS.PriceSource() then
    note = "Install Auctionator and scan the auction house to compare costs: until then only vendor-sold materials have a price. LevelSmith never guesses prices. " .. note
  elseif anyUnpriced then note = note .. " \"At least\": some materials have no price yet." end
  F.note:SetText(note)
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(y + 10))
  local by = y + 10 + (F.note:GetStringHeight() or 30) + 10
  F.done:ClearAllPoints(); F.done:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -by)
  F:SetHeight(by + 24 + 16)
end

function LS.TogglePlanner()
  if F:IsShown() then F:Hide() else F:Show(); LS.PlannerUpdate() end
end

F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("planfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- Chat version (/ls plan chat).
function LS.PrintPlan()
  LS.Say("profession planner, cheapest first (rest of each route, minus what you own):")
  for i, p in ipairs(LS.Plan()) do
    if p.done then print(string.format("  %s: finished", p.name))
    else
      print(string.format("  %d. %s (%s): %s%s", i, p.name, p.known and ("skill " .. floor(p.skill)) or "not learned",
        p.priced > 0 and ((p.unpriced > 0 and "at least " or "") .. T.Money(p.cost)) or "no prices yet",
        p.unpriced > 0 and (", " .. p.unpriced .. " unpriced") or ""))
    end
  end
end
