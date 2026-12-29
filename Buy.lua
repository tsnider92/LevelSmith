-- Buying your route's materials at the vendor you're talking to (desktop only). A card beside the vendor's window lists what your route
-- still needs and this vendor sells for gold, with the amounts and the total. Nothing is bought until you click the button.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local W, HEAD, ROWH, VIS = 286, 84, 34, 8

local function Count(id)
  local f = C_Item and C_Item.GetItemCount or GetItemCount
  return f and f(id, true) or 0
end

-- What slot i of the open vendor sells: { index, id, price (a lot), lot, left (single items, nil = no limit), stack }; nil when it wants more than gold
local function Offer(i)
  local id = GetMerchantItemID and GetMerchantItemID(i)
  if type(id) ~= "number" then return nil end
  local price, lot, left, extended
  if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    local e = C_MerchantFrame.GetItemInfo(i)
    if type(e) == "table" then price, lot, left, extended = e.price, e.stackCount, e.numAvailable, e.hasExtendedCost end
  elseif GetMerchantItemInfo then
    local _, _, p, q, n, _, _, x = GetMerchantItemInfo(i)
    price, lot, left, extended = p, q, n, x
  end
  if type(price) ~= "number" or price <= 0 or extended then return nil end
  lot = max(1, tonumber(lot) or 1)
  local stack = GetMerchantItemMaxStack and GetMerchantItemMaxStack(i)
  return { index = i, id = id, price = price, lot = lot, left = (type(left) == "number" and left >= 0) and left * lot or nil,
           stack = max(lot, tonumber(stack) or lot) }
end

local function FreeSlots()
  local get = C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
  if not get then return nil end
  local n = 0
  for b = 0, 4 do
    local free, family = get(b)
    if (family or 0) == 0 then n = n + (free or 0) end      -- not herb bags, quivers and the like
  end
  return n
end

-- The skill to buy for: 1 = the step you're on, 2 = up to your next training
local function Upto(scope, skill)
  local rank = LS.NextBracket(skill)
  if scope == 2 then return rank end
  for _, s in ipairs(LS.route) do if skill < s[2] then return min(s[2], rank) end end
  return rank
end

-- What to buy here: rows { id, name, need, buy, cost, each, offer, auction, off, limited }, the total, and what stops you from buying it all
-- ("gold" or "bags"). skip[id] = true leaves an item out, false takes one that's cheaper at auction anyway.
function LS.BuyPlan(scope, skip)
  local n = GetMerchantNumItems and GetMerchantNumItems() or 0
  if n <= 0 or not LS.prof then return nil end
  LS.Detect()
  if LS.P.gather or (LS.PDB().maxSkill or 0) == 0 then return nil end
  local skill = floor(LS.ReadSkill() or 1)
  if skill >= LS.TOTAL then return nil end
  local offers = {}
  for i = 1, min(n, 200) do
    local o = Offer(i)
    if o and (not offers[o.id] or o.price / o.lot < offers[o.id].price / offers[o.id].lot) then offers[o.id] = o end
  end
  local plan = { rows = {}, total = 0, to = Upto(scope, skill), rank = LS.NextBracket(skill) }
  local gold, slots = GetMoney and GetMoney() or 0, FreeSlots()
  local list = LS.ShopList(LS.prof, skill, plan.to)
  table.sort(list, function(x, y) return x.name < y.name end)       -- always in the same order, so short gold always buys the same
  for _, e in ipairs(list) do
    local o = offers[e.id]
    if o then
      local each = o.price / o.lot
      local row = { id = e.id, name = e.name, need = e.missing, each = each, offer = o, buy = 0, cost = 0 }
      if e.price and e.price < each * 0.9 then row.auction = e.price end
      row.off = skip[e.id]
      if row.off == nil then row.off = row.auction ~= nil end
      if not row.off then
        local lots = ceil(e.missing / o.lot)
        if o.left and lots * o.lot > o.left then lots = floor(o.left / o.lot); row.limited = true end
        local pay = floor(gold / o.price)
        if lots > pay then lots = pay; plan.stop = "gold" end
        if slots then
          local fit = floor(slots * o.stack / o.lot)
          if lots > fit then lots = fit; plan.stop = plan.stop or "bags" end
          slots = max(0, slots - ceil(lots * o.lot / o.stack))
        end
        row.buy, row.cost = lots * o.lot, lots * o.price
        gold, plan.total = gold - row.cost, plan.total + row.cost
      end
      plan.rows[#plan.rows + 1] = row
    end
  end
  return plan
end

-- The card --------------------------------------------------------------------------------------------------------------
local F = T.Box(UIParent, "LevelSmithBuy")
LS.buyFrame = F
F:SetWidth(W); F:SetFrameStrata("HIGH"); F:SetClampedToScreen(true); F:EnableMouse(true); F:SetMovable(true)
F:RegisterForDrag("LeftButton"); F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
T.Skin(F, C.bg, C.border, true)
F:Hide()
F.title = T.Text(F, 13, C.text); F.title:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -11); F.title:SetText("Buy for your route")
F.sub = T.Text(F, 10, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(W - 24); F.sub:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -29)
F.close = T.IconButton(F, 18, "close", "Close", "It comes back at the next vendor who sells something you need.")
F.close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -8, -8)
F.pick = T.Segmented(F, { "This step", "To 75" }, W - 24, 22, function(i) LS.DB().buyScope = i; LS.BuyUpdate() end)
F.pick:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -54)
F.note = T.Text(F, 10, C.warn); F.note:SetWidth(W - 24)
F.go = T.Button(F, W - 24, 26, "", "primary")
T.OnAccent(function() F.go:Restyle(); F.pick:Restyle() end)
F.skip, F.offset = {}, 0

