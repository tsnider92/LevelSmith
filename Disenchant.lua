-- Disenchant advice in item tooltips: what an item will likely disenchant into, what that's worth at Auctionator's prices,
-- the item's own auction and vendor price, and which is worth more. Enchanters also see what their Enchanting route still
-- needs of those materials, and are told to keep them when it does.
-- WoW Forever disenchants like Classic: results by item level, quality, and armor or weapon (Warcraft Wiki, "Disenchanting
-- tables"; the WoW Forever disenchanting guide at wow-professions lists the same results and says anything can be
-- disenchanted from Enchanting skill 1). The chances are averages, so a single item can still surprise you.
-- /ls de or the Settings check box turns it off.
local _, LS = ...
local T = LS.T
local C = T.C
local floor = math.floor
local HEADER = "LevelSmith · disenchant"         -- the first line we add (also how a second hook knows it's there)

local function ItemInfo(...)                                   -- the classic call, or the newer one if a client has only that
  local f = GetItemInfo or (C_Item and C_Item.GetItemInfo)
  if f then return f(...) end
end
local function Safe(f, ...) if type(f) ~= "function" then return nil end local ok, a = pcall(f, ...) if ok then return a end end

local NAME = {
  [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust", [16204] = "Illusion Dust",
  [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence", [10998] = "Lesser Astral Essence",
  [11082] = "Greater Astral Essence", [11134] = "Lesser Mystic Essence", [11135] = "Greater Mystic Essence",
  [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence", [16202] = "Lesser Eternal Essence",
  [16203] = "Greater Eternal Essence", [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard",
  [11138] = "Small Glowing Shard", [11139] = "Large Glowing Shard", [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
  [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard", [20725] = "Nexus Crystal",
}
LS.DE_NAMES = NAME
-- Uncommon (green): up to this item level, dust { id, min, max }, essence { id, min, max }, shard, then the chance in percent of
-- dust, essence and shard for armor, and for weapons (weapons mostly give essence).
local GREEN = {
  { 15,  { 10940, 1, 2 }, { 10938, 1, 2 }, nil,   { 80, 20, 0 },  { 20, 80, 0 } },
  { 20,  { 10940, 2, 3 }, { 10939, 1, 2 }, 10978, { 75, 20, 5 },  { 20, 75, 5 } },
  { 25,  { 10940, 4, 6 }, { 10998, 1, 2 }, 10978, { 75, 15, 10 }, { 15, 75, 10 } },
  { 30,  { 11083, 1, 2 }, { 11082, 1, 2 }, 11084, { 75, 20, 5 },  { 20, 75, 5 } },
  { 35,  { 11083, 2, 5 }, { 11134, 1, 2 }, 11138, { 75, 20, 5 },  { 20, 75, 5 } },
  { 40,  { 11137, 1, 2 }, { 11135, 1, 2 }, 11139, { 75, 20, 5 },  { 20, 75, 5 } },
  { 45,  { 11137, 2, 5 }, { 11174, 1, 2 }, 11177, { 75, 20, 5 },  { 20, 75, 5 } },
  { 50,  { 11176, 1, 2 }, { 11175, 1, 2 }, 11178, { 75, 20, 5 },  { 20, 75, 5 } },
  { 55,  { 11176, 2, 5 }, { 16202, 1, 2 }, 14343, { 75, 20, 5 },  { 22, 75, 3 } },
  { 60,  { 16204, 1, 2 }, { 16203, 1, 2 }, 14344, { 75, 20, 5 },  { 22, 75, 3 } },
  { 999, { 16204, 2, 5 }, { 16203, 2, 3 }, 14344, { 75, 20, 5 },  { 22, 75, 3 } },
}
-- Rare (blue): one shard by item level, and now and then a Nexus Crystal from the highest ones.
local BLUE = { { 25, 10978 }, { 30, 11084 }, { 35, 11138 }, { 40, 11139 }, { 45, 11177 }, { 50, 11178 }, { 55, 14343 }, { 999, 14344, 20725 } }
-- Epic (purple): 2-4 shards, or Nexus Crystals from item level 56.
local PURPLE = { { 45, 11177, 2, 4 }, { 50, 11178, 2, 4 }, { 55, 14343, 2, 4 }, { 60, 20725, 1, 1 }, { 999, 20725, 1, 2 } }
-- Equipment that can't be disenchanted.
local NOT = { [""] = true, INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_AMMO = true, INVTYPE_BAG = true,
  INVTYPE_QUIVER = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true }

local function Row(tbl, ilvl)
  for _, r in ipairs(tbl) do if ilvl <= r[1] then return r end end
  return tbl[#tbl]
end

-- What an item disenchants into: { { id, min, max, chance (0-1) }, ... } most likely first, or nil if it can't be.
function LS.DisenchantResults(item)
  if not item then return nil end
  local name, _, quality, ilvl, _, _, _, _, loc, _, _, classID = ItemInfo(item)
  if not name or type(quality) ~= "number" or quality < 2 or quality > 4 then return nil end
  if not (classID == 2 or classID == 4) or NOT[loc or ""] then return nil end
  ilvl = tonumber(ilvl) or 1
  local out = {}
  if quality == 2 then
    local r = Row(GREEN, ilvl)
    local p = (classID == 2) and r[6] or r[5]
    if p[1] > 0 then out[#out + 1] = { id = r[2][1], min = r[2][2], max = r[2][3], chance = p[1] / 100 } end
    if p[2] > 0 then out[#out + 1] = { id = r[3][1], min = r[3][2], max = r[3][3], chance = p[2] / 100 } end
    if r[4] and p[3] > 0 then out[#out + 1] = { id = r[4], min = 1, max = 1, chance = p[3] / 100 } end
    table.sort(out, function(a, b) return a.chance > b.chance end)
  elseif quality == 3 then
    local r = Row(BLUE, ilvl)
    out[1] = { id = r[2], min = 1, max = 1, chance = r[3] and 0.995 or 1 }
    if r[3] then out[2] = { id = r[3], min = 1, max = 1, chance = 0.005 } end
  else
    local r = Row(PURPLE, ilvl)
    out[1] = { id = r[2], min = r[3], max = r[4], chance = 1 }
  end
  return out
end

-- What a disenchant is worth on average at today's prices (each result's price is stored on it as .price). Nil when results
-- making up half the chance or more have no price yet; the second value is the share that's unpriced.
function LS.DisenchantValue(res)
  local total, unpriced = 0, 0
  for _, r in ipairs(res or {}) do
    r.price = LS.PriceInfo and LS.PriceInfo(r.id) or nil
    if r.price then total = total + r.chance * (r.min + r.max) / 2 * r.price else unpriced = unpriced + r.chance end
  end
  if unpriced >= 0.5 then return nil, unpriced end
  return total, unpriced
end

-- The item's own auction price (by link, so "of the Bear" and the like are told apart).
local function ItemAuction(link, id)
  local A = Auctionator and Auctionator.API and Auctionator.API.v1
  if not A then return nil end
  local p = Safe(A.GetAuctionPriceByItemLink, "LevelSmith", link)
  if type(p) ~= "number" or p <= 0 then p = id and Safe(A.GetAuctionPriceByItemID, "LevelSmith", id) end
  if type(p) == "number" and p > 0 then return p end
end

-- What your Enchanting route still needs to 300 (the shopping list's counts, after your bags and bank), kept for 30 seconds
-- and dropped when your bags change. needs.skill is set if this character knows Enchanting.
local needs, needsAt
local function EnchantNeeds()
  local now = (GetTime and GetTime()) or 0
  if needs and needsAt and now - needsAt < 30 then return needs end
  needs, needsAt = {}, now
  if not (LS.PROFS and LS.PROFS.enchanting and LS.SetProfession and LS.ShopList and LS.ReadSkill) then return needs end
  local keep = LS.prof
  pcall(function()
    LS.SetProfession("enchanting")
    local skill = LS.ReadSkill()
    if skill and skill > 0 then
      needs.skill = skill
      if skill < (LS.TOTAL or 300) then
        for _, r in ipairs(LS.ShopList("enchanting", skill) or {}) do
          if r.id and (r.missing or 0) > 0 then needs[r.id] = r.missing end
        end
      end
    end
  end)
  if keep then LS.SetProfession(keep) end
  return needs
end
function LS.EnchantNeedsReset() needs = nil end
LS.EnchantNeeds = EnchantNeeds

-- Is the item in this tooltip bound to you (so it can't go on the auction house)?
local function Bound(tt)
  local nm = tt and tt.GetName and tt:GetName()
  if not nm then return false end
  for i = 2, math.min(6, (tt.NumLines and tt:NumLines()) or 0) do
    local fs = _G[nm .. "TextLeft" .. i]
    local t = fs and fs.GetText and fs:GetText()
    if t and (t == (ITEM_SOULBOUND or "Soulbound") or t == (ITEM_BIND_ON_PICKUP or "Binds when picked up")
       or (ITEM_ACCOUNTBOUND and t == ITEM_ACCOUNTBOUND)) then return true end
  end
  return false
end

local function Pct(ch)
  local p = ch * 100
  if p == floor(p) then return floor(p) .. "%" end
  return string.format("%.1f%%", p)
end

-- What to do with it. v: { de, ah (already after the 5% cut), vendor, bound, need, enchanter }. Returns text and color.
function LS.DisenchantVerdict(v)
  local M = T.Money
  if not v.de then
    if v.ah and (not v.vendor or v.ah > v.vendor) then
      return "Sell it at the auction house (about " .. M(v.ah) .. " after the 5% cut). Its materials have no price yet.", C.info
    end
    return "Disenchant value unknown until its materials have prices: scan the auction house with Auctionator.", C.faint
  end
  if v.need and v.enchanter then
    if v.ah and v.ah > v.de * 1.5 then
      return "Sell it: about " .. M(v.ah) .. " after the cut, far more than its materials. Buy the dust your route needs instead (it still needs " .. v.need .. ").", C.info
    end
    return "Disenchant it: your Enchanting route still needs " .. v.need .. " to reach 300.", C.good
  end
  local how, best = "de", v.de
  if v.ah and v.ah > best then how, best = "ah", v.ah end
  if v.vendor and v.vendor > best then how, best = "vendor", v.vendor end
  if how == "ah" then return "Sell it at the auction house: about " .. M(v.ah) .. " after the 5% cut, more than its materials.", C.info end
  if how == "vendor" then return "Sell it to a vendor: that pays more than disenchanting it.", C.dim end
  if v.enchanter then return "Disenchant it: its materials are worth more" .. (v.bound and "" or " than selling it") .. ".", C.good end
  return "Worth more disenchanted: send it to an enchanter.", C.good
end

-- The tooltip lines for an item link. Exported for tests (and for other add-ons that build their own tooltips).
function LS.AddDisenchantLines(tt, link)
  if not (tt and link) or LS.DB().deTips == false then return end
  local res = LS.DisenchantResults(link)
  if not res then return end
  local id = tonumber(tostring(link):match("item:(%d+)"))
  local de, unpriced = LS.DisenchantValue(res)
  local vendor = select(11, ItemInfo(link))
  if type(vendor) ~= "number" or vendor <= 0 then vendor = nil end
  local bound = Bound(tt)
  local ah = not bound and ItemAuction(link, id) or nil
  if ah then ah = ah * 0.95 end
  local n = EnchantNeeds()
  local enchanter = n.skill ~= nil
  local needName, needCount
  for _, r in ipairs(res) do
    if not needName and n[r.id] and r.chance >= 0.2 then needName, needCount = NAME[r.id], n[r.id] end
  end
  local W, D, F, G = C.text, C.dim, C.faint, C.gold
  local text, col = LS.DisenchantVerdict({ de = de, ah = ah, vendor = vendor, bound = bound, enchanter = enchanter,
    need = needName and (T.Commas(needCount) .. " " .. needName) or nil })
  -- one line by default: what it's worth disenchanted, and what to do; hold Shift for the results and the reasons
  local short = (text:find("^Sell it at the auction") and "sell at auction") or (text:find("^Sell it:") and "sell it, buy the dust")
    or (text:find("route still needs") and "disenchant: your route needs it") or (text:find("^Disenchant it") and "disenchant it")
    or (text:find("^Worth more disenchanted") and "disenchant (ask an enchanter)") or (text:find("vendor") and "vendor it") or "no prices yet"
  tt:AddDoubleLine(HEADER, (de and ("about " .. T.Money(de) .. "  ·  ") or "") .. T.Paint(col, short), G[1], G[2], G[3], W[1], W[2], W[3])
  if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
  for _, r in ipairs(res) do
    local qty = (r.min == r.max) and tostring(r.min) or (r.min .. "-" .. r.max)
    tt:AddDoubleLine("  " .. Pct(r.chance) .. "   " .. qty .. " " .. (NAME[r.id] or ("item " .. r.id)),
      r.price and (T.Money(r.price) .. " each") or "no price", W[1], W[2], W[3], F[1], F[2], F[3])
  end
  local parts = {}
  parts[#parts + 1] = "Disenchant " .. (de and ((unpriced > 0 and "at least " or "about ") .. T.Money(de)) or "no price yet")
  if bound then parts[#parts + 1] = "soulbound" elseif ah then parts[#parts + 1] = "auction " .. T.Money(ah / 0.95) end
  if vendor then parts[#parts + 1] = "vendor " .. T.Money(vendor) end
  tt:AddLine(table.concat(parts, "  ·  "), D[1], D[2], D[3])
  tt:AddLine(text, col[1], col[2], col[3], true)
end

-- Shift pressed or released while an item tooltip is up: redraw it with or without the details.
local mod = CreateFrame("Frame")
pcall(mod.RegisterEvent, mod, "MODIFIER_STATE_CHANGED")
mod:SetScript("OnEvent", function(_, _, key)
  if key and not key:find("SHIFT") then return end
  local tt = GameTooltip
  if tt and tt.IsShown and tt:IsShown() and tt.GetItem and select(2, tt:GetItem()) and tt.RefreshData then pcall(tt.RefreshData, tt) end
end)

-- Hook item tooltips every way a client may fill them: the newer tooltip system, the classic OnTooltipSetItem script, and right
-- after the usual ways an item gets into GameTooltip (bags, character, links, vendors, loot, auction house, mail, trade). Some
-- clients have the newer system's table without routing every tooltip through it, so all are hooked; the header line already
-- in the tooltip stops a second copy.
local function HasLines(tt)
  local nm = tt.GetName and tt:GetName()
  if not nm then return false end
  for i = 1, (tt.NumLines and tt:NumLines()) or 0 do
    local fs = _G[nm .. "TextLeft" .. i]
    local t = fs and fs.GetText and fs:GetText()
    if t and t:sub(1, #"LevelSmith · ") == "LevelSmith · " then return true end   -- disenchant or material lines
  end
  return false
end
local function OnItem(tt, data)
  if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
  local link
  if tt.GetItem then local _, l = tt:GetItem(); link = l end
  if not link and type(data) == "table" then
    link = data.hyperlink
    if not link and data.id then link = select(2, ItemInfo(data.id)) end
  end
  if not link or HasLines(tt) then return end
  local before = (tt.NumLines and tt:NumLines()) or 0
  local ok, err = pcall(LS.AddDisenchantLines, tt, link)
  if not ok then LS.lastError = err end
  if LS.AddMaterialLines then                                       -- materials: how to get them and the same trip
    ok, err = pcall(LS.AddMaterialLines, tt, link)
    if not ok then LS.lastError = err end
  end
  if ((tt.NumLines and tt:NumLines()) or 0) > before and tt.IsShown and tt:IsShown() then tt:Show() end   -- resize to the new lines
end
LS.DisenchantTooltipHook = OnItem
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
  pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, OnItem)
end
for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
  if tt and tt.HookScript then pcall(tt.HookScript, tt, "OnTooltipSetItem", OnItem) end
end
if hooksecurefunc and GameTooltip then
  for _, m in ipairs({ "SetBagItem", "SetInventoryItem", "SetHyperlink", "SetItemByID", "SetMerchantItem", "SetBuybackItem",
      "SetLootItem", "SetLootRollItem", "SetAuctionItem", "SetAuctionSellItem", "SetInboxItem", "SetSendMailItem",
      "SetTradePlayerItem", "SetTradeTargetItem", "SetQuestItem", "SetQuestLogItem", "SetGuildBankItem" }) do
    if type(GameTooltip[m]) == "function" then pcall(hooksecurefunc, GameTooltip, m, function(self) OnItem(self) end) end
  end
end

-- Bags changed: the route's needs may have too.
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "BAG_UPDATE_DELAYED")
pcall(ev.RegisterEvent, ev, "SKILL_LINES_CHANGED")
ev:SetScript("OnEvent", function() needs = nil end)

-- Your bags: sell, disenchant or vendor? ------------------------------------------------------------------------------
-- The same verdict as the tooltip, as data. Returns nil for items that can't be disenchanted; else
-- { action = "auction" | "disenchant" | "vendor" | "unknown", value = copper the best way, vendor = copper, ... }.
local function Action(v)
  if not v.de then return (v.ah and (not v.vendor or v.ah > v.vendor)) and "auction" or "unknown" end
  if v.need and v.enchanter then return (v.ah and v.ah > v.de * 1.5) and "auction" or "disenchant" end
  local how, best = "disenchant", v.de
  if v.ah and v.ah > best then how, best = "auction", v.ah end
  if v.vendor and v.vendor > best then how = "vendor" end
  return how
end
function LS.ItemAdvice(link, bound)
  local res = LS.DisenchantResults(link)
  if not res then return nil end
  local id = tonumber(tostring(link):match("item:(%d+)"))
  local de, unpriced = LS.DisenchantValue(res)
  local vendor = select(11, ItemInfo(link))
  if type(vendor) ~= "number" or vendor <= 0 then vendor = nil end
  local ah = not bound and ItemAuction(link, id) or nil
  if ah then ah = ah * 0.95 end
  local n = EnchantNeeds()
  local need
  for _, r in ipairs(res) do if not need and n[r.id] and r.chance >= 0.2 then need = T.Commas(n[r.id]) .. " " .. (NAME[r.id] or "") end end
  local v = { id = id, link = link, de = de, unpriced = unpriced, vendor = vendor, ah = ah, bound = bound, enchanter = n.skill ~= nil, need = need }
  v.action = Action(v)
  v.value = (v.action == "auction" and ah) or (v.action == "disenchant" and de) or (v.action == "vendor" and vendor) or nil
  v.text, v.col = LS.DisenchantVerdict(v)
  return v
end

local function Bags()
  local CC = C_Container
  local out = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local n = (CC and CC.GetContainerNumSlots and Safe(CC.GetContainerNumSlots, bag)) or (GetContainerNumSlots and Safe(GetContainerNumSlots, bag)) or 0
    for slot = 1, (type(n) == "number" and n or 0) do
      local link = (CC and CC.GetContainerItemLink and Safe(CC.GetContainerItemLink, bag, slot)) or (GetContainerItemLink and Safe(GetContainerItemLink, bag, slot))
      if type(link) == "string" then
        local info = CC and CC.GetContainerItemInfo and Safe(CC.GetContainerItemInfo, bag, slot)
        local bound = type(info) == "table" and info.isBound or false
        out[#out + 1] = { link = link, bound = bound }
      end
    end
  end
  return out
end

-- Every gear item in your bags with its verdict, best gain first. Returns list, summary
-- { auction = n, disenchant = n, vendor = n, unknown = n, gain = copper over vendoring everything, enchanter = bool }.
function LS.BagAdvice()
  local list, sum = {}, { auction = 0, disenchant = 0, vendor = 0, unknown = 0, gain = 0 }
  for _, b in ipairs(Bags()) do
    local v = LS.ItemAdvice(b.link, b.bound)
    if v then
      v.name = tostring(b.link):match("%[(.-)%]") or ("item " .. tostring(v.id))
      v.gain = (v.value or 0) - (v.vendor or 0)
      list[#list + 1] = v
      sum[v.action] = (sum[v.action] or 0) + 1
      if v.action ~= "vendor" and v.gain > 0 then sum.gain = sum.gain + v.gain end
      sum.enchanter = sum.enchanter or v.enchanter
    end
  end
  table.sort(list, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.name < b.name end)
  return list, sum
end

-- One line for the chat: what to do with the gear in your bags, or nil when there's nothing worth saying.
function LS.BagSummary()
  local list, s = LS.BagAdvice()
  if #list == 0 or (s.auction + s.disenchant) == 0 then return nil end
  local parts = {}
  if s.disenchant > 0 then
    parts[#parts + 1] = (s.enchanter and ("disenchant " .. s.disenchant) or (s.disenchant .. " worth more as dust (ask an enchanter)"))
  end
  if s.auction > 0 then parts[#parts + 1] = "auction " .. s.auction end
  if s.vendor > 0 then parts[#parts + 1] = "vendor " .. s.vendor end
  return #list .. " gear item" .. (#list == 1 and "" or "s") .. " in your bags: " .. table.concat(parts, ", ")
    .. (s.gain > 0 and (", about " .. T.Money(s.gain) .. " more than vendoring them all") or "") .. ". /ls bags lists them."
end
