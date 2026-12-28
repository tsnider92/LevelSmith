-- Farm now (desktop edition only): leads to the best round for a material and keeps leading you round it, stop by stop, until you stop it.
-- The rounds go through the areas a material is known for (FarmLoops.lua), or through the spots where you looted it yourself. Exact places of
-- single herbs and veins aren't published anywhere we may use, so a round leads through where they grow, not from one to the next.
--   LS.GoFarm(id)       what "Farm now" and a right-click on a material do
--   LS.CanFarmNow(id)   true, or false and why not
--   LS.FarmRounds(id)   the rounds for a material that suit your side and level
local _, LS = ...
local T = LS.T
local FAR, WORTH = 180, 20                                    -- seconds further that need asking; how many of it a trip is judged by
local OWN, APART, MOST = 5, 40, 40                            -- your own spots: enough for a round, yards between two, how many are kept
local min, max, huge = math.min, math.max, math.huge

local ORE = { [2835] = 2770, [2840] = 2770, [2836] = 2771, [2841] = 2771, [2842] = 2775, [2838] = 2772, [3575] = 2772, [3859] = 2772,
              [7912] = 3858, [3860] = 3858, [1206] = 2771, [1210] = 2771, [3864] = 2772, [7909] = 3858, [7910] = 3858 }      -- what is mined for it
local LEVELS = { Duskwood = { 18, 30 } }                    -- not in Farm.lua
local HERB, MINED = { herb = true }, { ore = true, stone = true, bar = true, gem = true }

local function Dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
local function Minutes(secs) return max(1, math.floor((secs or 0) / 60 + 0.5)) end
local function Side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A" end
local function OnMap(map, c, x, y)
  if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(x, y), map)
  if not (ok and pos) then return nil end
  local px, py = pos:GetXY()
  return px * 100, py * 100
end
local function Stop(map, c, x, y, name, zone)
  local px, py = OnMap(map, c, x, y)
  return px and { c = c, wx = x, wy = y, name = name, zone = zone, map = map, x = px, y = py } or nil
end

function LS.CanFarmNow(id)
  local e = LS.FarmPlan(nil, { { id = id, name = LS.ItemName(id), missing = 1 } })[1]
  if not e then return false end
  return e.ok, e.why
end

