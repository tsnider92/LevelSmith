-- Errands (desktop edition only): click a material and LevelSmith shows the way to where you get it.
--   Click         to the vendor who sells it that you reach first, else to the auction house you reach first
--   Right-click   to where you farm it
--   Alt-click     the same on a material anywhere in the game: bags, the profession window, a vendor, a link in chat
-- Nearby comes first: when going further would save coin, both ways are shown with what they cost and how long they take, and you pick.
--   LS.GoBuy(id, n), LS.ErrandClick(button, id, n), LS.AddErrandTip(row)
--   LS.AskWay(title, text, options)    the small window with the choice; an option = { title, text, go }, the nearby one first
local _, LS = ...
local T = LS.T
local C = T.C
local abs = math.abs
local FAR = 180                                               -- seconds a trip may take longer before the nearer way is offered too

local function Side() return ((UnitFactionGroup and UnitFactionGroup("player")) or "Alliance"):lower() end
local function Minutes(secs) return math.max(1, math.floor((secs or 0) / 60 + 0.5)) end

-- Who sells it: the known vendors, and those you saw selling it yourself ----------------------------------------------
local lists = {}
function LS.Sellers(id)
  local side = Side()
  local key = id .. side
  if lists[key] then return lists[key] end
  local out, had = {}, {}
  for _, v in ipairs(LS.VENDORS) do
    if v.goods[id] and (v.side == side or v.side == "both") then out[#out + 1] = v; had[v.name] = true end
  end
  for name, e in pairs((LS.DB().sellers or {})[id] or {}) do
    if not had[name] and (e.side == side or e.side == "both") then out[#out + 1] = { name = name, zone = e.zone, map = e.map, x = e.x, y = e.y } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  lists[key] = out
  return out
end
function LS.AuctionHouses(neutral)
  local out, side = {}, Side()
  for _, a in ipairs(LS.AUCTIONS) do if (a.neutral or false) == (neutral or false) and (a.neutral or a.side == side) then out[#out + 1] = a end end
  return out
end

-- At a merchant: remember the materials it always has, and where it stands
function LS.LearnSeller()
  local name = UnitName and UnitName("npc")
  local n = GetMerchantNumItems and GetMerchantNumItems() or 0
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition(map, "player")
  if not (type(name) == "string" and pos) or n <= 0 then return end
  local x, y = pos:GetXY()
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  local db = LS.DB()
  db.sellers = db.sellers or {}
  for i = 1, math.min(n, 200) do
    local id, left = GetMerchantItemID and GetMerchantItemID(i), -1
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local e = C_MerchantFrame.GetItemInfo(i)
      left = type(e) == "table" and e.numAvailable or -1
    elseif GetMerchantItemInfo then left = select(5, GetMerchantItemInfo(i)) or -1 end
    if id and LS.VENDOR_ITEMS[id] and left == -1 then
      db.sellers[id] = db.sellers[id] or {}
      db.sellers[id][name] = { map = map, x = x * 100, y = y * 100, zone = info and info.name or "", side = Side() }
    end
  end
  lists = {}
  LS.ErrandForget()
end

-- The choice ----------------------------------------------------------------------------------------------------------
local W = 380
local F = T.Box(UIParent, "LevelSmithChoice")
F:SetSize(W, 200); F:SetPoint("CENTER", UIParent, "CENTER", 0, 120); F:SetFrameStrata("FULLSCREEN_DIALOG"); F:SetClampedToScreen(true)
F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
T.Skin(F, C.bg, C.border, true)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithChoice") end
F.title = T.Text(F, 14, C.text); F.title:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -14); F.title:SetWidth(W - 32)
F.text = T.Text(F, 11, C.dim); F.text:SetPoint("TOPLEFT", F.title, "BOTTOMLEFT", 0, -6); F.text:SetWidth(W - 32)
F.rows = {}
for i = 1, 3 do
  local r = CreateFrame("Button", nil, F, "BackdropTemplate")
  r:SetSize(W - 32, 50)
  T.Skin(r, C.raised, C.border)
  r.hl = r:CreateTexture(nil, "ARTWORK"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.name = T.Text(r, 12, C.text); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -9); r.name:SetWidth(W - 56); r.name:SetWordWrap(false)
  r.info = T.Text(r, 11, C.dim); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -27); r.info:SetWidth(W - 56); r.info:SetWordWrap(false)
  r:SetScript("OnEnter", function(self) self.hl:Show() end)
  r:SetScript("OnLeave", function(self) self.hl:Hide() end)
  r:SetScript("OnClick", function(self) if T.Click then T.Click() end; F:Hide(); self.go() end)
  F.rows[i] = r
end
F.close = T.Button(F, 90, 24, "Not now")
T.OnClick(F.close, function() F:Hide() end)
function LS.AskWay(title, text, options)
  F.title:SetText(title); F.text:SetText(text)
  local y = 14 + F.title:GetStringHeight() + 6 + F.text:GetStringHeight() + 12
  for i, r in ipairs(F.rows) do
    local o = options[i]
    r:SetShown(o ~= nil)
    if o then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y)
      r.name:SetText(o.title); r.info:SetText(o.text); r.go = o.go
      r.name:SetTextColor(unpack(C.text))
      y = y + 56
    end
  end
  F.close:ClearAllPoints(); F.close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -(y + 4))
  F:SetHeight(y + 42); F:Show()
