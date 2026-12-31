-- Auction prices from TradeSkillMaster where Auctionator has none, else LevelSmith's own (Scan.lua). Desktop only: State.lua is shared and reads Auctionator.
-- LS.AuctionPrice asks "Auctionator" by name, so here it gets one that also knows TSM's prices, and everything that uses it follows.
-- TSM's own add-on API: TSM_API.GetCustomPriceValue(source, "i:<item>") returns copper, or nil when it knows nothing.
local _, LS = ...
if not setfenv or not LS.AuctionPrice then return end

local SOURCES = { "DBMinBuyout", "DBRecent", "DBMarket" }              -- the cheapest one now, then what it usually goes for
local KEEP = 60                                                        -- seconds an answer is kept
local known = {}

local function TSM() return type(TSM_API) == "table" and type(TSM_API.GetCustomPriceValue) == "function" and TSM_API or nil end
function LS.TSMPrice(id)
  local api = TSM()
  if not api or type(id) ~= "number" then return nil end
  local now = GetTime and GetTime() or 0
  local k = known[id]
  if k and now - k.at < KEEP then return k.price end
  local price
  for _, src in ipairs(SOURCES) do
    local ok, p = pcall(api.GetCustomPriceValue, src, "i:" .. id)
    if ok and type(p) == "number" and p > 0 then price = p break end
  end
  known[id] = { at = now, price = price }
  return price
end

local function Real() local A = Auctionator; return A and A.API and A.API.v1 end
local both = { API = { v1 = { GetAuctionPriceByItemID = function(who, id)
  local api = Real()
  if api then
    local ok, p = pcall(api.GetAuctionPriceByItemID, who, id)
    if ok and type(p) == "number" and p > 0 then return p end
  end
  return LS.TSMPrice(id) or LS.OwnPrice(id)
end } } }
setfenv(LS.AuctionPrice, setmetatable({}, { __index = function(_, k)
  if k == "Auctionator" then return both end
  return _G[k]
end }))

local Source = LS.PriceSource
function LS.OtherPrices() return Source() or (TSM() and "TradeSkillMaster") or nil end
function LS.PriceSource() return LS.OtherPrices() or (LS.OwnPrices() and "LevelSmith") or nil end
LS.OwnPrice, LS.OwnPrices = function() end, function() end      -- Scan.lua has the real ones
