-- Shopping list window: what to learn and buy for one skill range (1-75, 75-150, 150-225, 225-300) or for the whole route,
-- minus bags and bank, with real auction prices when Auctionator has them. Scroll with the mouse wheel; Esc closes it.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min = math.floor, math.max, math.min

local ROWH, VIS, MINROWS = 26, 14, 4
local SW = 440
local HEAD = 92

local F = T.Box(UIParent, "LevelSmithShopFrame")
LS.shopFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:EnableMouseWheel(true)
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
F.title = T.Text(hdr, 15, C.text); F.title:SetText("Shopping list")
F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13)
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false)
F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33); F.sub:SetWidth(SW - 32)
F.close = T.IconButton(hdr, 20, "close", "Close")
F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
-- F.range: the range shown, 5 = all of them; nil = the one your skill is in, which moves on with you
local ALL = 5
F.scope = T.Segmented(hdr, { "1-75", "75-150", "150-225", "225-300", "All" }, SW - 32, 22, function(i)
  F.range = i
  LS.DB().shopScope = (i == ALL) and "all" or "rank"              -- material tooltips and farming follow it (Farm.lua)
  F.offset = 0
  LS.ShopUpdate()
end)
F.scope:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -56)
local function Range() return F.range or LS.RangeOf(LS.ReadSkill() or 1) end
-- list, from, to, totals of the range shown; no list when your skill is past it
local function RangeList()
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
F.rule = T.Hairline(F)
F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

-- rows
local function ShowTip(row)
  if row.recipe then
    local e = row.recipe
    T.ShowTip(row, "ANCHOR_RIGHT", e.name, (e.now and "Your route needs it now. " or ("Your route needs it by skill " .. e.by .. ". ")) .. LS.LearnText(e)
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
  LS.AddErrandTip(row)
  if LS.AddFarmTip and not row.vendor then LS.AddFarmTip(GameTooltip, row.itemID) end
  if row.vendor and row.src ~= "vendor" then
    LS.Tip():AddLine("Usually sold by trade supply vendors, often cheaper than the auction house. Open a vendor that sells it "
      .. "and LevelSmith uses the price that vendor asks.", 0.6, 0.62, 0.7, true)
  end
  GameTooltip:Show()
end

F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Frame", nil, F)
  r:SetSize(SW - 24, ROWH)
  r:EnableMouse(true)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.icon = T.Icon(r, 18); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetJustifyV("MIDDLE"); r.name:SetWordWrap(false)
  r.name:SetPoint("LEFT", r, "LEFT", 32, 0); r.name:SetWidth(176)
  r.qty = T.Text(r, 12, C.text); r.qty:SetJustifyH("RIGHT"); r.qty:SetJustifyV("MIDDLE")
  r.qty:SetPoint("LEFT", r, "LEFT", 212, 0); r.qty:SetWidth(54)
  r.head = T.Text(r, 10, C.faint); r.head:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 6, 5); r.head:SetWidth(SW - 60)
  r.cost = T.Text(r, 12, C.dim); r.cost:SetJustifyH("RIGHT"); r.cost:SetJustifyV("MIDDLE")
  r.cost:SetPoint("RIGHT", r, "RIGHT", -8, 0); r.cost:SetWidth(96)
  r.farm = LS.FarmButton(r); r.farm:SetPoint("LEFT", r, "LEFT", 164, 0)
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
F.track = F:CreateTexture(nil, "ARTWORK"); T.Fill(F.track, C.line); F.track:SetWidth(3)
F.thumb = F:CreateTexture(nil, "OVERLAY"); F.thumb:SetWidth(3)

-- empty state
F.empty = T.Text(F, 12, C.dim); F.empty:SetJustifyH("CENTER")
F.empty:SetWidth(SW - 60)

