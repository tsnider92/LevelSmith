-- LevelSmith's own auction prices (desktop only), for players without Auctionator or TradeSkillMaster. A card beside the auction house
-- looks up just the items your professions use, about 100 at a time, instead of reading the whole house: a few seconds, no full scan,
-- and none of the work that makes one stutter. It never buys, bids or posts.
--   C_AuctionHouse.SearchForItemKeys   the lowest price of up to 100 items at once (more may disconnect you, says warcraft.wiki.gg)
--   C_AuctionHouse.SendSearchQuery     the single offers of one material, for what the amount you need really costs
-- What the materials of your routes cost is kept for the last days, whoever the prices come from, so the card can say when one is cheap.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local BATCH, STALE, DAYS = 100, 14, 10                        -- items a request; days a price counts; days kept to compare with
local WAIT, TRIES = 8, 3                                      -- seconds for an answer; tries in a row before giving up
local function Now() return time and time() or 0 end
local function Day() return floor(Now() / 86400) end
local function Others() return LS.PriceSource and LS.OtherPrices and LS.OtherPrices() end

-- What is kept, for each realm and faction ----------------------------------------------------------------------------
-- { at = last check, p = { [item] = copper each }, d = { [item] = day seen }, h = { [item] = "day:price,..." } }
local function Book(make)
  local db = LS.DB()
  local key = tostring(GetRealmName and GetRealmName() or "?") .. "|" .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?")
  if not (db.ah and db.ah[key]) then
    if not make then return nil end
    db.ah = db.ah or {}; db.ah[key] = {}
  end
  local b = db.ah[key]
  b.p, b.d, b.h = b.p or {}, b.d or {}, b.h or {}
  return b
end
function LS.OwnPrice(id)
  local b = Book()
  local p = b and b.p[id]
  return p and Day() - (b.d[id] or 0) <= STALE and p or nil
end
function LS.OwnPrices() local b = Book(); return b and b.at and Day() - floor(b.at / 86400) <= STALE and true or false end
function LS.OwnPriceDays() local b = Book(); return b and b.at and floor((Now() - b.at) / 86400) or nil end
local function Keep(b, id, price)
  price = floor(price + 0.5)
  if price > 0 then b.p[id], b.d[id] = price, Day() end
end