local function Tip(self)
  local r = self.r
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  LS.Tip():AddLine(r.name, 1, 1, 1)
  LS.Tip():AddDoubleLine("Your route still needs", T.Commas(r.need), 0.8, 0.82, 0.9, 1, 1, 1)
  LS.Tip():AddDoubleLine("Here", T.Money(r.each) .. " each", 0.8, 0.82, 0.9, 1, 1, 1)
  if r.auction then LS.Tip():AddDoubleLine("Auction house", T.Money(r.auction) .. " each", 0.8, 0.82, 0.9, 1, 1, 1) end
  if r.offer.lot > 1 then LS.Tip():AddLine("Sold " .. r.offer.lot .. " at a time.", 0.6, 0.62, 0.7, true) end
  LS.Tip():AddLine(r.off and "Click to buy it here too." or "Click to leave it out.", 0.6, 0.62, 0.7, true)
  GameTooltip:Show()
end

F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(W - 12, ROWH); r:SetPoint("TOPLEFT", F, "TOPLEFT", 6, -(HEAD + (i - 1) * ROWH))
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0)
  r.icon = T.Icon(r, 22); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetWidth(158); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -4)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(226); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -19)
  r.cost = T.Text(r, 11, C.dim); r.cost:SetWordWrap(false); r.cost:SetJustifyH("RIGHT"); r.cost:SetWidth(72); r.cost:SetPoint("TOPRIGHT", r, "TOPRIGHT", -6, -5)
  r:SetScript("OnEnter", function(self) self.bg:SetColorTexture(1, 1, 1, 0.07); Tip(self) end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    if F.job then return end
    T.Click(); F.skip[self.r.id] = not self.r.off
    LS.BuyUpdate(); if self:IsShown() then Tip(self) end
  end)
  r:Hide(); F.rows[i] = r
end
F:EnableMouseWheel(true)
F:SetScript("OnMouseWheel", function(_, d) F.offset = F.offset - d; LS.BuyUpdate() end)

