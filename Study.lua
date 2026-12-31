-- Learn and craft (desktop only): gear upgrades from recipes this character doesn't know yet but could get, for it and for your alts.
-- The Gear page shows them on its second tab. Where recipes come from: Patterns.lua.
--   LS.StudyPlan(plan)     { crafts = professions looked at, mine = {...}, alts = {...} }; plan = LS.GearPlan(), whose gear has to be beaten
--   LS.StudyText(u, all)   how to get the recipe, in words
--   LS.GoStudy(u)          the way there
-- Shown are recipes at the profession's skill or a little above it. Easy ones to get weigh more than far or rare ones.
local _, LS = ...
local T = LS.T
local min, max = math.min, math.max

local AHEAD, YOUNGER = 15, 20                                 -- skill points above yours; levels below the wearer's still worth a look
local EACH = 4                                                -- per alt
local FAR = 600                                               -- seconds: a longer trip is asked about first
local STAND = { [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }

-- Where sellers stand: map, x, y. The merchants' camps: method.gg and metaforge.app agree (December 2026). Vayn Moongaze: warcrafttavern.com.
-- The rest: metaforge.app. Everybody else is in Vendors.lua, or has only a zone.
local PLACE = {
  ["Pawani"] = { 1413, 49.6, 29.6 }, ["Jim'bek"] = { 1413, 49.6, 29.6 }, ["Gor'mak"] = { 1413, 49.8, 29.6 }, ["Fizzlefuse"] = { 1413, 49.8, 29.6 },
  ["Daniel Stitchsong"] = { 1433, 10.0, 72.6 }, ["Mivin Shadowweave"] = { 1433, 10.0, 72.8 }, ["Stondry Darkhammer"] = { 1433, 10.4, 74.6 },
  ["Fritz Fizzle"] = { 1433, 10.4, 74.6 }, ["Vayn Moongaze"] = { 2521, 64, 36 }, ["Wenna Silkbeard"] = { 1437, 25.6, 25.8 },
  ["Masat T'andr"] = { 1435, 26.2, 31.6 }, ["Meilosh"] = { 1448, 65.7, 2.8 }, ["George Candarte"] = { 1424, 92.0, 38.4 },
  ["Gearcutter Cogspinner"] = { 1455, 68.2, 44.2 }, ["Veenix"] = { 1442, 58.2, 51.6 }, ["Xizzer Fizzbolt"] = { 1452, 60.8, 38.4 },
}
for _, v in ipairs(LS.VENDORS) do PLACE[v.name] = PLACE[v.name] or { v.map, v.x, v.y } end

-- "sellers/price/reputation" of a vendor's recipe, also for Wares.lua's
function LS.RecipeSellers(r, all)
  local who, cost, rep = r.from:match("^([^/]*)/([^/]*)/(.*)$")
  r.sellers = {}
  for i in who:gmatch("%d+") do r.sellers[#r.sellers + 1] = all[tonumber(i)] end
  r.favor, r.coin = tonumber(cost:match("^(%d+)F$")), tonumber(cost)
  r.token = not r.favor and not r.coin and cost ~= "" and cost or nil
  r.stand, r.with = tonumber(rep:match("^%d")), rep:sub(2)
  if r.with == "" then r.with = nil end
end

local data                                                    -- [profession] = { { rid, item, skill, level, sheet, kind, bound, ... } }, made when first needed
local function Data()
  if data then return data end
  data = {}
  for prof, text in pairs(LS.PATTERNS) do
    local list = {}
    for line in text:gmatch("[^\n]+") do
      local rid, item, skill, level, sheet, kind, more = line:match("^(%d+),(%d+),(%d+),(%d+),(%d+),(%u)(.*)$")
      local bound, rest = more:match("^(b?):?(.*)$")
      local r = { rid = tonumber(rid), item = tonumber(item), skill = tonumber(skill), level = tonumber(level), sheet = tonumber(sheet), kind = kind,
                  bound = bound == "b", from = rest }
      if r.sheet == 0 then r.sheet = nil end
      if kind == "V" then LS.RecipeSellers(r, LS.PATTERN_SELLERS) end
      list[#list + 1] = r
    end
    data[prof] = list
  end
  LS.PATTERNS = nil
  return data
end

LS.StudyData = Data

local function Side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A" end
-- The seller to name: of your side, in the zone you are in when there is one, else one we can lead to
local function Seller(r)
  local side, zone, best, worth = Side(), GetRealZoneText and GetRealZoneText() or "", nil, -1
  for _, s in ipairs(r.sellers) do
    if s[3] == side or s[3] == "B" then
      local w = (LS.L10N and LS.L10N.Tr(s[2]) or s[2]) == zone and 2 or PLACE[s[1]] and 1 or 0
      if w > worth then best, worth = s, w end
    end
  end
  return best, worth == 2
end

-- How easy a recipe is to get, 0 to 1, and what to say about it: nil when there is no way for this character
local function Reach(r)
  local price = not r.bound and r.sheet and LS.AuctionPrice(r.sheet) or nil
  if r.kind == "T" then return 1 end
  local ease, seller, here
  if r.kind == "V" then
    seller, here = Seller(r)
    if seller then
      ease = r.coin and 0.8 or 0.6
      if r.stand then ease = r.stand >= 7 and 0.25 or 0.5 end
      if r.token then ease = 0.3 end
      if here then ease = min(1, ease + 0.15) end
    end
  elseif r.kind == "Q" then ease = 0.6
  elseif r.kind == "D" then ease = 0.45
  end
  if price then ease = max(ease or 0, 0.85) end
  if not ease and not r.bound and r.sheet then ease = 0.35 end       -- the other side's vendor sells it, or only players do
  return ease, seller, price
end

LS.StudyReach = Reach

local function Better(a, b)
  if a.worth ~= b.worth then return a.worth > b.worth end
  return a.rid < b.rid
end
local function Best(wearer, list, mailed, had)
  local best, level = {}, wearer.level or 0
  for _, e in ipairs(list) do
    local r = e.r
    if r.level <= level and r.level >= level - YOUNGER then
      local u = LS.AltFit(wearer, r.item)
      if u and (not mailed or LS.CanMail(r.item)) and u.gain > (had[u.slotName] or 0) * 1.1 then
        u.worth = (u.gain - (had[u.slotName] or 0)) * e.ease
        u.rid = r.rid
        u.prof, u.kind, u.r, u.seller, u.price, u.at, u.wearer = e.prof, r.kind, r, e.seller, e.price, e.at, wearer
        local b = best[u.slotName]
        if not b then b = {}; best[u.slotName] = b end
        if not b.easy or Better(u, b.easy) then b.easy = u end
        if not b.top or u.gain > b.top.gain or (u.gain == b.top.gain and Better(u, b.top)) then b.top = u end
      end
    end
  end
  local out = {}
  for _, b in pairs(best) do                                 -- the one worth the trouble, and a clearly better one that's harder to get
    out[#out + 1] = b.easy
    if b.top ~= b.easy and b.top.gain > b.easy.gain * 1.25 then out[#out + 1] = b.top end
  end
  table.sort(out, Better)
  return out
end

function LS.StudyPlan(plan)
  local me, out, list = LS.CharDB(), { crafts = 0, mine = {}, alts = {} }, {}
  for _, c in ipairs(plan.crafts) do
    local rows = c.read and Data()[c.key]
    if rows then
      out.crafts = out.crafts + 1
      local known = me.makes[c.key]
      for _, r in ipairs(rows) do
        if not known[r.rid] and r.skill <= c.skill + AHEAD then
          local ease, seller, price = Reach(r)
          local at = r.skill > c.skill and r.skill or nil
          if ease then list[#list + 1] = { r = r, prof = c.key, ease = at and ease * 0.8 or ease, seller = seller, price = price, at = at } end
        end
      end
    end
  end
  if #list == 0 then return out end
  local had = {}                                              -- what the recipes you know already give, by who wears it
  for _, u in ipairs(plan.gear) do had[me] = had[me] or {}; had[me][u.slotName] = u.gain end
  for _, u in ipairs(plan.send) do had[u.wearer] = had[u.wearer] or {}; had[u.wearer][u.slotName] = u.gain end
  out.mine = Best(me, list, false, had[me] or {})
  for _, c in ipairs(plan.alts) do
    if not c.noAlt and c.gear and c.level then
      for i, u in ipairs(Best(c, list, true, had[c] or {})) do if i <= EACH then u.turn = i; out.alts[#out.alts + 1] = u end end
    end
  end
  table.sort(out.alts, function(a, b)                         -- every alt's best first, then their second ones
    if a.turn ~= b.turn then return a.turn < b.turn end
    if a.worth ~= b.worth then return a.worth > b.worth end
    if a.rid ~= b.rid then return a.rid < b.rid end
    return a.wearer.name < b.wearer.name
  end)
  return out
end

-- In words ------------------------------------------------------------------------------------------------------------------
local function With(r) return r.with or (Side() == "H" and "Durotar Supply and Logistics" or "Azeroth Commerce Authority") end
local function Sold(u)
  local r, s = u.r, u.seller
  local cost = r.coin and T.Money(r.coin) or r.favor and (r.favor .. " Merchant's Favor") or r.token
  local text = cost and ("Buy the recipe from %s, %s, for %s."):format(s[1], s[2], cost) or ("Buy the recipe from %s, %s."):format(s[1], s[2])
  if r.stand then text = text .. (" Needs %s with %s."):format(STAND[r.stand], With(r)) end
  return text
end
function LS.StudyText(u, all)
  local r = u.r
  if r.sheet then LS.ItemName(r.sheet) end                    -- have its name ready for a click
  local auction = u.price and ("Buy the recipe on the auction house, about %s."):format(T.Money(u.price))
  local other = r.kind == "T" and "Learn the recipe from a trainer." or r.kind == "V" and u.seller and Sold(u)
    or r.kind == "Q" and ("The recipe comes from the quest %s."):format(r.from) or r.kind == "D" and ("The recipe drops from %s."):format(r.from)
  if not other then return auction or "Look for the recipe on the auction house." end
  if not auction then
    return all and r.kind == "D" and not r.bound and other .. " Players may sell it on the auction house too." or other
  end
  if all then return auction .. " " .. other end
  return u.r.coin and u.seller and u.r.coin <= u.price and other or auction
end

-- The way there ---------------------------------------------------------------------------------------------------------------
local function Minutes(secs) return max(1, math.floor(secs / 60 + 0.5)) end
local function Rank(skill) return skill >= 225 and "Artisan" or skill >= 150 and "Expert" or skill >= 50 and "Journeyman" or "Apprentice" end
local function Trainers(u)
  local out, side = {}, Side() == "H" and "horde" or "alliance"
  for _, t in ipairs((LS.PROFS[u.prof].trainers or {})[Rank(u.r.skill)] or {}) do if t.side == side or t.side == "both" then out[#out + 1] = t end end
  return out
end
function LS.GoStudy(u)
  local r = u.r
  if LS.navTarget then LS.NavStop() end
  local places = {}
  if r.kind == "T" then places = Trainers(u)
  elseif u.seller and PLACE[u.seller[1]] then
    local p = PLACE[u.seller[1]]
    places[1] = { name = u.seller[1], zone = u.seller[2], map = p[1], x = p[2], y = p[3] }
  end
  local sheet = not r.bound and r.sheet or nil
  if #places == 0 then
    LS.Say(LS.StudyText(u, true))
    if sheet and (u.price or r.kind == "A" or r.kind == "V" and not u.seller) then LS.GoBuy(sheet, 1) end
    return
  end
  local function Go(p) LS.NavTo({ name = p.name, zone = p.zone, map = p.map, x = p.x, y = p.y, warn = p.warn, title = "Learn " .. u.name .. ": " .. p.name }) end
  local ok = LS.Nearest({ places }, function(got)
    local p, secs = got[1] and got[1][1] or places[1], got[1] and got[1][2]
    if not u.price and secs and secs <= FAR then LS.Say(LS.StudyText(u)) Go(p) return end
    local options = { { title = p.name .. ", " .. p.zone, text = secs and ("about %d min away"):format(Minutes(secs)) or "a long trip", go = function() Go(p) end } }
    if u.price then
      table.insert(options, 1, { title = "Auction house", text = ("about %s"):format(T.Money(u.price)), go = function() LS.GoBuy(sheet, 1) end })
      if r.coin then options[2].text = options[2].text .. (", about %s"):format(T.Money(r.coin)) end
    end
    LS.AskWay(u.name, LS.StudyText(u, true), options)
  end, true)
  if not ok then LS.Say("the way can't be worked out here. Try again outside.") end
end