end

-- Going ---------------------------------------------------------------------------------------------------------------
local heading                                                 -- the errand under way: { target, id }
local function Go(place, title, id)
  LS.NavTo({ name = place.name, zone = place.zone, map = place.map, x = place.x, y = place.y, title = title })
  heading = { target = LS.navTarget, id = id, auction = place.auction == true }
end
local function Cost(each, n) return each and n and n > 0 and T.Money(each * n) or nil end
local function About(secs, cost)
  if cost then return ("about %d min away, about %s"):format(Minutes(secs), cost) end
  return ("about %d min away"):format(Minutes(secs))
end

-- The vendor, your side's auction house and the goblins' one you reach first: { vendor, auction, goblin } = { place, secs }, kept for a minute
local found, waiting, asked = {}, nil, 0
function LS.ErrandForget() found = {} end
local function Found(id)
  local e, p = found[id], LS.WorldHere()
  return e and p and GetTime() - e.at < 60 and p[1] == e.from[1] and abs(p[2] - e.from[2]) + abs(p[3] - e.from[3]) < 200 and e or nil
end
local function Look(id, done, pressed)
  local e, from = Found(id), LS.WorldHere()
  if e then done(e) return true end
  local sellers, got = LS.Sellers(id), { from = from }
  local function Done() got.at = GetTime(); found[id] = got; done(got) end
  local function Auctions()
    return LS.Nearest({ LS.AuctionHouses(), LS.AuctionHouses(true) }, function(r) got.auction, got.goblin = r[1], r[2]; Done() end, pressed)
  end
  if #sellers == 0 then return Auctions() end
  return LS.Nearest({ sellers }, function(r)                  -- a vendor close by settles it: no need to look any further
    got.vendor = r[1]
    if got.vendor and got.vendor[2] and got.vendor[2] <= FAR or not Auctions() then Done() end
  end, pressed)
end
local function Option(what, e, title, id, cost)
  return { title = what .. ", " .. e[1].zone, text = About(e[2], cost), go = function() Go(e[1], title, id) end }
