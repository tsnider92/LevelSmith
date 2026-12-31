-- Shopping list window: what to learn and buy for one skill range (1-75, 75-150, 150-225, 225-300) or for the whole route,
-- minus bags and bank, with real auction prices when Auctionator has them. Scroll with the mouse wheel; Esc closes it.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min = math.floor, math.max, math.min

local ROWH, VIS = 34, 9
local SW, PAD = 640, 14
local LW, RW = 340, 264                                         -- what to get on the left; what you make or have on the right
local HEAD = 166                                                -- the cards start here
local TOPY, CARDH = 14, VIS * ROWH + 24                        -- as high as the lists need, from six rows to nine

local F = T.Box(UIParent, "LevelSmithShopFrame")
LS.shopFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:EnableMouseWheel(true)
F.surface = "dark"                                              -- its cards are the pages
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", -120, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithShopFrame") end
F.offset = 0
F.list = {}

-- header (drag handle)
local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 16, C.text); F.title:SetText("Shopping list"); F.title:SetWordWrap(false)
F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 18, -11)
F.sub = T.Text(hdr, 12, C.dim); F.sub:SetWordWrap(false); F.sub:SetJustifyH("RIGHT")
F.sub:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -18, -14); F.sub:SetPoint("LEFT", F.title, "RIGHT", 14, 0)
F.close = T.IconButton(hdr, 20, "close", "Close")
F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.road = LS.NewRoad(F, SW - PAD * 2)
F.road:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -34)
-- F.range: the range shown, 5 = all of them; nil = the one your skill is in, which moves on with you
local ALL = 5
F.scope = T.Segmented(hdr, { "1-75", "75-150", "150-225", "225-300", "All" }, SW - PAD * 2, 24, function(i)
  F.range = i
  LS.DB().shopScope = (i == ALL) and "all" or "rank"              -- material tooltips and farming follow it (Farm.lua)
  F.offset = 0
  LS.ShopUpdate()
end)
F.scope:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -128)
local function Range() return F.range or LS.RangeOf(LS.ReadSkill() or 1) end
-- list, from, to, totals of the range shown; no list when your skill is past it
local function RangeList()
  if F.accountList then return F.accountList end                -- all your characters (ShopAll.lua)
  local i = Range()
  if i < ALL then return LS.ShopRange(i) end
  local list, skill, totals = LS.ShopList(nil, nil, LS.TOTAL)
  return list, skill, LS.TOTAL, totals
end
for _, b in ipairs(F.scope.items) do
  b.tipTitle = "Skill range"
  b.tipText = "The recipes to learn and the materials to buy for this range of your route. What's in your bags goes to the first ranges "
    .. "first. Send to Auctionator follows this choice."
end

F.card = T.Card(F); F.card:SetSize(LW, CARDH); F.card:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -HEAD)
F.side = T.Card(F); F.side:SetSize(RW, CARDH); F.side:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -HEAD)

-- rows
local function ShowTip(row)
  if row.recipe then
    local e = row.recipe
    T.ShowTip(row, "ANCHOR_RIGHT", e.name, (e.cost and ((e.auction and "About " or "A vendor asks ") .. T.Money(e.cost) .. (e.auction and " at auction. " or ". ")) or "") .. (e.now and "Your route needs it now. " or ("Your route needs it by skill " .. e.by .. ". ")) .. LS.LearnText(e)
      .. (e.trainer and " Click for the way there." or ""))
    return
  end
  if not (GameTooltip and row.itemID) then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  local ok = false
  LS.suppressMatTip = true                    -- this tooltip adds its own farming lines below
  if GameTooltip.SetItemByID then ok = pcall(GameTooltip.SetItemByID, GameTooltip, row.itemID) end
  if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. row.itemID) end
  LS.suppressMatTip = nil
  LS.Tip():AddLine(" ")
  for _, g in ipairs(row.goes or {}) do if g.name ~= "" then LS.Tip():AddDoubleLine("For " .. g.name, T.Commas(g.n), 0.8, 0.82, 0.9, 1, 1, 1) end end
  if row.made and row.made > 0 and row.gross then
    LS.Tip():AddLine("The steps use " .. T.Commas(row.gross) .. ". Your route crafts " .. T.Commas(row.made) .. " of them itself.", 0.8, 0.82, 0.9, true)
  end
  LS.Tip():AddLine("Need " .. T.Commas(row.need) .. " in total, you have " .. T.Commas(row.have) .. ".", 0.8, 0.82, 0.9, true)
  for _, x in ipairs(row.extras or {}) do
    LS.Tip():AddLine("Includes " .. T.Commas(x.raw) .. " to craft " .. T.Commas(x.count) .. " more " .. x.name ..
      " for later steps. Buy those instead if they are cheaper.", 0.8, 0.82, 0.9, true)
  end
  if row.price then
    LS.Tip():AddLine((row.src == "vendor" and "Vendor price each: " or "Auction price each: ") .. T.Money(row.price), 0.8, 0.82, 0.9, true)
  end
  if row.who then LS.ShopWhoTip(row) end
  LS.AddErrandTip(row)
  if LS.AddFarmTip and not row.vendor then LS.AddFarmTip(GameTooltip, row.itemID) end
  if row.vendor and row.src ~= "vendor" then
    LS.Tip():AddLine("Usually sold by trade supply vendors, often cheaper than the auction house. Open a vendor that sells it "
      .. "and LevelSmith uses the price that vendor asks.", 0.6, 0.62, 0.7, true)
  end
  GameTooltip:Show()
