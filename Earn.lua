-- The Earn gold page (desktop only): what to make and sell once a profession is up, and on the way there. For every recipe you know it takes
-- the materials at today's prices and what the result brings: at auction after the house's 5% cut, or from a vendor, whichever is more.
--   You can make    your own recipes, best profit first
--   Your alts       the same for your other characters' recipes
--   Worth learning  recipes you don't know that you could buy or be taught, and how many crafts pay them back
--   Gather          materials you can gather now, by what one of them brings
-- Prices are yours (Auctionator, TradeSkillMaster, vendors you visited); without one a recipe isn't listed. Recipes and materials: Wares.lua.
--   LS.EarnPlan(tab)  the list behind a tab    LS.EarnBest()  your best craft now, for the guide's finished card
local _, LS = ...
local T = LS.T
local C = T.C
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local CUT = 0.95                    -- what the auction house leaves you
local LEAST = 100                   -- copper: below that a craft isn't worth the clicks
local ODD = 8                       -- an auction price this many times the materials is more often a hopeful seller than a real price
local MORE = 40                     -- rows a tab holds at most

-- The data --------------------------------------------------------------------------------------------------------------
local wares                         -- [profession] = { [recipe] = { rid, item, n, skill, hours, vendor, mats = {{id, n}}, sheet, kind, ... } }
local function Wares()
  if wares then return wares end
  wares = {}
  for prof, text in pairs(LS.WARES) do
    local list = {}
    for line in text:gmatch("[^\n]+") do
      local head, mats, src = line:match("^([^;]*);([^;]*);(.*)$")
      local rid, item, n, skill, hours, vendor = head:match("^(%d+),(%d+),(%d+),(%d+),(%d+),(%d+)$")
      local r = { rid = tonumber(rid), item = tonumber(item), n = tonumber(n), skill = tonumber(skill), hours = tonumber(hours), vendor = tonumber(vendor), mats = {} }
      if r.hours == 0 then r.hours = nil end
      for id, k in mats:gmatch("(%d+):(%d+)") do r.mats[#r.mats + 1] = { tonumber(id), tonumber(k) } end
      local sheet, kind, more = src:match("^(%d+),(%u)(.*)$")
      if kind then
        local bound, from = more:match("^(b?):?(.*)$")
        r.kind, r.bound, r.from, r.sheet = kind, bound == "b", from, sheet ~= "0" and tonumber(sheet) or nil
        if kind == "V" then LS.RecipeSellers(r, LS.WARE_SELLERS) end
      end
      list[r.rid] = r
    end
    wares[prof] = list
  end
  LS.WARES = nil
  for prof, list in pairs(LS.StudyData()) do                  -- where gear recipes come from is Study.lua's
    for _, s in ipairs(list) do
      local r = wares[prof] and wares[prof][s.rid]
      if r and not r.kind then r.kind, r.bound, r.from, r.sheet, r.sellers, r.coin, r.favor, r.token, r.stand, r.with, r.skill =
        s.kind, s.bound, s.from, s.sheet, s.sellers, s.coin, s.favor, s.token, s.stand, s.with, max(r.skill, s.skill) end
    end
  end
  return wares
end
LS.EarnWares = Wares

-- What a craft brings ---------------------------------------------------------------------------------------------------
-- Prices are asked once per list; a material this character can make for less than it costs is counted at that.
local function Purse(maker)
  local price, making, makes = {}, {}, {}
  for prof, ids in pairs(maker.recipes or {}) do
    local all = Wares()[prof] or {}
    for _, rid in ipairs(ids) do
      local r = all[rid]
      if r and not r.hours then makes[r.item] = makes[r.item] or {}; table.insert(makes[r.item], r) end
    end
  end
  local P = {}
  function P.each(id, deep)
    local k = price[id]
    if k == nil then
      local p, how = LS.Price(id), nil
      if (deep or 0) < 2 and not making[id] then
        making[id] = true
        for _, r in ipairs(makes[id] or {}) do
          local c = P.cost(r, (deep or 0) + 1)
          if c and (not p or c / r.n < p) then p, how = c / r.n, r end
        end
        making[id] = nil
      end
      k = { p or false, how }
      if (deep or 0) == 0 then price[id] = k end
    end
    return k[1] or nil, k[2]
  end
  function P.cost(r, deep)
    local sum = 0
    for _, m in ipairs(r.mats) do
      local p = P.each(m[1], deep)
      if not p then return nil end
      sum = sum + p * m[2]
    end
    return sum
  end
  return P
end

local function Value(r, P)
  local cost = P.cost(r)
  if not cost then return nil end
  local ah = LS.AuctionPrice(r.item)
  local auction, vendor = ah and ah * CUT * r.n or 0, r.vendor * r.n
  local sale = max(auction, vendor)
  if sale - cost < LEAST then return nil end
  return { r = r, rid = r.rid, item = r.item, n = r.n, cost = cost, sale = sale, profit = sale - cost, hours = r.hours,
           via = vendor >= auction and "vendor" or "auction", odd = vendor < auction and auction > cost * ODD and auction > vendor * 3 or nil }
end
local function Best(a, b)
  if (a.odd or false) ~= (b.odd or false) then return not a.odd end
  if a.profit ~= b.profit then return a.profit > b.profit end
  return a.rid < b.rid
end
local function Cut(list) table.sort(list, Best); for i = #list, MORE + 1, -1 do list[i] = nil end return list end

-- How many you can craft from your bags
local function Can(r)
  local n
  for _, m in ipairs(r.mats) do local k = floor(LS.Have(m[1]) / m[2]); n = n and min(n, k) or k end
  return n or 0
end

local function Mine(c, out)
  local P = Purse(c)
  for prof, ids in pairs(c.recipes or {}) do
    local all = Wares()[prof] or {}
    for _, rid in ipairs(ids) do
      local v = all[rid] and Value(all[rid], P)
      if v then v.prof, v.maker = prof, c; out[#out + 1] = v end
    end
  end
end

local PLAN = {}
PLAN[1] = function()
  local me, out = LS.CharDB(), {}
  Mine(me, out)
  for _, v in ipairs(out) do v.can = Can(v.r) end
  return Cut(out)
end
PLAN[2] = function()
  local out = {}
  for _, c in ipairs(LS.Alts()) do Mine(c, out) end
  return Cut(out)
end
PLAN[3] = function()
  local me, out = LS.CharDB(), {}
  local P = Purse(me)
  for _, c in ipairs(LS.MyCrafts()) do
    local ids = (me.recipes or {})[c.key]
    if ids then
      local known = {}
      for _, rid in ipairs(ids) do known[rid] = true end
      for rid, r in pairs(Wares()[c.key] or {}) do
        if not known[rid] and r.kind and r.kind ~= "K" and r.skill <= c.skill then
          local v = Value(r, P)
          if v and not v.odd then
            local _, seller, price = LS.StudyReach(r)
            local vendor = r.kind == "V" and seller and r.coin and not r.stand and r.coin or nil
            v.price, v.seller = price, seller
            v.fee = vendor and price and min(vendor, price) or vendor or price
            if v.fee or r.kind == "T" then
              v.prof, v.back = c.key, v.fee and ceil(v.fee / v.profit) or nil
              if not v.back or v.back <= 100 then out[#out + 1] = v end
            end
          end
        end
      end
    end
  end
  return Cut(out)
end
PLAN[4] = function()
  local out = {}
  for id, f in pairs(LS.FARM) do
    local p = LS.AuctionPrice(id)
    if p and p >= 1 and not LS.IsVendorItem(id) and LS.CanFarmNow(id) then
      out[#out + 1] = { gather = true, item = id, rid = id, profit = p * CUT, zone = LS.FarmNow(id) }
    end
  end
  table.sort(out, function(a, b)                              -- what has a farming round first: the rest is luck
    if (a.zone ~= nil) ~= (b.zone ~= nil) then return a.zone ~= nil end
    return Best(a, b)
  end)
  return out
end
function LS.EarnPlan(tab) return PLAN[tab]() end
function LS.EarnBest() local v = PLAN[1]()[1]; return v and not v.odd and v or nil end

-- The window ----------------------------------------------------------------------------------------------------------
local SW, HEAD, ROWH, VIS = 640, 92, 40, 9
local F = T.Box(UIParent, "LevelSmithEarnFrame")
LS.earnFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:EnableMouseWheel(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithEarnFrame") end
F.offset, F.tab, F.list = 0, 1, {}

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Earn gold")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
local SUB = {
  "What your recipes bring after the materials, best first",
  "What your other characters could make and sell",
  "Recipes you could learn now, and what they would bring",
  "What you can gather now, by what one brings at auction",
}
F.pick = T.Segmented(hdr, { "You can make", "Your alts", "Worth learning", "Gather" }, SW - 32, 24, function(i) F.tab = i; F.offset = 0; LS.EarnUpdate() end)
F.pick:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -56)
T.OnAccent(function() F.pick:Restyle() end)
F.rule = T.Hairline(F)
F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

local M = T.Money
local function Study(v) return { r = v.r, prof = v.prof, name = LS.ItemName(v.item), seller = v.seller, price = v.price } end
local function Sells(v) return v.via == "vendor" and ("a vendor pays " .. M(v.sale)) or ("sells for about " .. M(v.sale)) end

local function Tip(row)
  local v = row.v
  local tip = LS.Tip()
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  tip:AddLine((v.n or 1) > 1 and (v.n .. " " .. LS.ItemName(v.item)) or LS.ItemName(v.item), 1, 1, 1)
  if v.gather then
    tip:AddLine("One brings about " .. M(v.profit) .. " at auction, after its 5% cut.", 0.8, 0.82, 0.9, true)
    tip:AddLine(v.zone and "Click for a farming round." or "Click to see where it is found.", 0.38, 0.84, 0.52, true)
    GameTooltip:Show()
    return
  end
  local P = Purse(v.maker or LS.CharDB())
  for _, m in ipairs(v.r.mats) do
    local p, how = P.each(m[1])
    tip:AddDoubleLine(m[2] .. " " .. LS.ItemName(m[1]), M((p or 0) * m[2]), 0.9, 0.9, 0.9, 0.6, 0.62, 0.7)
    if how then tip:AddLine("cheaper when you craft it yourself", 0.6, 0.62, 0.7, true) end
  end
  tip:AddDoubleLine("Materials", M(v.cost), 0.8, 0.82, 0.9, 0.8, 0.82, 0.9)
  tip:AddDoubleLine(v.via == "vendor" and "A vendor pays" or "At auction, after its 5% cut", M(v.sale), 0.8, 0.82, 0.9, 0.8, 0.82, 0.9)
  tip:AddDoubleLine("Left for you", M(v.profit), 0.38, 0.84, 0.52, 0.38, 0.84, 0.52)
  if v.odd then tip:AddLine("This price is far above its materials. Look at the auction house before you make any.", 1, 0.78, 0.31, true) end
  if v.hours then tip:AddLine("You can make it once every " .. v.hours .. " hours.", 0.8, 0.82, 0.9, true) end
  if F.tab == 3 then
    tip:AddLine(LS.StudyText(Study(v), true), 1, 0.78, 0.31, true)
    if v.back then tip:AddLine("The recipe pays for itself after " .. v.back .. (v.back == 1 and " craft." or " crafts."), 0.38, 0.84, 0.52, true) end
    tip:AddLine("Click for the way there.", 0.6, 0.62, 0.7, true)
  elseif F.tab == 1 then tip:AddLine("Click to open the recipe.", 0.6, 0.62, 0.7, true) end
  GameTooltip:Show()
end

F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 28, ROWH)
  r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -(HEAD + 4 + (i - 1) * ROWH))
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07); r.hl:Hide()
  r.icon = T.Icon(r, 28); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 13, C.text); r.name:SetWordWrap(false); r.name:SetWidth(SW - 230); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 44, -5)
  r.info = T.Text(r, 11, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(SW - 210); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 44, -22)
  r.gain = T.Text(r, 13, C.good); r.gain:SetWordWrap(false); r.gain:SetJustifyH("RIGHT"); r.gain:SetWidth(150); r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -5)
  r.per = T.Text(r, 11, C.dim); r.per:SetWordWrap(false); r.per:SetJustifyH("RIGHT"); r.per:SetWidth(130); r.per:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -22)
  r:SetScript("OnEnter", function(self) self.hl:Show(); Tip(self) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    local v = self.v
    T.Click()
    if v.gather then LS.GoFarm(v.item)
    elseif F.tab == 1 then LS.ShowRecipe(v.prof, v.rid, LS.ItemName(v.item))
    elseif F.tab == 3 then LS.GoStudy(Study(v)) end
  end)
  r:Hide()
  F.rows[i] = r