local function Paint(plan)
  local n = #plan.rows
  local shown = min(VIS, n)
  F.offset = max(0, min(F.offset, n - shown))
  F.sub:SetText(LS.PROFNAME .. "   ·   to skill " .. plan.to)
  F.pick.items[2]:SetLabel("To " .. plan.rank)
  F.pick:Select(LS.DB().buyScope or 1)
  for i, r in ipairs(F.rows) do
    local x = i <= shown and plan.rows[i + F.offset]
    r:SetShown(x and true or false)
    if x then
      r.r = x
      r.icon:SetIcon(T.ItemIcon(x.id)); r.icon:SetBorder(C.border); r:SetAlpha(x.off and 0.5 or 1)
      r.name:SetText((x.off and "" or T.Paint(C.dim, T.Commas(x.buy) .. "x ")) .. x.name)
      r.info:SetText(x.auction and T.Paint(C.warn, "cheaper at auction: " .. T.Money(x.auction) .. " each") or x.off and "left out"
        or x.limited and T.Paint(C.warn, "only " .. T.Commas(x.offer.left) .. " in stock, you need " .. T.Commas(x.need)) or "you need " .. T.Commas(x.need))
      r.cost:SetText((x.off or x.buy == 0) and "" or T.Money(x.cost))
    end
  end
  local y = HEAD + shown * ROWH + 6
  local note = F.job and "" or #plan.rows == 0 and "Nothing left to buy here for the step you're on." or plan.stop == "gold" and "Your gold doesn't cover it all. This buys what it does." or plan.stop == "bags" and "Your bags don't have room for it all." or n > shown and "Scroll for more." or ""
  F.note:SetText(note)
  if note ~= "" then
    F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
    y = y + (F.note:GetStringHeight() or 12) + 8
  end
  F.go:ClearAllPoints(); F.go:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
  F.go:SetLabel(F.job and "Buying..." or plan.total > 0 and ("Buy for " .. T.Money(plan.total):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or "Nothing to buy")
  F.go:SetOff(F.job or plan.total == 0)
  F:SetHeight(y + 26 + 12)
end

function LS.BuyUpdate()
  if not F.open or F.closed then F:Hide() return end
  local plan = LS.BuyPlan(LS.DB().buyScope or 1, F.skip)
  if plan and #plan.rows == 0 and not F.job then            -- nothing for this step, but something for the way to your training?
    local far = (LS.DB().buyScope or 1) == 1 and LS.BuyPlan(2, F.skip)
    if not (far and #far.rows > 0) then plan = nil end
  end
  if not plan then F.plan = nil; F:Hide() return end
  F.plan = plan
  Paint(plan)
  if not F:IsShown() then
    F:ClearAllPoints()
    if MerchantFrame and MerchantFrame:IsShown() then F:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, -12)
    else F:SetPoint("LEFT", UIParent, "LEFT", 380, 80) end
    F:Show()
  end
end

-- Buying ----------------------------------------------------------------------------------------------------------------
-- The vendor hands over at most a stack at a time, and the goods arrive a moment later. Until they're all in your bags the button stays
-- off, so a second click can't buy them twice.
local function Finish(job)
  if F.job ~= job then return end
  F.job = nil
  local short
  for id, want in pairs(job.want) do if Count(id) < want then short = true end end
  if short then LS.Say("Not everything arrived. Check your bag space and gold, then look at the card again.")
  else LS.Say("Bought your materials for " .. T.Money(job.total) .. ".") end
  LS.BuyUpdate()
end
local function Arrived(job)
  for id, want in pairs(job.want) do if Count(id) < want then return false end end
  return true
end
local function Next(job)
  if F.job ~= job then return end
  if GetMoney and GetMoney() < job.gold - job.paid then job.calls = {} end       -- it costs more than shown: stop here
  local c = F.open and table.remove(job.calls, 1)
  if c then
    local o = Offer(c.index)
    if o and o.id == c.id and o.lot == c.lot and o.price <= c.price then job.paid = job.paid + c.count / c.lot * c.price; pcall(BuyMerchantItem, c.index, c.count) end      -- never at another price
    C_Timer.After(0.15, function() Next(job) end)
    return
  end
  job.sent = true
  if Arrived(job) then Finish(job) else C_Timer.After(4, function() Finish(job) end) end
end
T.OnClick(F.go, function()
  local plan = F.plan
  if F.job or not (plan and plan.total > 0 and F.open and BuyMerchantItem) then return end
  local job = { calls = {}, want = {}, total = plan.total, paid = 0, gold = GetMoney and GetMoney() or 0 }
  for _, r in ipairs(plan.rows) do
    if r.buy > 0 then
      local o, left = r.offer, r.buy
      job.want[r.id] = Count(r.id) + r.buy
      local most = max(o.lot, floor(o.stack / o.lot) * o.lot)
      while left > 0 do
        local k = min(left, most)
        job.calls[#job.calls + 1] = { index = o.index, id = r.id, lot = o.lot, price = o.price, count = k }
        left = left - k
      end
    end
  end
  F.job = job
  LS.BuyUpdate(); Next(job)
end)
T.OnClick(F.close, function() F.closed = true; F:Hide() end)

local due
local function Soon()
  if due then return end
  due = true
  C_Timer.After(0.3, function()
    due = nil
    if F.job and F.job.sent and Arrived(F.job) then Finish(F.job) else pcall(LS.BuyUpdate) end
  end)
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  if e == "MERCHANT_SHOW" then
    F.open, F.closed, F.skip, F.offset = true, nil, {}, 0
    Soon()
  elseif e == "MERCHANT_CLOSED" then
    F.open, F.job = nil, nil
    F:Hide()
  elseif F.open then Soon() end
end)