end

-- What a material is for, under its name: as much as fits, the rest is in the tooltip
local function For(fs, e, width)
  local g = e.goes or {}
  local a, b = g[1] and g[1].name or "", g[2] and g[2].name
  fs:SetWidth(0)
  for _, s in ipairs(a == "" and {} or { "for " .. a .. (#g == 2 and " and " .. b or #g > 2 and ", " .. b .. " and more" or ""), "for " .. a .. (#g > 1 and " +" .. (#g - 1) or "") }) do
    fs:SetText(s)
    if fs:GetStringWidth() <= width then fs:SetWidth(width) return end
  end
  fs:SetText(""); fs:SetWidth(width)
end
F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Frame", nil, F.card)
  r:SetSize(LW - 32, ROWH); r:SetPoint("TOPLEFT", F.card, "TOPLEFT", 14, -(TOPY - 2 + (i - 1) * ROWH))
  r:EnableMouse(true)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07); r.hl:Hide()
  r.icon = T.Icon(r, 30); r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.qty = T.Text(r, 14, C.text); r.qty:SetJustifyH("RIGHT"); r.qty:SetJustifyV("MIDDLE"); r.qty:SetWordWrap(false)
  r.qty:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.qty:SetWidth(50)
  r.head = T.Text(r, 12, C.head); r.head:SetPoint("LEFT", r, "LEFT", 4, 0); r.head:SetWidth(200); r.head:SetWordWrap(false)
  r.sum = T.Text(r, 12, C.dim); r.sum:SetJustifyH("RIGHT"); r.sum:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.sum:SetWidth(96); r.sum:SetWordWrap(false)
  r.name = T.Text(r, 13, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -2)
  r.cost = T.Text(r, 11, C.dim); r.cost:SetWordWrap(false); r.cost:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -18); r.cost:SetWidth(210)
  -- on the list of all your characters: whose it is, and the price at the right
  r.whoIcon = T.Icon(r, 14); r.whoIcon:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -17); r.whoIcon:Hide()
  r.whoText = T.Text(r, 10, C.dim); r.whoText:SetWordWrap(false); r.whoText:SetPoint("TOPLEFT", r, "TOPLEFT", 58, -19); r.whoText:SetWidth(192)
  r.whoCost = T.Text(r, 10, C.dim); r.whoCost:SetWordWrap(false); r.whoCost:SetJustifyH("RIGHT"); r.whoCost:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -19); r.whoCost:SetWidth(58)
  r.farm = LS.FarmButton(r); r.farm:SetPoint("TOPRIGHT", r.qty, "TOPLEFT", -2, 1)
  r:SetScript("OnEnter", function(self) if self.header then return end; self.hl:Show(); ShowTip(self) end)
  r:SetScript("OnMouseUp", function(self, button)
    if self.recipe then if button == "LeftButton" and self.recipe.trainer then LS.GoLearn(self.recipe) end return end
    LS.ErrandClick(button, self.itemID, (self.need or 0) - (self.have or 0))
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:Hide()
  F.rows[i] = r
end

-- scroll bar
F.track = F.card:CreateTexture(nil, "ARTWORK"); F.track:SetWidth(4)
F.thumb = F.card:CreateTexture(nil, "OVERLAY"); F.thumb:SetWidth(4)

-- empty state
F.empty = T.Text(F.card, 13, C.dim); F.empty:SetJustifyH("CENTER"); F.empty:SetWidth(LW - 60); F.empty:SetPoint("TOP", F.card, "TOP", 0, -TOPY)

-- the right card: what you don't have to buy
local SIDE = 9
F.makeHead = T.Text(F.side, 12, C.head); F.makeHead:SetText("You make these yourself")
F.haveHead = T.Text(F.side, 12, C.head); F.haveHead:SetText("Already in your bags")
F.sideNone = T.Text(F.side, 12, C.dim); F.sideNone:SetWidth(RW - 36); F.sideNone:SetText("What you make on the way and what your bags already hold shows here.")
F.sideNone:SetPoint("TOPLEFT", F.side, "TOPLEFT", 18, -TOPY)
F.others = {}
for i = 1, SIDE do
  local r = CreateFrame("Frame", nil, F.side); r:SetSize(RW - 32, ROWH - 1); r:EnableMouse(true)
  r.icon = T.Icon(r, 28); r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.qty = T.Text(r, 13, C.text); r.qty:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.qty:SetJustifyH("RIGHT"); r.qty:SetWordWrap(false)
  r.name = T.Text(r, 13, C.text); r.name:SetPoint("LEFT", r, "LEFT", 38, 0); r.name:SetPoint("RIGHT", r.qty, "LEFT", -6, 0); r.name:SetWordWrap(false)
  r:SetScript("OnEnter", function(self) if self.itemID and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID); GameTooltip:Show() end end)
  r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  F.others[i] = r