end
local function Decide(id, n, e)
  local name = LS.ItemName(id)
  local title, v, a, g = "Buy " .. name, e.vendor, e.auction, e.goblin
  if not (a or v) then
    if LS.walkError then LS.Trouble(LS.walkError) end
    LS.Say("the way can't be worked out here. Try again outside.") return end
  local goblins = a and a[2] and g and g[2] and g[2] + FAR < a[2]
  local near = goblins and g or a or {}
  if v and v[1] then
    -- a vendor's price is the best there is: only a long trip makes an auction house worth a thought
    if near[2] and v[2] and near[2] + FAR < v[2] then
      LS.AskWay(name, "The nearest vendor who sells it is further away than an auction house.", {
        Option(goblins and "Goblin auction house" or "Auction house", near, title, id, not goblins and Cost(LS.AuctionPrice(id), n) or nil),
        Option(v[1].name, v, title, id, Cost(LS.VendorPrice(id), n)),
      })
    else
      LS.Say(("%s sells %s."):format(v[1].name, name))
      Go(v[1], title, id)
    end
    return
  end
  if LS.VENDOR_ITEMS[id] then LS.Say(("no vendor who sells %s is known yet, so this leads to the auction house. Vendors usually have it: ask a guard."):format(name)) end
  if goblins then
    LS.AskWay(name, "Goblin auction houses are a market of their own: fewer goods, often at other prices.", {
      Option("Goblin auction house", g, title, id), Option("Auction house", a, title, id, Cost(LS.AuctionPrice(id), n)) })
  else Go(a[1], title, id) end
end
function LS.GoBuy(id, n)
  if LS.navTarget and heading and heading.target == LS.navTarget and heading.id == id then LS.NavStop() return end      -- clicked again
  if waiting == id and GetTime() - asked < 20 then return end                       -- clicked again while it's being worked out
  if LS.navTarget then LS.NavStop() end
  F:Hide()
  waiting, asked = id, GetTime()
  if not Found(id) then LS.Say(("looking for the nearest place to buy %s..."):format(LS.ItemName(id))) end
  local ok = Look(id, function(e) if waiting == id then waiting = nil; Decide(id, n, e) end end, true)
  if not ok then waiting = nil; LS.Say("the way can't be worked out here. Try again outside.") end
end

-- The game hides errors, and then a click just does nothing. So say it, and keep it for the error report (once each)
local told = {}
local function Trouble(err)
  err = tostring(err):match("^[^\n]*")
  LS.lastError = err
  if told[err] then return end
  told[err] = true
  LS.Say("something went wrong here. Please send us this line so we can fix it:")
  LS.Say(err)
end
function LS.ErrandClick(button, id, n)
  if not id then return end
  if T.Click then T.Click() end
  local go = button == "RightButton" and LS.GoFarm or button == "LeftButton" and LS.GoBuy
  if not go then return end
  local ok, err = pcall(go, id, n)
  if not ok then waiting = nil; Trouble(err) end
end

-- The tooltip says where a click leads. Who is nearest is worked out while you read it.
local function AddErrandTip(row)
  local id = row.itemID
  row.errand = true
  local vendor = #LS.Sellers(id) > 0
  local text = vendor and "Click: the way to the nearest vendor who sells it." or "Click: the way to the nearest auction house."
  local e = Found(id)
  if e then
    local p = vendor and e.vendor or e.auction
    if p and p[1] and p[2] then
      text = vendor and ("Click: the way to %s, %s, who sells it (about %d min)."):format(p[1].name, p[1].zone, Minutes(p[2]))
        or ("Click: the way to the auction house, %s (about %d min)."):format(p[1].zone, Minutes(p[2]))
    end
  elseif not waiting or GetTime() - asked > 20 then
    Look(id, function()
      if row:IsVisible() and row.itemID == id and GameTooltip:IsShown() and GameTooltip:GetOwner() == row then row:GetScript("OnEnter")(row) end
    end)
  end
  LS.Tip():AddLine(text, C.info[1], C.info[2], C.info[3], true)
  local zone = LS.FarmNow(id)
  if zone then LS.Tip():AddLine(("Right-click: farm it now, a round in %s."):format(zone), C.info[1], C.info[2], C.info[3], true) end
end

function LS.AddErrandTip(row)
  local ok, err = pcall(AddErrandTip, row)
  if not ok then Trouble(err) end
end
LS.Trouble = Trouble