-- Your own spots ------------------------------------------------------------------------------------------------------
-- Farm.lua keeps the average place per zone; a round needs each place, so they are written down here as well.
local LearnLoot = LS.LearnLoot
function LS.LearnLoot()
  local db, was = LS.DB(), {}
  local map = C_Map and C_Map.GetBestMapForUnit and LS.Safe(C_Map.GetBestMapForUnit, "player")
  for id, per in pairs(db.farm2 or {}) do was[id] = per[map] and per[map].k or 0 end
  local n = LearnLoot()
  local here = n > 0 and map and LS.WorldHere and LS.WorldHere()
  if not here then return n end
  for id, per in pairs(db.farm2 or {}) do
    if per[map] and (per[map].k or 0) > (was[id] or 0) then
      db.farmAt = db.farmAt or {}
      db.farmAt[id] = db.farmAt[id] or {}
      local list = db.farmAt[id][map] or {}
      db.farmAt[id][map] = list
      local near
      for _, p in ipairs(list) do if p[1] == here[1] and Dist(p[2], p[3], here[2], here[3]) < APART then near = true end end
      if not near then
        list[#list + 1] = { here[1], math.floor(here[2]), math.floor(here[3]), GetSubZoneText and GetSubZoneText() or "" }
        if #list > MOST then table.remove(list, 1) end
      end
    end
  end
  return n
end
local function OwnRounds(id, out)
  for map, list in pairs((LS.DB().farmAt or {})[id] or {}) do
    if #list >= OWN then
      local zone = ((LS.DB().farm2 or {})[id] or {})[map]
      zone = zone and zone.zone or ""
      local rest, stops = {}, {}
      for i = max(1, #list - 14), #list do rest[#rest + 1] = list[i] end
      local at = table.remove(rest, 1)
      while at do                                             -- from each spot to the nearest one left
        stops[#stops + 1] = Stop(map, at[1], at[2], at[3], at[4] ~= "" and at[4] or zone, zone)
        local best, d = nil, huge
        for i, p in ipairs(rest) do
          local q = p[1] == at[1] and Dist(at[2], at[3], p[2], p[3]) or huge
          if q < d then best, d = i, q end
        end
        at = best and table.remove(rest, best) or nil
      end
      local yards = 0
      for i, s in ipairs(stops) do local n = stops[i % #stops + 1]; yards = yards + Dist(s.wx, s.wy, n.wx, n.wy) * 1.2 end
      if #stops >= 3 then out[#out + 1] = { zone = zone, stops = stops, yards = yards, n = #stops, own = true } end
    end
  end
end

-- The rounds that suit you: { zone, stops, yards, n = about how many places of it one round passes }; high = what is above your level
function LS.FarmRounds(id)
  local out, high = {}, nil
  OwnRounds(id, out)
  local src, f = ORE[id] or id, LS.FARM[id]
  if not f then return out end
  local side, level = Side(), UnitLevel and UnitLevel("player") or 1
  for _, l in ipairs(LS.LOOPS) do
    local zone, map, c, kind, yards, places = unpack(l)
    local z = LS.LOOPZONES[zone]
    local n
    local open = kind:find(" open", 1, true) and true or nil                       -- through the whole zone, its areas aren't known
    if open then kind = kind:sub(1, -6) end
    if kind == "cloth " .. id then n = 10
    elseif kind == "herb" and HERB[f.kind] or kind == "ore" and MINED[f.kind] then
      local all = 0
      for item, k in pairs(z[2]) do                              -- items 1 and 2: other herbs and other ore, only counted
        if (item == 1 or item > 2 and LS.FARM[item].kind == "herb") == (kind == "herb") then all = all + k end
      end
      n = z[2][src] and places * z[2][src] / all
    end
    if n and (z[1] == "B" or z[1] == side) then
      local lv = LS.ZONE_LV[zone] or LEVELS[zone]
      if lv and lv[1] > level + 2 then high = high or zone
      else
        local stops = {}
        for i = 1, #l.stops, 3 do stops[#stops + 1] = Stop(map, c, l.stops[i], l.stops[i + 1], l.stops[i + 2], zone) end
        if #stops * 3 == #l.stops then out[#out + 1] = { zone = zone, stops = stops, yards = yards, n = max(1, n), open = open } end
      end
    end
  end
  return out, high
end

-- Going ---------------------------------------------------------------------------------------------------------------
local on                                                      -- the round under way: { loop, id }
local function Go(id, r, at)
  local loop = { at = at }
  for i, s in ipairs(r.stops) do loop[i] = s end
  local s = loop[at]
  local name = LS.ItemName(id)
  for _, e in ipairs(loop) do e.title = "Farm " .. name .. " (LevelSmith)" end
  s.loop = loop
  LS.NavTo(s)
  s.loop = nil
  on = { loop = loop, id = id }
  LS.Say(r.own and ("Farming %s: a round through the spots where you looted it."):format(name)
    or r.open and ("Farming %s: a round all over %s. Which parts have the most isn't known, so look around on the way."):format(name, r.zone)
    or ("Farming %s: a round through the areas it is known for. Look around on the way."):format(name))
end
function LS.FarmingNow() return on and LS.WayLoop() == on.loop and on.id or nil end

local function Nearest(r, here)
  local best, d = 1, huge
  for i, s in ipairs(r.stops) do
    local q = s.c == here[1] and Dist(s.wx, s.wy, here[2], here[3]) or huge
    if q < d then best, d = i, q end
  end
  return best, d
end
-- Is there a round for it that you can do? The zone it is in, or nil. Asked for every material on the screen, so kept for a few seconds
local known, knownAt = {}, 0
local function FarmNow(id)
  if GetTime() - knownAt > 5 then known, knownAt = {}, GetTime() end
  if known[id] == nil then
    known[id] = false
    if LS.CanFarmNow(id) then
      local rounds, here = LS.FarmRounds(id), LS.WorldHere and LS.WorldHere()
      local best, d
      for _, r in ipairs(rounds) do
        local _, q = Nearest(r, here or { -1, 0, 0 })
        if not d or q < d then best, d = r, q end
      end
      known[id] = best and best.zone or false
    end
  end
  return known[id] or nil
end
function LS.FarmNow(id)                                       -- an error here must not keep a list from showing its materials
  if not id then return nil end
  local ok, zone = pcall(FarmNow, id)
  if ok then return zone end
  LS.Trouble(zone)
  known[id] = false
end
local waiting, asked = nil, 0
local GoFarm = LS.GoFarm
function LS.GoFarm(id)
  if LS.FarmingNow() == id then LS.NavStop() return true end                       -- pressed again: stop
  local name, here = LS.ItemName(id), LS.WorldHere()
  local can, why = LS.CanFarmNow(id)
  if not can then
    if why then LS.Say(("you can't farm %s yet: %s."):format(name, why)) return false end
    return GoFarm(id)
  end
  local rounds, high = LS.FarmRounds(id)
  if #rounds == 0 or not here then
    if LS.LearnedSpots(id)[1] and LS.LearnedSpots(id)[1].x then return GoFarm(id) end
    LS.Say(high and ("%s is found in %s, but the mobs there are above your level."):format(name, high)
      or ("no farming round for %s yet. Hover it for the usual spots. Loot it in %d places and LevelSmith makes a round of them."):format(name, OWN))
    return false
  end
  if waiting == id and GetTime() - asked < 20 then return true end                -- pressed again while it's being worked out
  if LS.navTarget then LS.NavStop() end
  LS.Say(("looking for the best farming round for %s..."):format(name))
  for _, r in ipairs(rounds) do r.at, r.d = Nearest(r, here) end
  table.sort(rounds, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.zone < b.zone end)
  local lists = {}
  for i = 1, min(6, #rounds) do lists[i] = { rounds[i].stops[rounds[i].at] } end
  waiting, asked = id, GetTime()
  local ok = LS.Nearest(lists, function(got)
    if waiting ~= id then return end
    waiting = nil
    local near, best
    for i in ipairs(lists) do
      local r = rounds[i]
      r.secs = got[i] and got[i][2]
      if r.secs then
        r.total = r.secs + WORTH * r.yards / LS.WayPace() / r.n * (r.own and 0.7 or 1)                -- your own spots are sure ones
        if not near or r.secs < near.secs then near = r end
        if not best or r.total < best.total then best = r end
      end
    end
    if not near then LS.Say("the way can't be worked out here. Try again outside.") return end
    if best ~= near and best.secs > near.secs + FAR then
      local function Option(r, text) return { title = r.zone, text = text:format(Minutes(r.secs)), go = function() Go(id, r, r.at) end } end
      LS.AskWay("Farm " .. name, "There is more of it further away.", {
        Option(near, "about %d min away"), Option(best, "about %d min away, more of it on each round") })
    else Go(id, best, best.at) end
  end, true)
  if not ok then waiting = nil; LS.Say("the way can't be worked out here. Try again outside.") end
  return true
end