end
-- { id, n } for what the route crafts and uses itself in this range, and for what your bags hold of its materials
local function Others(from, to)
  local make, have, seen, uses = {}, {}, {}, {}
  local maker = {}
  for _, st in ipairs(LS.route) do if st.makes then maker[st.makes] = true end end
  local function Mats(st, crafts)
    for _, m in ipairs(st.m or {}) do
      if not seen[m[1]] then seen[m[1]] = true; uses[#uses + 1] = { id = m[1], n = 0 } end
      for _, u in ipairs(uses) do if u.id == m[1] then u.n = u.n + crafts * m[2] end end
    end
  end
  for _, st in ipairs(LS.route) do
    if from < st[2] and st[1] < to then
      Mats(st, max(1, math.ceil(st[4] * LS.Share(st, from, to))))
      for _, a in ipairs(st.also or {}) do Mats(a, 0) end
    end
  end
  for _, u in ipairs(uses) do
    local h = LS.Have(u.id)
    if h > 0 then have[#have + 1] = { id = u.id, n = h } end
    if maker[u.id] and u.n - h > 0 then make[#make + 1] = { id = u.id, n = u.n - h } end
  end
  return make, have
end
local function PaintSide(from, to)
  local make, have = {}, {}
  if from and not LS.P.gather then make, have = Others(from, to) end       -- a gathering route makes nothing
  local y, used = TOPY, 0
  local function Block(head, list, most)
    head:SetShown(#list > 0)
    if #list == 0 then return end
    head:ClearAllPoints(); head:SetPoint("TOPLEFT", F.side, "TOPLEFT", 18, -y); y = y + 19
    for i = 1, min(#list, most) do
      used = used + 1
      local r, e = F.others[used], list[i]
      r.itemID = e.id
      r.icon:SetIcon(T.ItemIcon(e.id)); r.name:SetText(LS.ItemName(e.id)); r.qty:SetText("x" .. T.Commas(e.n))
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F.side, "TOPLEFT", 16, -y); r:Show()
      y = y + ROWH - 1
    end
    y = y + 8
  end
  Block(F.makeHead, make, 4)
  Block(F.haveHead, have, SIDE - 1 - min(4, #make))
  for i = used + 1, SIDE do F.others[i]:Hide() end
  F.sideNone:SetShown(used == 0)
  F.sideH = y
end

-- footer
F.totalLabel = T.Text(F, 13, C.head); F.totalLabel:SetText("Estimated cost"); F.totalLabel:SetWordWrap(false)
F.total = T.Text(F, 14, C.gold); F.total:SetWordWrap(false)
F.note = T.Text(F, 11, C.faint); F.note:SetWidth(SW - PAD * 2 - 8)
-- what you get back by selling what you make, and the net
F.backLabel = T.Text(F, 12, C.head); F.backLabel:SetText("Sell what you make"); F.backLabel:SetWordWrap(false)
F.back = T.Text(F, 12, C.good); F.back:SetWordWrap(false)
F.netLabel = T.Text(F, 12, C.head); F.netLabel:SetText("Net cost"); F.netLabel:SetWordWrap(false)
F.net = T.Text(F, 13, C.text); F.net:SetWordWrap(false)
F.backHit = CreateFrame("Frame", nil, F); F.backHit:EnableMouse(true)
F.backHit:SetScript("OnEnter", function(self)
  local b = F.backInfo
  if not (b and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  LS.Tip():AddLine("Sell what you make", 1, 1, 1)
  LS.Tip():AddLine("What the route's crafts bring back if you sell them: a vendor's price, up to the auction price after "
    .. "the auction house's 5% cut. Parts a later step uses, and tools you keep, aren't counted.", 0.8, 0.82, 0.9, true)
  local rows = {}
  for id, n in pairs(b.list or {}) do rows[#rows + 1] = { id = id, n = n, name = LS.ItemName(id) } end
  table.sort(rows, function(x, y) return x.name < y.name end)
  for i, r in ipairs(rows) do
    if i > 12 then LS.Tip():AddLine("and " .. (#rows - 12) .. " more", 0.6, 0.62, 0.7) break end
    local v, a = LS.SellPrice(r.id), LS.AuctionPrice(r.id)
    local each = math.max(v or 0, a and math.floor(a * 0.95) or 0)
    LS.Tip():AddDoubleLine(r.n .. " " .. r.name, each > 0 and LS.T.Money(each * r.n) or "no price", 0.9, 0.9, 0.9, 0.6, 0.62, 0.7)
  end
  GameTooltip:Show()
end)
F.backHit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
F.auc = T.Button(F, 190, 28, "Send to Auctionator", "primary")
F.auc.tipTitle = "Send to Auctionator"
F.auc.tipText = "Makes an Auctionator shopping list of everything here you'd buy at auction, with the amounts. "
  .. "Open the auction house and pick the list in Auctionator's Shopping tab. Items a vendor sells cheaper are left out."
T.OnClick(F.auc, function() LS.SendToAuctionator() end)
T.OnAccent(function() F.auc:Restyle(); F.scope:Restyle() end)

local function Layout()
  CARDH = max(6 * ROWH, min(VIS, #F.list) * ROWH, F.sideH or 0) + 24
  F.card:SetHeight(CARDH); F.side:SetHeight(CARDH)
  local y = HEAD + CARDH + 10
  local x = PAD + 4
  F.auc:ClearAllPoints(); F.auc:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD - 2, -y)
  T.Place(F.totalLabel, F, x, y + 6, 0); F.totalLabel:SetWidth(min(230, F.totalLabel:GetStringWidth() + 2))
  F.total:ClearAllPoints(); F.total:SetPoint("LEFT", F.totalLabel, "RIGHT", 10, 0)
  y = y + 32
  local showBack = F.backInfo ~= nil
  F.backLabel:SetShown(showBack); F.back:SetShown(showBack); F.netLabel:SetShown(showBack); F.net:SetShown(showBack)
  F.backHit:SetShown(showBack)
  if showBack then
    for i, p in ipairs({ { F.backLabel, F.back }, { F.netLabel, F.net } }) do
      p[1]:ClearAllPoints(); p[1]:SetPoint("TOPLEFT", F, "TOPLEFT", x, -y); p[1]:SetWidth(150)
      p[2]:ClearAllPoints(); p[2]:SetPoint("LEFT", p[1], "RIGHT", 6, 0); p[2]:SetWidth(SW - 210)
      if i == 1 then F.backHit:ClearAllPoints(); F.backHit:SetPoint("TOPLEFT", F, "TOPLEFT", x, -y); F.backHit:SetSize(SW - PAD * 2 - 8, 16) end
      y = y + 18
    end
    y = y + 2
  end
  if F.note:GetText() ~= "" then y = y + T.Place(F.note, F, x, y, SW - PAD * 2 - 8) end
  F:SetHeight(y + 12)
end

local function Scrollbar()
  local n = #F.list
  if n <= VIS then F.track:Hide(); F.thumb:Hide() return end
  local h = CARDH - 36
  F.track:ClearAllPoints(); F.track:SetPoint("TOPRIGHT", F.card, "TOPRIGHT", -9, -18); F.track:SetHeight(h); F.track:Show()
  F.track:SetColorTexture(C.line[1], C.line[2], C.line[3], 0.8)
  local th = max(18, h * VIS / n)
  F.thumb:ClearAllPoints(); F.thumb:SetPoint("TOPRIGHT", F.card, "TOPRIGHT", -9, -(18 + (h - th) * F.offset / (n - VIS))); F.thumb:SetHeight(th)
  local a = T.accent
  F.thumb:SetColorTexture(a[1], a[2], a[3], 0.9); F.thumb:Show()
end

local function Paint()
  Layout()
  local n = #F.list
  F.offset = max(0, min(F.offset, max(0, n - VIS)))
  for i = 1, VIS do
    local r = F.rows[i]
    local e = F.list[F.offset + i]
    if e then
      r.itemID, r.need, r.have, r.price, r.src, r.vendor = e.id, e.need, e.have, e.price, e.src, e.vendor
      r.gross, r.made, r.extras, r.recipe, r.header = e.gross, e.made, e.extras, e.recipe, e.header
      r.goes = e.goes
      r.who, r.held = e.who, e.held
      r.head:SetText(e.header or ""); r.icon:SetShown(not e.header)
      local farm = r.farm.Show_(not e.header and not e.recipe and not e.vendor and not e.who)
      r.qty:SetShown(not e.header and not e.recipe); r.sum:SetText(e.header and e.sum and e.sum > 0 and T.Money(e.sum) or "")
      r.name:SetWidth(e.recipe and LW - 76 or farm and 170 or 216)
      local who = e.who ~= nil
      r.whoIcon:SetShown(who); r.whoText:SetShown(who); r.whoCost:SetShown(who)
      r.qty:ClearAllPoints()
      r.qty:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -2)
      if e.header then
        r.name:SetText(""); r.qty:SetText(""); r.cost:SetText("")
      elseif e.recipe then
        r.icon:SetIcon((e.recipe.makes and T.ItemIcon(e.recipe.makes)) or LS.P.icon)
        r.name:SetText(e.recipe.name); r.qty:SetText("")
        r.cost:SetText(T.Paint(C.gold, e.recipe.now and "now" or ("by skill " .. e.recipe.by)) .. (e.recipe.cost and "  " .. T.Money(e.recipe.cost) or T.Paint(C.faint, e.recipe.get and "  recipe item" or "  trainer")))
      else
        r.icon:SetIcon(T.ItemIcon(e.id))
        r.name:SetText(e.name)
        r.qty:SetText("x" .. T.Commas(e.missing))
        local cost = e.cost and T.Money(e.cost) or T.Paint(C.faint, "no price")
        r.cost:SetText("")
        if not e.who then For(r.cost, e, 210) end
        r.whoCost:SetShown(true); r.whoCost:SetText(cost)
        if e.who then r.whoIcon:SetIcon(LS.ClassIcon(e.forChar)); r.whoText:SetText(e.forText) end
      end
      r:Show()
    else
      r:Hide()
    end
  end
  F.empty:SetShown(n == 0)
  Scrollbar()
end

F:SetScript("OnMouseWheel", function(_, delta) F.offset = max(0, min(max(0, #F.list - VIS), F.offset - delta)); Paint() end)

-- for the list of all your characters (ShopAll.lua)
F.Paint = Paint
function F.Rows() return floor((CARDH - 20) / 33) end
function F.SetHead(h)
  if h == HEAD then return end
  HEAD = h
  hdr:SetHeight(h)
  F.card:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -h); F.side:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -h)
end
function F.HideSide(h)
  for _, r in ipairs(F.others) do r:Hide() end
  F.makeHead:Hide(); F.haveHead:Hide(); F.sideNone:Hide()
  F.sideH = h
end

-- Why the list costs more than it did a moment ago, or nil. Compared with the least it has cost since you logged in, same range only.
local least = {}
local function WhyMore(list, to, totals)
  local key = tostring(LS.prof) .. to
  local was = least[key]
  if not was or totals.cost <= was.cost then
    was = { cost = totals.cost, miss = {}, price = {} }
    for _, e in ipairs(list) do was.miss[e.id], was.price[e.id] = e.missing, e.price end
    least[key] = was
    return
  end
  local more, prices = 0, 0
  for _, e in ipairs(list) do
    if e.price then
      local p = was.price[e.id] or e.price
      more = more + p * (e.missing - (was.miss[e.id] or 0)); prices = prices + (e.price - p) * e.missing
    end
  end
  return T.Money(totals.cost - was.cost) .. " more than before: " .. (prices > more and "auction prices changed."
    or "some crafts gave no skill point, or materials left your bags, so you need a few more.")
end

-- Recompute from bags and the current route position.
function LS.ShopUpdate()
  if not F:IsShown() then return end
  local list, from, to, totals = RangeList()
  local past = not list
  list = list or {}
  totals = totals or { cost = 0, priced = 0, unpriced = 0 }
  -- the recipes to learn lead the list: without them the materials are no use
  local learn, sooner = {}, {}
  local skill = LS.ReadSkill() or 1
  for _, e in ipairs(from > skill and not LS.P.gather and LS.RouteRecipes(skill, from) or {}) do sooner[e.key] = true end      -- listed under an earlier range
  for _, e in ipairs((past or LS.P.gather) and {} or LS.RouteRecipes(from, to)) do
    if not e.known and not sooner[e.key] then learn[#learn + 1] = e; e.now = e.by <= skill end
  end
  LS.shopLearn = learn
  -- then what the auction house has, then what a vendor sells
  F.list = {}
  local function Add(header, rows, sum)
    if #rows == 0 then return end
    F.list[#F.list + 1] = { header = header, sum = sum }
    for _, e in ipairs(rows) do F.list[#F.list + 1] = e end
  end
  local recipes, ah, vendor, ahSum, vSum = {}, {}, {}, 0, 0
  local rSum = 0
  for _, e in ipairs(learn) do recipes[#recipes + 1] = { recipe = e }; rSum = rSum + (e.cost or 0) end
  for _, e in ipairs(list) do
    if e.src == "vendor" or e.vendor and e.src ~= "auction" and not e.price then vendor[#vendor + 1] = e; vSum = vSum + (e.cost or 0)
    else ah[#ah + 1] = e; ahSum = ahSum + (e.cost or 0) end
  end
  Add("Recipes to learn", recipes, rSum); Add("Auction house", ah, ahSum); Add("Trade supply vendor", vendor, vSum)
  PaintSide(not past and from, to)
  if past then F.sideNone:Hide() end
  F.sub:SetText((LS.PROFNAME or "") .. "   ·   skill " .. floor(from) .. " to " .. to .. "   ·   minus bags and bank")
  if LS.state and not LS.state.gather then F.road:Update(LS.state) end
  F.scope:Select(Range())
  F.empty:SetText(past and "You're past this range already." or LS.P.gather and "Nothing to buy." or "Nothing to buy.\nYou already own every material for this range.")
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  F.auc:SetOff(not (api and api.CreateShoppingList) or #list == 0)
  local b = totals.back
  F.backInfo = nil
  if #list > 0 and totals.priced > 0 and b and (b.vendor > 0 or b.auction > 0) then
    F.backInfo = b
    local parts = {}
    if b.vendor > 0 then parts[#parts + 1] = LS.T.Money(b.vendor) .. T.Paint(C.faint, " at a vendor") end
    if b.auction > b.vendor then parts[#parts + 1] = T.Paint(C.faint, "up to ") .. LS.T.Money(b.auction) .. T.Paint(C.faint, " at auction") end
    F.back:SetText(table.concat(parts, T.Paint(C.faint, "  ·  ")))
    F.net:SetText(LS.Net(totals.cost + rSum, b))
  end
  if #list == 0 then
    F.total:SetText(""); F.totalLabel:SetText(past and "" or "All set")
    F.note:SetText("")
  elseif totals.source or totals.vendor then
    F.totalLabel:SetText(totals.unpriced > 0 and "Estimated cost (priced items)" or "Estimated cost")
    F.total:SetText(totals.priced > 0 and T.Money(totals.cost + rSum) or T.Paint(C.faint, "no prices yet"))
    if totals.unpriced > 0 then
      F.note:SetText(totals.unpriced .. (totals.unpriced == 1 and " item has" or " items have") .. " no price yet and " .. (totals.unpriced == 1 and "is" or "are") .. " not in this total. "
        .. "Check prices at an auction house, or visit a vendor that sells them.")
    else
      F.note:SetText("Prices: " .. (totals.source and (totals.source == "LevelSmith" and "your latest check at the auction house" or totals.source .. " (your latest scan)") or "")
        .. ((totals.source and totals.vendor) and ", and " or "")
        .. (totals.vendor and "vendor prices" or "") .. "." .. (rSum > 0 and " The recipes to buy are included." or ""))
    end
    local why = WhyMore(list, to, totals)
    if why then F.note:SetText(why) end
  else
    F.totalLabel:SetText("Estimated cost")
    F.total:SetText(T.Paint(C.faint, "unknown"))
    F.note:SetText("No prices yet. Go to an auction house and click Check prices on LevelSmith's card. LevelSmith never guesses prices.")
  end
  Paint()
end

-- Send to Auctionator: one shopping list ("LevelSmith <profession>") with an exact search and the amount for every item you'd buy
-- at auction. Uses Auctionator's own add-on API (Auctionator.API.v1); anything it doesn't accept is reported, never guessed around.
local function AucAPI() return Auctionator and Auctionator.API and Auctionator.API.v1 end
function LS.AuctionatorListName() return "LevelSmith " .. tostring(LS.PROFNAME or "") end
function LS.SendToAuctionator()
  if not LS.ShopForAll() and LS.NoRecipes() then return false end
  local api = AucAPI()
  if not (api and api.CreateShoppingList) then
    LS.Say("install Auctionator to send this list to the auction house.") return false
  end
  local list = RangeList() or {}
  local terms, vendor = {}, 0
  for _, e in ipairs(list) do
    if e.src == "vendor" then vendor = vendor + 1
    elseif e.missing > 0 then
      local str
      if api.ConvertToSearchString then
        local ok, r = pcall(api.ConvertToSearchString, "LevelSmith", { searchString = e.name, isExact = true, quantity = e.missing })
        if ok and type(r) == "string" and r ~= "" then str = r end
      end
      terms[#terms + 1] = str or ('"' .. e.name .. '"')
    end
  end
  for _, e in ipairs(LS.shopLearn or {}) do                    -- recipes that are for sale there, one each
    if e.auction then
      local name, str = LS.ItemName(e.sheet), nil
      if api.ConvertToSearchString then
        local ok, r = pcall(api.ConvertToSearchString, "LevelSmith", { searchString = name, isExact = true, quantity = 1 })
        if ok and type(r) == "string" and r ~= "" then str = r end
      end
      terms[#terms + 1] = str or ('"' .. name .. '"')
    end
  end
  if #terms == 0 then
    LS.Say(vendor > 0 and "nothing to buy at auction: the rest is cheaper from vendors." or "nothing to buy: you own everything for this range.")
    return false
  end
  local name = LS.AuctionatorListName()
  local ok, err = pcall(api.CreateShoppingList, "LevelSmith", name, terms)
  if not ok then
    LS.Say("Auctionator didn't take the list (" .. tostring(err):match("^[^\n]*") .. "). Try again after the auction house has loaded.")
    return false
  end
  LS.Say("sent " .. #terms .. " items to Auctionator as the shopping list \"" .. name .. "\". At the auction house, open Auctionator's Shopping tab and pick it."
    .. (vendor > 0 and (" " .. vendor .. " vendor items left out: buy those from a trade supply vendor.") or ""))
  return true
end

function LS.ToggleShop()
  if not LS.ShopForAll() and LS.NoRecipes() then return end
  if F:IsShown() then F:Hide() else
    F.offset, F.range = 0, nil
    F:Show()
    LS.ShopUpdate()
  end
end

F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("shopfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- Plain chat version (/ls shop chat).