local FarmLines = LS.FarmLines
function LS.FarmLines(id, most)                               -- on these rows the left button buys
  local lines = FarmLines(id, most)
  local owner = GameTooltip and GameTooltip:GetOwner()
  if not (owner and owner.errand) then return lines end
  for i = #lines, 1, -1 do
    if lines[i][1] == "  Click to go to your best spot." then
      if LS.FarmNow(id) then table.remove(lines, i) else lines[i][1] = "Right-click: the way to your best farming spot." end      -- said below
    end
  end
  return lines
end

-- Alt-click, anywhere the game shows a material's tooltip ----------------------------------------------------------------
-- The click is only watched: nothing of the game's own is replaced, so using items stays untouched. Seen by the game's news of a click
-- (its name differs between versions) or by the game's own handling of a click with a key held (links in chat).
local function IsMaterial(id)
  if not id then return false end
  if LS.FARM[id] or LS.VENDOR_ITEMS[id] then return true end
  local ok, needs = pcall(LS.MaterialNeeds)
  return ok and needs[id] ~= nil
end
local function ItemOf(link)
  if type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return nil end
  return tonumber(link:match("item:(%d+)"))
end
local function Hovered()
  local tt = GameTooltip
  if not (tt and tt:IsShown()) then return nil end
  local owner = tt:GetOwner()
  if owner and owner.errand then return nil end               -- our own rows see the click themselves
  local link
  if tt.GetItem then link = select(2, tt:GetItem()) end
  if not link and TooltipUtil and TooltipUtil.GetDisplayedItem then link = select(2, TooltipUtil.GetDisplayedItem(tt)) end
  return ItemOf(link)
end
local last = 0                                                -- one click can be seen twice: when pressed and when let go
local function AltClick(id, button)
  if not (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) then return end
  if (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) then return end      -- there already
  if GetTime() - last < 1.5 or not IsMaterial(id) then return end
  last = GetTime()
  local need = LS.MaterialNeeds()[id]
  LS.ErrandClick(button == "RightButton" and button or "LeftButton", id, need and need.total or 1)
end
local mouse = CreateFrame("Frame")
for _, e in ipairs({ "GLOBAL_MOUSE_DOWN", "GLOBAL_REGION_MOUSE_DOWN" }) do pcall(mouse.RegisterEvent, mouse, e) end
mouse:SetScript("OnEvent", function(_, event, a, b)
  if not (IsAltKeyDown and IsAltKeyDown()) then return end
  local ok, id = pcall(Hovered)
  if ok and id then AltClick(id, event == "GLOBAL_MOUSE_DOWN" and a or b) end
end)
if hooksecurefunc and type(HandleModifiedItemClick) == "function" then
  hooksecurefunc("HandleModifiedItemClick", function(link) AltClick(ItemOf(link), GetMouseButtonClicked and GetMouseButtonClicked()) end)
end

local AddMaterialLines = LS.AddMaterialLines
function LS.AddMaterialLines(tt, link)
  if not (tt and tt.NumLines) then return AddMaterialLines(tt, link) end
  local before = tt:NumLines()
  AddMaterialLines(tt, link)
  local id = tt:NumLines() > before and ItemOf(link)
  if not id then return end
  local owner = GameTooltip and GameTooltip:GetOwner()
  if owner and owner.errand and owner.itemID == id then       -- the game wrote a row's tooltip anew, without the row's own lines
    tt:AddLine(#LS.Sellers(id) > 0 and "Click: the way to the nearest vendor who sells it." or "Click: the way to the nearest auction house.", C.info[1], C.info[2], C.info[3], true)
    return
  end
  tt:AddLine(#LS.Sellers(id) > 0 and "Alt-click: the way to a vendor who sells it." or "Alt-click: the way to the auction house.", C.info[1], C.info[2], C.info[3], true)
  if LS.FarmNow(id) then tt:AddLine("Alt and right-click: farm it now.", C.info[1], C.info[2], C.info[3], true) end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "AUCTION_HOUSE_SHOW" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "MERCHANT_SHOW" then pcall(LS.LearnSeller) end
  local h = heading
  if not h or LS.navTarget ~= h.target then return end
  if (event == "AUCTION_HOUSE_SHOW") == h.auction then heading = nil; LS.NavStop() end      -- there
end)