end
F.track = F:CreateTexture(nil, "ARTWORK"); T.Fill(F.track, C.line); F.track:SetWidth(3)
F.thumb = F:CreateTexture(nil, "OVERLAY"); F.thumb:SetWidth(3)
F.empty = T.Text(F, 13, C.dim); F.empty:SetJustifyH("CENTER"); F.empty:SetWidth(SW - 80); F.empty:SetPoint("TOP", F, "TOP", 0, -(HEAD + 50))
F.rule2 = T.Hairline(F)
F.note = T.Text(F, 11, C.faint); F.note:SetWidth(SW - 32)

local function PaintRow(r, v)
  r.v = v
  local name = LS.ItemName(v.item)
  r.icon:SetIcon(T.ItemIcon(v.item)); r.icon:SetBorder(C.border)
  r.name:SetText((v.n or 1) > 1 and (name .. T.Paint(C.dim, " x" .. v.n)) or name)
  r.gain:SetText(v.gather and M(v.profit) or ("+" .. M(v.profit)))
  if v.gather then
    r.info:SetText(v.zone and ("Farming round in " .. v.zone) or "Click to see where it is found")
    r.per:SetText("each")
    return
  end
  local text = "Materials " .. M(v.cost) .. ", " .. Sells(v)
  if F.tab == 2 then text = LS.AltName(v.maker) .. "  ·  " .. text
  elseif F.tab == 3 then text = LS.StudyText(Study(v)) end
  r.info:SetText(text)
  local per = v.hours and ("every " .. v.hours .. " hours") or "each craft"
  if v.odd then per = T.Paint(C.warn, "check the price first")
  elseif F.tab == 3 and v.back then per = "pays off after " .. v.back
  elseif (v.can or 0) > 0 then per = T.Paint(C.good, "you can make " .. v.can) end
  r.per:SetText(per)