-- footer
F.rule2 = T.Hairline(F)
F.totalLabel = T.Text(F, 10, C.faint); F.totalLabel:SetText("Estimated cost")
F.total = T.Text(F, 16, C.gold); F.total:SetJustifyH("RIGHT")
F.note = T.Text(F, 10, C.faint); F.note:SetWidth(SW - 32)
-- what you get back by selling what you make, and the net
F.backLabel = T.Text(F, 10, C.faint); F.backLabel:SetText("Sell what you make")
F.back = T.Text(F, 12, C.good); F.back:SetJustifyH("RIGHT")
F.netLabel = T.Text(F, 10, C.faint); F.netLabel:SetText("Net cost")
F.net = T.Text(F, 14, C.text); F.net:SetJustifyH("RIGHT")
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
F.print = T.Button(F, 100, 24, "Print to chat")
T.OnClick(F.print, function() LS.PrintShop() end)
F.auc = T.Button(F, 150, 24, "Send to Auctionator", "primary")
F.auc.tipTitle = "Send to Auctionator"
F.auc.tipText = "Makes an Auctionator shopping list of everything here you'd buy at auction, with the amounts. "
  .. "Open the auction house and pick the list in Auctionator's Shopping tab. Items a vendor sells cheaper are left out."
T.OnClick(F.auc, function() LS.SendToAuctionator() end)
F.done = T.Button(F, 90, 24, "Close")
T.OnClick(F.done, function() F:Hide() end)
T.OnAccent(function() F.auc:Restyle(); F.scope:Restyle() end)

local function Layout()
  local n = #F.list
  local rowsShown = max(MINROWS, min(VIS, n))
  if n == 0 then rowsShown = 3 end
  local listH = rowsShown * ROWH
  local fy = HEAD + listH + 8
  F.rule2:ClearAllPoints()
  F.rule2:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -fy); F.rule2:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -fy)
  F.totalLabel:ClearAllPoints(); F.totalLabel:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(fy + 12))
  F.total:ClearAllPoints(); F.total:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -(fy + 8))
  local ny = fy + 36
  local showBack = F.backInfo ~= nil
  F.backLabel:SetShown(showBack); F.back:SetShown(showBack); F.netLabel:SetShown(showBack); F.net:SetShown(showBack)
  F.backHit:SetShown(showBack)
  if showBack then
    F.backLabel:ClearAllPoints(); F.backLabel:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(fy + 36))
    F.back:ClearAllPoints(); F.back:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -(fy + 34))
    F.netLabel:ClearAllPoints(); F.netLabel:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(fy + 58))
    F.net:ClearAllPoints(); F.net:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -(fy + 55))
    F.backHit:ClearAllPoints(); F.backHit:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -(fy + 30)); F.backHit:SetSize(SW - 24, 22)
    ny = fy + 82
  end
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -ny)
  local noteH = (F.note:GetText() ~= "") and F.note:GetStringHeight() or 0
  local by = ny + noteH + (noteH > 0 and 10 or 2)
  F.print:Hide()                                                   -- the list lives here; chat printing stays a command
  F.auc:ClearAllPoints(); F.auc:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -by)
  F.done:ClearAllPoints(); F.done:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -by)
  F:SetHeight(by + 24 + 16)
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
  for i = 1, VIS do
    local r = F.rows[i]
    local e = (i <= rowsShown) and F.list[F.offset + i] or nil
    if e then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -(HEAD + (i - 1) * ROWH))
      r.itemID, r.need, r.have, r.price, r.src, r.vendor = e.id, e.need, e.have, e.price, e.src, e.vendor
      r.gross, r.made, r.extras, r.recipe, r.header = e.gross, e.made, e.extras, e.recipe, e.header
      r.head:SetText(e.header or ""); r.icon:SetShown(not e.header)
      local farm = r.farm.Show_(not e.header and not e.recipe and not e.vendor)
      r.name:SetWidth(e.recipe and 230 or farm and 128 or 176); r.cost:SetWidth(e.recipe and 150 or 96)
      if e.header then
        r.name:SetText(""); r.qty:SetText(""); r.cost:SetText("")
      elseif e.recipe then
        r.icon:SetIcon((e.recipe.makes and T.ItemIcon(e.recipe.makes)) or LS.P.icon)
        r.name:SetText(e.recipe.name); r.qty:SetText("")
        r.cost:SetText(T.Paint(C.gold, e.recipe.now and "now" or ("by skill " .. e.recipe.by)) .. T.Paint(C.faint, e.recipe.get and "  recipe item" or "  trainer"))
      else
        r.icon:SetIcon(T.ItemIcon(e.id))
        r.name:SetText(e.name .. (e.vendor and T.Paint(C.faint, "  vendor") or ((F.farmOK or {})[e.id] and not farm and T.Paint(C.good, "  farm") or "")))
        r.qty:SetText("x" .. T.Commas(e.missing))
        r.cost:SetText(e.cost and T.Money(e.cost) or T.Paint(C.faint, "no price"))
      end
      r:Show()
    else
      r:Hide()
    end
  end
  F.empty:SetShown(n == 0)
  Scrollbar(rowsShown)