-- The items worth asking for: what your own professions use and make first, then the rest --------------------------------
local wanted, order
local function Wanted()
  if wanted then return wanted, order end
  wanted, order = {}, {}
  local function Add(id, gear)
    if type(id) == "number" and id > 0 and not wanted[id] then wanted[id] = gear and 2 or 1; order[#order + 1] = id end
  end
  local mine, profs = {}, {}
  for _, c in ipairs(LS.MyCrafts()) do mine[c.key] = true; profs[#profs + 1] = c.key end
  for prof in pairs(LS.EarnWares()) do if not mine[prof] then profs[#profs + 1] = prof end end
  local study = LS.StudyData()
  for pass = 1, 2 do                                          -- materials of everything before what is made of them
    for _, prof in ipairs(profs) do
      local gear = {}
      for _, s in ipairs(study[prof] or {}) do gear[s.rid] = true end
      for _, r in pairs(LS.EarnWares()[prof] or {}) do
        if pass == 1 then for _, m in ipairs(r.mats) do Add(m[1]) end
        else Add(r.item, gear[r.rid]); if not r.bound then Add(r.sheet) end end
      end
    end
    if pass == 1 then for id in pairs(LS.FARM) do Add(id) end end
  end
  return wanted, order
end
LS.ScanItems = Wanted
local function Forget() wanted, order = nil, nil end          -- a new profession changes the order

-- Days gone by --------------------------------------------------------------------------------------------------------
local function Split(s)
  local t = {}
  for d, p in (s or ""):gmatch("(%d+):(%d+)") do t[#t + 1] = { tonumber(d), tonumber(p) } end
  return t
end
-- Once a visit: today's price of the materials your routes use
local function Write()
  local b, day = Book(true), Day()
  for _, c in ipairs(LS.MyCrafts()) do
    for _, r in pairs(LS.EarnWares()[c.key] or {}) do
      for _, m in ipairs(r.mats) do
        local id = m[1]
        local p = not LS.IsVendorItem(id) and LS.AuctionPrice(id)
        if p and (Others() or b.d[id] == day) then            -- only prices seen today count as today's
          local t = Split(b.h[id])
          if t[#t] and t[#t][1] == day then t[#t] = nil end
          t[#t + 1] = { day, floor(p) }
          while #t > DAYS do table.remove(t, 1) end
          for i, e in ipairs(t) do t[i] = e[1] .. ":" .. e[2] end
          b.h[id] = table.concat(t, ",")
        end
      end
    end
  end
end
-- What a material usually costs: the middle one of the earlier days, from three days on
function LS.UsualPrice(id)
  local b, day, t = Book(), Day(), {}
  for _, e in ipairs(Split(b and b.h[id])) do if e[1] < day and day - e[1] <= 45 then t[#t + 1] = e[2] end end
  if #t < 3 then return nil end
  table.sort(t)
  return t[floor((#t + 1) / 2)]
end
-- Materials the rest of your route to 300 needs that cost a quarter less than usual today: { id, need, price, usual, saves }, best first
function LS.GoodBuys()
  local out = {}
  if LS.P.gather then return out end
  local skill = LS.ReadSkill()
  if not skill or skill >= LS.TOTAL then return out end
  for _, e in ipairs((LS.ShopList(LS.prof, floor(skill), LS.TOTAL))) do
    local p, usual = LS.AuctionPrice(e.id), LS.UsualPrice(e.id)
    if p and usual and e.missing > 0 and p <= usual * 0.75 and not LS.IsVendorItem(e.id) then
      local saves = (usual - p) * e.missing
      if saves >= 2000 then out[#out + 1] = { id = e.id, name = e.name, need = e.missing, price = p, usual = usual, saves = saves } end
    end
  end
  table.sort(out, function(x, y) if x.saves ~= y.saves then return x.saves > y.saves end return x.id < y.id end)
  return out
end

-- Asking the auction house ----------------------------------------------------------------------------------------------
local job
local AH = setmetatable({}, { __index = function(_, k) return C_AuctionHouse and C_AuctionHouse[k] end })
local Step
local function Later(sec, fn) local j = job; C_Timer.After(sec, function() if job == j and j then fn(j) end end) end
local function Ready() return not AH.IsThrottledMessageSystemReady or AH.IsThrottledMessageSystemReady() end
local function Sorts() return { { sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0, reverseSort = false } } end

local function End(why)
  local j = job
  job = nil
  if not j then return end
  if j.got > 0 then
    local b = Book(true)
    b.at = Now()
    if LS.EnchantNeedsReset then LS.EnchantNeedsReset() end
    pcall(Write)
  end
  LS.scanEnd = { why = why, got = j.got, full = why == "done" }
  LS.ScanCard()
  if j.got > 0 then LS.Refresh() end
end
LS.ScanEnd = End

-- The answer to a request: at most a page of results, and it may be somebody else's search
local function Take(j, list)
  local b, foreign = Book(true), 0
  for _, r in ipairs(list) do
    local id = r.itemKey and r.itemKey.itemID
    if id and j.now[id] then
      if type(r.minPrice) == "number" and r.minPrice > 0 and (r.totalQuantity or 1) > 0 then
        local old = j.seen[id]
        if not old then j.got = j.got + 1 end
        if not old or r.minPrice < old then j.seen[id] = r.minPrice; Keep(b, id, r.minPrice) end
      end
    else foreign = foreign + 1 end
  end
  return foreign == 0 or foreign < #list
end
local function Answered(j)
  j.asked, j.fails = nil, 0
  j.at = j.at + 1
  LS.ScanCard()
  Later(0.05, Step)
end
local function Failed(j)
  j.asked = nil
  j.fails = j.fails + 1
  if j.fails >= TRIES then return End("stuck") end
  Later(1.5 * j.fails, Step)
end
local function Asked(j)
  j.asked = (j.serial or 0) + 1
  j.serial = j.asked
  local mine = j.asked
  Later(j.deep and 3 or WAIT, function() if j.asked == mine then if j.deep then Answered(j) else Failed(j) end end end)
end

local function Deep(j)                                        -- what the amount you need costs, one material at a time
  local e = j.deep[j.at]
  if not e then return End("done") end
  j.item = e
  Asked(j)
  if not pcall(AH.SendSearchQuery, AH.MakeItemKey(e.id), Sorts(), true) then End("done") end
end
function Step(j)
  if j.asked then return end
  if not Ready() then return Later(0.3, Step) end
  if j.deep then return Deep(j) end
  local batch = j.list[j.at]
  if not batch then
    j.deep, j.at = {}, 1
    if not LS.P.gather and (LS.PDB().maxSkill or 0) > 0 then
      for _, e in ipairs((LS.ShopList(LS.prof, floor(LS.ReadSkill() or 1), LS.TOTAL))) do
        if j.seen[e.id] and e.missing > 1 and not LS.IsVendorItem(e.id) and #j.deep < 30 then j.deep[#j.deep + 1] = { id = e.id, need = e.missing } end
      end
    end
    return Step(j)
  end
  j.now = {}
  local keys = {}
  for _, k in ipairs(batch) do j.now[k[1]] = true; keys[#keys + 1] = AH.MakeItemKey(k[1], k[2]) end
  Asked(j)
  if not pcall(AH.SearchForItemKeys, keys, Sorts()) then End("stuck") end
end

function LS.StartScan()
  if job or not (AH.SearchForItemKeys and AH.MakeItemKey and AH.GetBrowseResults) then return false end
  Forget()
  local want, ids = Wanted()
  local keys = {}
  for _, id in ipairs(ids) do
    keys[#keys + 1] = { id, 0 }
    if want[id] == 2 then                                     -- gear is listed under its item level
      local ok, level = pcall(C_Item.GetDetailedItemLevelInfo, id)
      if ok and type(level) == "number" and level > 0 then keys[#keys + 1] = { id, level } end
    end
  end
  job = { list = {}, at = 1, seen = {}, got = 0, fails = 0, now = {} }
  for i, k in ipairs(keys) do
    local n = ceil(i / BATCH)
    job.list[n] = job.list[n] or {}
    table.insert(job.list[n], k)
  end
  LS.scanEnd = nil
  LS.ScanCard()
  Step(job)
  return true
end
function LS.ScanShare() return job and (job.deep and 0.8 + 0.2 * (job.at - 1) / max(1, #job.deep) or 0.8 * (job.at - 1) / max(1, #job.list)) or nil end

local function Commodity(j, id)
  if not (j.asked and j.deep and j.item and j.item.id == id) then return end
  local left, sum = j.item.need, 0
  for i = 1, min(AH.GetNumCommoditySearchResults(id) or 0, 500) do
    local r = AH.GetCommoditySearchResultInfo(id, i)
    if not r then break end
    local n = min(left, r.quantity or 0)
    sum, left = sum + n * (r.unitPrice or 0), left - n
    if left <= 0 then break end
  end
  local got = j.item.need - left
  if got > 0 and sum > 0 then Keep(Book(true), id, sum / got) end
  Answered(j)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE",
  "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, a)
  local j = job
  if e == "AUCTION_HOUSE_SHOW" then
    LS.ahOpen, LS.scanEnd = true, nil
    LS.scanFrame.closed = nil
    C_Timer.After(0.3, function() if LS.ahOpen then if Others() then pcall(Write) end LS.ScanCard() end end)
  elseif e == "AUCTION_HOUSE_CLOSED" then
    LS.ahOpen = nil
    if j then End("closed") end
    LS.scanFrame:Hide()
  elseif e == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    if not (j and j.asked and not j.deep) then return end
    local list = e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and a or AH.GetBrowseResults()
    if type(list) ~= "table" or not Take(j, list) and #list > 0 then return end
    if AH.HasFullBrowseResults and not AH.HasFullBrowseResults() and (j.pages or 0) < 5 then
      j.pages = (j.pages or 0) + 1
      Asked(j)
      pcall(AH.RequestMoreBrowseResults)
      return
    end
    j.pages = nil
    Answered(j)
  elseif e == "AUCTION_HOUSE_BROWSE_FAILURE" or e == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
    if j and j.asked then if j.deep then Answered(j) else Failed(j) end end
  elseif e == "COMMODITY_SEARCH_RESULTS_UPDATED" then if j then Commodity(j, a) end
  elseif e == "ITEM_SEARCH_RESULTS_UPDATED" then
    if j and j.asked and j.deep and type(a) == "table" and j.item and a.itemID == j.item.id then Answered(j) end      -- not sold by the piece: keep the lowest price
  end
end)

-- Disenchant.lua is shared and only knows Auctionator
local Verdict = LS.DisenchantVerdict
function LS.DisenchantVerdict(v)
  local text, color = Verdict(v)
  return type(text) == "string" and text:gsub("scan the auction house with Auctionator", "check prices at an auction house") or text, color
end

-- The card ----------------------------------------------------------------------------------------------------------------
local W, ROWH, VIS = 286, 34, 5
local F = T.Box(UIParent, "LevelSmithPrices")
LS.scanFrame = F
F:SetWidth(W); F:SetFrameStrata("HIGH"); F:SetClampedToScreen(true); F:EnableMouse(true); F:SetMovable(true)
F:RegisterForDrag("LeftButton"); F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
T.Skin(F, C.bg, C.border, true)
F:Hide()
F.title = T.Text(F, 13, C.text); F.title:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -11); F.title:SetText("Auction prices")
F.close = T.IconButton(F, 18, "close", "Close", "It comes back the next time you open the auction house.")
T.CloseOnStrip(F)
T.OnClick(F.close, function() F.closed = true; F:Hide() end)
F.note = T.Text(F, 11, C.dim); F.note:SetWidth(W - 24)
F.bar = F:CreateTexture(nil, "ARTWORK"); T.Fill(F.bar, C.line); F.bar:SetSize(W - 24, 6)
F.fill = F:CreateTexture(nil, "OVERLAY"); F.fill:SetHeight(6); F.fill:SetPoint("LEFT", F.bar, "LEFT", 0, 0)
F.go = T.Button(F, W - 24, 26, "Check prices", "primary")
F.shop = T.Button(F, W - 24, 24, "Shopping list")
F.head = T.Text(F, 12, C.good); F.head:SetWidth(W - 24); F.head:SetText("Cheaper than usual today")
T.OnAccent(function() F.go:Restyle(); F.shop:Restyle() end)
T.OnClick(F.go, function() if job then End("stopped") else LS.StartScan() end end)
T.OnClick(F.shop, function() LS.OpenPage("shop") end)
F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Frame", nil, F)
  r:SetSize(W - 12, ROWH); r:EnableMouse(true)
  r.icon = T.Icon(r, 22); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetWidth(170); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -4)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(226); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -19)
  r.cost = T.Text(r, 11, C.dim); r.cost:SetWordWrap(false); r.cost:SetJustifyH("RIGHT"); r.cost:SetWidth(62); r.cost:SetPoint("TOPRIGHT", r, "TOPRIGHT", -6, -5)
  r:SetScript("OnEnter", function(self)
    local v = self.v
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    LS.Tip():AddLine(v.name, 1, 1, 1)
    LS.Tip():AddDoubleLine("Today", T.Money(v.price), 0.8, 0.82, 0.9, 1, 1, 1)
    LS.Tip():AddDoubleLine("Usually", T.Money(v.usual), 0.8, 0.82, 0.9, 1, 1, 1)
    LS.Tip():AddDoubleLine("Your route still needs", T.Commas(v.need), 0.8, 0.82, 0.9, 1, 1, 1)
    LS.Tip():AddLine("Buying all of it now saves about " .. T.Money(v.saves) .. ".", 0.38, 0.84, 0.52, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() T.HideTip() end)
  r:Hide(); F.rows[i] = r
end

local function Note()
  local e = LS.scanEnd
  if job then return "Looking up what your professions use. Keep the auction house open." end
  if e and e.why == "stuck" then
    return T.Paint(C.warn, "The auction house stopped answering. " .. (e.got > 0 and "LevelSmith keeps the prices it got. " or "") .. "Try again in a minute.")
  end
  if e and e.why == "stopped" then return e.got > 0 and "Stopped. LevelSmith keeps the prices it got." or "Stopped." end
  if e and e.full then return e.got > 0 and T.Paint(C.good, "Found " .. T.Commas(e.got) .. " prices.") .. " Every page uses them now." or "Nothing LevelSmith uses is for sale right now." end
  local days = LS.OwnPriceDays()
  if not days then return "One click, and LevelSmith knows what your route costs here. It takes a few seconds and buys nothing." end
  return days == 0 and "Your prices are from today." or days == 1 and "Your prices are a day old." or T.Paint(days >= 3 and C.warn or C.dim, "Your prices are " .. days .. " days old.")
end
function LS.ScanCard()
  if not LS.ahOpen or F.closed then F:Hide() return end
  local other = Others()
  local buys = not job and LS.GoodBuys() or {}
  if not AH.SearchForItemKeys or other and #buys == 0 then F:Hide() return end          -- with Auctionator or TradeSkillMaster only good news shows
  local y = 34
  F.note:SetShown(not other); F.go:SetShown(not other)
  F.bar:SetShown(job and true or false); F.fill:SetShown(job and true or false)
  if not other then
    F.note:SetText(Note())
    F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
    y = y + (F.note:GetStringHeight() or 14) + 10
    if job then
      F.bar:ClearAllPoints(); F.bar:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
      F.fill:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1); F.fill:SetWidth(max(1, (W - 24) * LS.ScanShare()))
      y = y + 14
    end
    F.go:SetLabel(job and "Stop" or "Check prices")
    F.go:ClearAllPoints(); F.go:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
    y = y + 26 + 10
  end
  F.head:SetShown(#buys > 0)
  if #buys > 0 then
    F.head:ClearAllPoints(); F.head:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); y = y + 20
  end
  for i, r in ipairs(F.rows) do
    local v = buys[i]
    r:SetShown(v and true or false)
    if v then
      r.v = v
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 6, -y); y = y + ROWH
      r.icon:SetIcon(T.ItemIcon(v.id)); r.icon:SetBorder(C.border)
      r.name:SetText(v.name)
      r.info:SetText("your route needs " .. T.Commas(v.need) .. ", " .. T.Money(v.price) .. " each")
      r.cost:SetText(T.Paint(C.good, "-" .. floor((1 - v.price / v.usual) * 100 + 0.5) .. "%"))
    end
  end
  local shop = not job and (#buys > 0 or LS.OwnPrices()) and not LS.P.gather
  F.shop:SetShown(shop and true or false)
  if shop then F.shop:ClearAllPoints(); F.shop:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -(y + 4)); y = y + 4 + 24 + 10 end
  F:SetHeight(y + 4)
  if not F:IsShown() then
    F:ClearAllPoints()
    local ah = AuctionHouseFrame
    if ah and ah:IsShown() then F:SetPoint("TOPLEFT", ah, "TOPRIGHT", 6, -12) else F:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80) end
    F:Show()
  end
end