end

local function Paint()
  local n = #F.list
  local shown = max(5, min(VIS, n))
  F.offset = max(0, min(F.offset, max(0, n - shown)))
  for i, r in ipairs(F.rows) do
    local v = i <= shown and F.list[F.offset + i]
    if v then PaintRow(r, v) end
    r:SetShown(v and true or false)
  end
  if n > shown then
    local h = shown * ROWH - 4
    local th = max(18, h * shown / n)
    F.track:ClearAllPoints(); F.track:SetPoint("TOPRIGHT", F, "TOPRIGHT", -7, -(HEAD + 6)); F.track:SetHeight(h); F.track:Show()
    F.thumb:ClearAllPoints(); F.thumb:SetPoint("TOPRIGHT", F, "TOPRIGHT", -7, -(HEAD + 6 + (h - th) * F.offset / (n - shown))); F.thumb:SetHeight(th)
    F.thumb:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 0.9); F.thumb:Show()
  else F.track:Hide(); F.thumb:Hide() end
  return shown
end
F:SetScript("OnMouseWheel", function(_, d) F.offset = F.offset - d; Paint() end)

-- Professions of yours whose window was never open since recipes are written down
local function Unread()
  local me, names = LS.CharDB(), {}
  for _, c in ipairs(LS.MyCrafts()) do if not (me.recipes or {})[c.key] then names[#names + 1] = LS.PROFS[c.key].name end end
  return names
end
local function Empty(unread)
  if not LS.PriceSource() then return "No prices yet. Go to an auction house and click Check prices on LevelSmith's card. LevelSmith never guesses prices." end
  if F.tab == 1 then
    if #unread > 0 then return "Open your profession windows once, so LevelSmith knows what you can make." end
    return #LS.MyCrafts() == 0 and "This character has no crafting profession yet." or "Nothing you can make brings more than its materials at today's prices."
  elseif F.tab == 2 then return "Nothing to show yet. Log in to your other characters once and open their profession windows."
  elseif F.tab == 3 then return "No recipe you could buy or be taught now would bring you gold at today's prices." end
  return "Nothing you can gather has a price yet. Check prices at an auction house."
end

function LS.EarnUpdate()
  if not F:IsShown() then return end
  F.list = LS.EarnPlan(F.tab)
  F.pick:Select(F.tab)
  F.sub:SetText(SUB[F.tab])
  local unread = F.tab ~= 2 and F.tab ~= 4 and Unread() or {}
  F.empty:SetShown(#F.list == 0)
  F.empty:SetText(#F.list == 0 and Empty(unread) or "")
  local y = HEAD + 4 + Paint() * ROWH + 8
  F.rule2:ClearAllPoints(); F.rule2:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); F.rule2:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -y)
  local note = "Auction prices are from your latest scan, and nobody can promise a sale: make a few first. Deposits aren't counted."
  if #unread > 0 and #F.list > 0 then note = "Open your " .. table.concat(unread, ", ") .. " window once to see those recipes too. " .. note end
  F.note:SetText(note)
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(y + 10))
  F:SetHeight(y + 10 + (F.note:GetStringHeight() or 14) + 14)
end

function LS.ToggleEarn(open)
  if F:IsShown() then if not open then F:Hide() end return end
  F.offset = 0
  F:Show(); LS.EarnUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("earnfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- bags change often: every two seconds at most
local due
LS.RegisterCallback(function()
  if due or not F:IsShown() then return end
  due = true
  C_Timer.After(2, function() due = nil; LS.EarnUpdate() end)
end)