end

local function Scroll(delta)
  local n = #F.list
  local rowsShown = max(MINROWS, min(VIS, n))
  F.offset = max(0, min(max(0, n - rowsShown), F.offset - delta))
  Paint()
end
F:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)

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
  for _, e in ipairs(from > skill and LS.RouteRecipes(skill, from) or {}) do sooner[e.key] = true end      -- listed under an earlier range
  for _, e in ipairs(past and {} or LS.RouteRecipes(from, to)) do
    if not e.known and not sooner[e.key] then learn[#learn + 1] = e; e.now = e.by <= skill end
  end
  F.list = list
  if #learn > 0 then
    F.list = { { header = "Recipes to learn" } }
    for _, e in ipairs(learn) do F.list[#F.list + 1] = { recipe = e } end
    if #list > 0 then F.list[#F.list + 1] = { header = "Materials" } end
    for _, e in ipairs(list) do F.list[#F.list + 1] = e end
  end
  F.farmOK = {}                                                    -- materials you can farm yourself get a "farm" tag
  for _, m in ipairs(LS.FarmPlan and LS.FarmPlan(nil, list) or {}) do if m.ok then F.farmOK[m.id] = true end end
  F.sub:SetText((LS.PROFNAME or "") .. "   ·   skill " .. floor(from) .. " to " .. to .. "   ·   minus bags and bank")
  F.scope:Select(Range())
  F.empty:SetText(past and "You're past this range already." or "Nothing to buy.\nYou already own every material for this range.")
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
    F.net:SetText(LS.Net(totals.cost, b))
  end
  if #list == 0 then
    F.total:SetText(""); F.totalLabel:SetText("All set")
    F.note:SetText("")
  elseif totals.source or totals.vendor then
    F.totalLabel:SetText(totals.unpriced > 0 and "Estimated cost (priced items)" or "Estimated cost")
    F.total:SetText(totals.priced > 0 and T.Money(totals.cost) or T.Paint(C.faint, "no prices yet"))
    if totals.unpriced > 0 then
      F.note:SetText(totals.unpriced .. (totals.unpriced == 1 and " item has" or " items have") .. " no price yet and " .. (totals.unpriced == 1 and "is" or "are") .. " not in this total. "
        .. (totals.source and "Scan the auction house with Auctionator" or "Install Auctionator and scan the auction house") .. ", or visit a vendor that sells them.")
    else
      F.note:SetText("Prices: " .. (totals.source and (totals.source .. " (your latest scan)") or "")
        .. ((totals.source and totals.vendor) and ", and " or "")
        .. (totals.vendor and "vendor prices" or "") .. ". Items marked vendor are usually sold by trade supply vendors.")
    end
  else
    F.totalLabel:SetText("Estimated cost")
    F.total:SetText(T.Paint(C.faint, "unknown"))
    F.note:SetText("Install Auctionator and scan the auction house to see real prices here. LevelSmith never guesses prices.")
  end
  Paint()
end

-- Send to Auctionator: one shopping list ("LevelSmith <profession>") with an exact search and the amount for every item you'd buy
-- at auction. Uses Auctionator's own add-on API (Auctionator.API.v1); anything it doesn't accept is reported, never guessed around.
local function AucAPI() return Auctionator and Auctionator.API and Auctionator.API.v1 end
function LS.AuctionatorListName() return "LevelSmith " .. tostring(LS.PROFNAME or "") end
function LS.SendToAuctionator()
  if LS.NoRecipes() then return false end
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
  if LS.NoRecipes() then return end
  if F:IsShown() then F:Hide() else
    F.offset, F.range = 0, nil
    F:Show()
    LS.ShopUpdate()
  end
end

F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("shopfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- Plain chat version (/ls shop chat).
