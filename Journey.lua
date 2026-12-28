-- The way to a trainer or a spot, leg by leg (desktop only): on foot, by flight, boat, zeppelin, skyship or tram. Nav.lua and Way.lua
-- lead to one point; this plans the points in between, moves on from one to the next and draws the path on the world map and minimap.
--   LS.PlanWay(from, to)   the quickest legs between two places { continent, x, y } in the world, and the seconds they take
--   LS.wayLegs, LS.wayAt   the legs of the way you're on, and which one
-- Flights: only the ones this character has discovered are used. The game's own map knows them; a flight master's map, once opened,
-- tells too. When neither has said so yet, NavTo says what flying would save instead of leaving you on a long walk without a word.
-- Walking parts follow Walk.lua's paths. Where it has none (off its maps), they are straight lines.
local _, LS = ...
local nav = LS.nav
local NavTo, NavStop = LS.NavTo, LS.NavStop
LS.navAuto = "arrow"                                          -- our own arrow says what to board; TomTom and the map pin are a choice in Settings
local FASTEST = 45                                            -- more than anything flies
local WALK, RIDE, DETOUR = 7, 11.2, 1.3                       -- yards a second on foot and mounted; roads are longer than straight lines
local STOP = 20                                               -- seconds to talk to a flight master
local NEAR, DOCK, THERE = 25, 45, 250                         -- yards: a point reached, a dock reached, a ship's other end reached
local ROUND = 60                                              -- yards: a stop of a farming round reached
local BEND, OFF, LOST = 12, 45, 200                           -- yards: a bend reached, off the path, so far off that everything is planned again
local sqrt, min, max, huge = math.sqrt, math.min, math.max, math.huge

local function Dist(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
local function World(map, x, y)
  if not (map and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, c, v = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
  if not (ok and c and v) then return nil end
  local okXY, wx, wy = pcall(v.GetXY, v)
  if okXY and type(wx) == "number" and type(wy) == "number" then return { c, wx, wy } end
end
local function Here()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
  if not (ok and map) then return nil end
  local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
  if not (ok2 and pos) then return nil end
  local ok3, x, y = pcall(pos.GetXY, pos)
  if ok3 and type(x) == "number" and type(y) == "number" and (x ~= 0 or y ~= 0) then return World(map, x, y) end
end
LS.WorldHere = Here

-- Planning ------------------------------------------------------------------
-- Places you can walk between share a land: a continent, but Teldrassil is an island of its own.
local function Land(c, x, y) return c == 1 and x > 8400 and y > -1300 and "teldrassil" or c end

-- the flight masters this character can use, seen on a flight master's map
local function Flights()
  local db, name = LS.DB(), (UnitName and UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")
  db.flights = db.flights or {}
  db.flights[name] = db.flights[name] or {}
  return db.flights[name]
end
local function Side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A" end
local function Pace() return (UnitLevel and UnitLevel("player") or 1) >= 40 and RIDE or WALK end
LS.WayPace = Pace
local function Nodes(fn, map)
  if not (fn and map) then return {} end
  local ok, nodes = pcall(fn, map)
  return ok and type(nodes) == "table" and nodes or {}
end
-- What the game's map shows as discovered. Believed once it has marked at least one of your side's as undiscovered: a map that marks
-- none may just not say.
local sure, names = false, {}                                 -- names: what the game calls each flight master, in its language
local function ReadFlights()
  local M = C_TaxiMap
  if not (M and M.GetTaxiNodesForMap) then return end
  local side, seen, open, maps = Side(), {}, false, { 1414, 1415 }
  local function Read(map)
    for _, n in ipairs(Nodes(M.GetTaxiNodesForMap, map)) do
      local f = n.nodeID and LS.FLIGHTS[n.nodeID]
      if f and (f[2] == side or f[2] == "B") then
        if n.name then names[n.name] = n.nodeID end
        seen[n.nodeID] = not n.isUndiscovered
        open = open or n.isUndiscovered == true
      end
    end
  end
  for _, map in ipairs(maps) do Read(map) end
  if not next(seen) then                                      -- the continents show none: ask zone by zone
    local asked = {}
    for _, f in pairs(LS.FLIGHTS) do if not asked[f[6]] then asked[f[6]] = true; Read(f[6]) end end
  end
  if not open then return end
  sure = true
  local known = Flights()
  for id, yes in pairs(seen) do if yes then known[id] = true end end
end
local function NoteFlights()                                  -- a flight master's map is open
  local M, known, S = C_TaxiMap, Flights(), Enum and Enum.FlightPathState or {}
  local function Read(map)
    local any = false
    for _, n in ipairs(Nodes(M and M.GetAllTaxiNodes, map)) do
      if n.nodeID and LS.FLIGHTS[n.nodeID] then
        any = true
        if n.state == (S.Current or 0) or n.state == (S.Reachable or 1) then known[n.nodeID] = true end
      end
    end
    return any
  end
  if Read(GetTaxiMapID and GetTaxiMapID() or nil) or Read(1463) or Read(1464) then return end      -- its own map, or the game's two flight maps
  if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType) then return end                       -- the older window: names only
  for id, f in pairs(LS.FLIGHTS) do if f[2] == Side() or f[2] == "B" then names[f[1]] = names[f[1]] or id end end
  for i = 1, NumTaxiNodes() or 0 do
    local id, kind = names[TaxiNodeName(i) or ""], TaxiNodeGetType(i)
    if id and (kind == "CURRENT" or kind == "REACHABLE") then known[id] = true end
  end
end

-- all: as if every flight master of your side were discovered
function LS.PlanWay(from, to, all)
  local side = Side()
  local pace = Pace()
  local places, rides = { from, to }, {}                      -- place: { continent, x, y, id }; rides[place] = the rides that leave from it
  local function Add(c, x, y, id) places[#places + 1] = { c, x, y, id = id } return #places end
  -- yards on foot, or nil when you can't walk there. Between docks and flight masters they are known beforehand
  if to.flood == nil then to.flood = LS.WalkFlood(to) or false end
  if from.flood == nil then from.flood = LS.WalkFlood(from) or false end
  local ends = { from.flood, to.flood }
  local function Walk(a, b)
    local p, q, yards = places[a], places[b], nil
    if a < 3 and ends[a] then yards = LS.WalkYards(ends[a], q)
    elseif b < 3 and ends[b] then yards = LS.WalkYards(ends[b], p)
    elseif p.id and q.id then yards = LS.WALKS[p.id] and LS.WALKS[p.id][q.id] or LS.WALKS[q.id] and LS.WALKS[q.id][p.id] end
    if yards == huge or yards == 0 and a > 2 and b > 2 then return nil end               -- 0 between known places: no way; else you stand there
    return yards or Dist(p[2], p[3], q[2], q[3]) * DETOUR
  end
  local known, at = all and LS.FLIGHTS or Flights(), {}
  for id in pairs(known) do
    local f = LS.FLIGHTS[id]
    if f and (f[2] == side or f[2] == "B") then at[id] = Add(f[3], f[4], f[5], id) end
  end
  for _, p in ipairs(LS.FLIGHTPATHS) do
    local a, b = at[p[1]], at[p[2]]
    if a and b then
      rides[a] = rides[a] or {}
      local line = { places[a][1], places[a][2], places[a][3] }
      for _, v in ipairs(p[4]) do line[#line + 1] = v end
      line[#line + 1] = places[b][2]; line[#line + 1] = places[b][3]
      table.insert(rides[a], { to = b, secs = p[3], kind = "fly", name = LS.FLIGHTS[p[2]][1], lines = { line },
        map = { LS.FLIGHTS[p[1]][6], LS.FLIGHTS[p[1]][7], LS.FLIGHTS[p[1]][8] } })
    end
  end
  for n, s in ipairs(LS.SHIPS) do
    if s[2] == side or s[2] == "B" then
      local a, b = Add(s[3][2], s[3][3], s[3][4], 1000 + n), Add(s[4][2], s[4][3], s[4][4], 2000 + n)
      rides[a] = { { to = b, secs = s[5], kind = s[1], name = s[4][1], lines = s[6], map = { s[3][5], s[3][6], s[3][7] } } }
    end
  end

  -- the quickest way from place 1 to place 2 (Dijkstra)
  local cost, back, done = { 0 }, {}, {}
  while true do
    local at_, best
    for i in pairs(cost) do if not done[i] and (not best or cost[i] < best) then at_, best = i, cost[i] end end
    if not at_ or at_ == 2 then break end
    done[at_] = true
    local p = places[at_]
    local land = Land(p[1], p[2], p[3])
    for i, q in ipairs(places) do
      if not done[i] and Land(q[1], q[2], q[3]) == land then
        local yards = Walk(at_, i)
        local c = yards and best + yards / pace
        if c and c < (cost[i] or huge) then cost[i], back[i] = c, { from = at_ } end
      end
    end
    for _, r in ipairs(rides[at_] or {}) do
      local flying = r.kind == "fly" and back[at_] and back[at_].ride and back[at_].ride.kind == "fly"
      local c = best + r.secs + ((r.kind ~= "fly" or flying) and 0 or STOP)
      if not done[r.to] and c < (cost[r.to] or huge) then cost[r.to], back[r.to] = c, { from = at_, ride = r } end
    end
  end
  if not cost[2] then return nil end

  local legs, i = {}, 2
  while back[i] do
    local b = back[i]
    local p, q, r = places[b.from], places[i], b.ride
    local leg = { kind = r and r.kind or "walk", name = r and r.name, map = r and r.map, from = p, to = q, secs = cost[i] - cost[b.from], lines = {} }
    for k, l in ipairs(r and r.lines or { { p[1], p[2], p[3], q[2], q[3] } }) do leg.lines[k] = l end
    local after = legs[1]
    if after and leg.kind == "fly" and after.kind == "fly" then                                     -- over several flight masters: one ride
      for _, l in ipairs(after.lines) do leg.lines[#leg.lines + 1] = l end
      leg.name, leg.to, leg.secs = after.name, after.to, leg.secs + after.secs
      legs[1] = leg
    elseif after and leg.kind == "walk" and after.kind == "walk" then                               -- on foot past a flight master: one walk
      leg.to, leg.secs, leg.lines = after.to, leg.secs + after.secs, { { p[1], p[2], p[3], after.to[2], after.to[3] } }
      legs[1] = leg
    else table.insert(legs, 1, leg) end
    i = b.from
  end
  return legs, cost[2]
end

-- On the way -----------------------------------------------------------------
local goal                                                    -- { target, place, rank, key }: where the way ends
local BOARD = { boat = "Take the boat to %s", zeppelin = "Take the zeppelin to %s", skyship = "Take the skyship to %s", tram = "Take the tram to %s",
                fly = "Fly to %s" }

local function Quiet(fn, ...)
  local say, refresh = LS.Say, LS.Refresh
  LS.Say, LS.Refresh, LS.wayMoving = function() end, nil, true
  local ok, err = pcall(fn, ...)
  LS.Say, LS.Refresh, LS.wayMoving = say, refresh, nil
  if not ok then error(err, 0) end
end
local FindPaths
function LS.WayLoop() return goal and goal.loop end
local function Leg() return LS.wayLegs and LS.wayLegs[LS.wayAt] end
-- what to do now, for the arrow
function LS.WayText()
  local leg = Leg()
  if not leg then return nil end
  if leg.kind == "walk" then
    local after = LS.wayLegs[LS.wayAt + 1]
    if leg.round then return leg.name end
    if after and after.round then after = nil end
    local jump = leg.path and leg.path.jump
    if jump and leg.next < jump then                          -- the only portal on foot, up into the tree or down to the dock
      return leg.path[jump * 2 - 1] > 9400 and "Take the portal to Darnassus" or "Take the portal to Rut'theran Village"
    end
    return after and BOARD[after.kind]:format(after.name) or goal.target.name
  end
  return BOARD[leg.kind]:format(leg.name)
end
-- the point the arrow leads to: the end of a walk, or the place where you board
local function Point()
  local leg = Leg()
  if leg.kind == "walk" then
    if leg.round then return goal.loop[leg.round] end
    local after = LS.wayLegs[LS.wayAt + 1]
    if not after or after.round then return goal.target end
    leg = after
  end
  return { name = BOARD[leg.kind]:format(leg.name), zone = leg.name, map = leg.map[1], x = leg.map[2], y = leg.map[3], title = BOARD[leg.kind]:format(leg.name) }
end
local OwnArrow
local function Lead()
  local g = goal
  local p = Point()
  if nav.target and nav.target.map == p.map and nav.target.x == p.x and nav.target.y == p.y then return end
  Quiet(NavTo, p, g.rank, g.key)
  LS.navTarget = g.target                                     -- for the rest of the guide the way still leads to the trainer
  OwnArrow()
end
-- The walks of the way get their paths in the background, the one you're on first. leg.path = { x, y, x, y, ... }, leg.rest[i] = yards from
-- point i to its end; false when there is none, and then it's a straight line
function FindPaths()
  for i = LS.wayAt or 1, #(LS.wayLegs or {}) do
    local leg = LS.wayLegs[i]
    if leg.kind == "walk" and leg.path == nil then
      LS.WalkPath(leg.from, leg.to, function(path)
        leg.path = path or false
        if path then
          leg.rest, leg.next = { [#path / 2] = 0 }, 2
          for k = #path / 2 - 1, 1, -1 do leg.rest[k] = leg.rest[k + 1] + (k + 1 == path.jump and 0 or Dist(path[k * 2 - 1], path[k * 2], path[k * 2 + 1], path[k * 2 + 2])) end
        end
        FindPaths()
      end)
      return
    end
  end
end
-- A farming round (FarmRun.lua): t.loop = { { c, wx, wy, name, zone, map, x, y }, ..., at = the stop the way there leads to }. Its walks follow
-- the way there as legs of their own, once round and back to where it began; then it starts over, until you stop it.
local function AddLoop(legs, loop)
  local n, pace = #loop, Pace()
  legs.there = #legs
  for k = 0, n - 1 do
    local a, i = loop[(loop.at + k - 1) % n + 1], (loop.at + k) % n + 1
    local b = loop[i]
    local from, to = { a.c, a.wx, a.wy }, { b.c, b.wx, b.wy }
    legs[#legs + 1] = { kind = "walk", round = i, name = b.name, from = from, to = to, secs = Dist(a.wx, a.wy, b.wx, b.wy) * DETOUR / pace,
      lines = { { a.c, a.wx, a.wy, b.wx, b.wy } } }
  end
  return legs
end
local choosing                                                -- a trainer being chosen in the background (below)
local function SetLegs(legs)
  LS.WalkHalt()
  choosing = nil
  LS.wayLegs, LS.wayAt = legs, legs and 1 or nil
  FindPaths()
end
-- Follows the path from p: moves on to the bend ahead and says how far you are from the line
local function Follow(leg, p)
  local path, best = leg.path, huge
  if not path then return 0 end
  for k = max(2, leg.next - 1), min(#path / 2, leg.next + 6) do
    local ax, ay, bx, by = path[k * 2 - 3], path[k * 2 - 2], path[k * 2 - 1], path[k * 2]
    local dx, dy = bx - ax, by - ay
    local n = dx * dx + dy * dy
    local t = n > 0 and max(0, min(1, ((p[2] - ax) * dx + (p[3] - ay) * dy) / n)) or 0
    local d = Dist(p[2], p[3], ax + t * dx, ay + t * dy)
    if d < best - 1 and k ~= path.jump then best, leg.next = d, k end
  end
  while leg.next < #path / 2 and leg.next + 1 ~= path.jump and Dist(p[2], p[3], path[leg.next * 2 - 1], path[leg.next * 2]) < BEND do leg.next = leg.next + 1 end
  return best
end

local function OffLine(leg, p)                                -- yards between you and a ride's line
  local best = huge
  for _, l in ipairs(leg.lines) do
    if l[1] == p[1] then
      for k = 2, #l - 3, 2 do
        local ax, ay, bx, by = l[k], l[k + 1], l[k + 2], l[k + 3]
        local dx, dy = bx - ax, by - ay
        local n = dx * dx + dy * dy
        local t = n > 0 and max(0, min(1, ((p[2] - ax) * dx + (p[3] - ay) * dy) / n)) or 0
        best = min(best, Dist(p[2], p[3], ax + t * dx, ay + t * dy))
      end
    end
  end
  return best
end

local function Same(a, b)
  if not (a and b) or #a - (a.at or 1) ~= #b - (b.at or 1) then return false end
  for i = 0, #b - (b.at or 1) do if a[(a.at or 1) + i].kind ~= b[(b.at or 1) + i].kind or a[(a.at or 1) + i].name ~= b[(b.at or 1) + i].name then return false end end
  return true
end
local function Replan(p)
  local loop = goal.loop
  if loop then                                                -- back to the stop of the round that is nearest now
    local best = huge
    for i, s in ipairs(loop) do
      local d = s.c == p[1] and Dist(p[2], p[3], s.wx, s.wy) or huge
      if d < best then best, loop.at = d, i end
    end
    goal.target, goal.place = loop[loop.at], { loop[loop.at].c, loop[loop.at].wx, loop[loop.at].wy }
  end
  local legs = LS.PlanWay(p, goal.place)
  if not legs or #legs == 0 then return end
  if loop then AddLoop(legs, loop) end
  local old = LS.wayLegs
  if old then old.at = LS.wayAt end
  local changed = not Same(old, legs)
  SetLegs(legs)
  Lead()
  return changed
end

local since = 0
local function Travel(elapsed)
  if not goal then return end
  if nav.target == nil then goal = nil; SetLegs(nil) return end
  local p = Here()
  if not p or (UnitOnTaxi and UnitOnTaxi("player")) then return end
  local leg = Leg()
  if not leg then return end
  local d = p[1] == leg.to[1] and Dist(p[2], p[3], leg.to[2], leg.to[3]) or huge
  local last = LS.wayAt == #LS.wayLegs
  if goal.loop and leg.kind == "walk" and (leg.round or LS.wayAt == LS.wayLegs.there) then
    local reached = d < ROUND and LS.wayAt or nil             -- the next stop, or the one after it when you cut the corner
    local n = LS.wayLegs[LS.wayAt + 1]
    if n and Dist(p[2], p[3], n.to[2], n.to[3]) < ROUND and p[1] == n.to[1] then reached = LS.wayAt + 1 end
    if reached then
      local r = LS.wayLegs[reached].round or goal.loop.at
      if reached == #LS.wayLegs then goal.loop.at = r; SetLegs(AddLoop({}, goal.loop)) else LS.wayAt = reached + 1; FindPaths() end
      since = 0
      goal.target = goal.loop[LS.wayLegs[LS.wayAt].round]
      Lead(); return
    end
  end
  if leg.kind == "walk" then
    if not goal.loop and d < (last and 20 or DOCK) or goal.loop and not leg.round and LS.wayAt ~= LS.wayLegs.there and d < DOCK then
      if last then
        LS.Say("arrived at " .. goal.target.name .. ".")
        LS.NavStop()
        return
      end
      LS.wayAt = LS.wayAt + 1; Lead(); return
    end
    since = since + elapsed
    local off = Follow(leg, p)
    if leg.path then
      if off > LOST and since > 3 then since = 0; Replan(p)
      elseif off > OFF and since > 3 then since = 0; leg.from, leg.path = p, nil; LS.WalkHalt(); FindPaths() end
    elseif leg.path == false and since > 8 then since = 0; Replan(p) end
  elseif d < THERE and not (leg.from[1] == p[1] and Dist(p[2], p[3], leg.from[2], leg.from[3]) < d) then
    if last then LS.NavStop() else LS.wayAt = LS.wayAt + 1; Lead() end
  elseif (leg.kind == "fly" or leg.kind == "tram") and not (leg.from[1] == p[1] and Dist(p[2], p[3], leg.from[2], leg.from[3]) < 150)
      or (leg.kind ~= "fly" and leg.kind ~= "tram" and OffLine(leg, p) > 400) then
    Replan(p)                                                 -- landed somewhere else, or walked away from the dock
  end
end

-- The arrow: which way, how far, what to do there, and how long the rest takes
local TAU = math.pi * 2
local function Put(fs, text) if fs.lsText ~= text then fs.lsText = text; fs:SetText(text) end end
local function ArrowTick(self, elapsed)
  self.t = (self.t or 0) + elapsed
  if self.t < 0.05 then return end
  self.t = 0
  local leg = Leg()
  if not (goal and leg) then return end
  Put(self.sub, LS.WayText())
  local secs = 0
  local steps = LS.wayLegs.there or #LS.wayLegs                -- without the walks of a farming round
  for i = LS.wayAt, steps do secs = secs + LS.wayLegs[i].secs end
  local rest = max(1, math.floor(secs / 60 + 0.5))
  Put(self.hint, goal.tip and leg.kind == "walk" and GetTime() % 12 < 6 and "Open a flight map once, so flights count" or leg.round and ("Farming round, stop %d of %d"):format(leg.round, #goal.loop)
    or steps > 1 and ("Step %d of %d, about %d min"):format(LS.wayAt, steps, rest) or goal.target.zone)
  local p = Here()
  local to, more = leg.kind == "walk" and leg.to or leg.from, 0
  if leg.kind == "walk" and leg.path then                     -- to the next bend; the yards count to the end
    to, more = { leg.to[1], leg.path[leg.next * 2 - 1], leg.path[leg.next * 2] }, leg.rest[leg.next]
  end
  if UnitOnTaxi and UnitOnTaxi("player") then self.tex:Hide(); Put(self.dist, "On the way") return end
  if not p or p[1] ~= to[1] then self.tex:Hide(); Put(self.dist, p and "On the way" or "?") return end
  local north, west = to[2] - p[2], to[3] - p[3]
  local d = sqrt(north * north + west * west)
  if leg.kind ~= "walk" and d < DOCK then self.tex:Hide(); Put(self.dist, leg.kind == "fly" and "Fly" or "Wait here") return end
  if leg.kind ~= "walk" and leg.kind ~= "fly" and d > 150 then self.tex:Hide(); Put(self.dist, "On the way") return end
  Put(self.dist, ("%d yd"):format(math.floor(d + more)))
  local facing = GetPlayerFacing and GetPlayerFacing()
  self.tex:SetShown(facing ~= nil)
  if facing then self.tex:SetRotation((math.atan2 or math.atan)(west, north) - facing) end    -- both count against the clock from north
end

function OwnArrow()                                           -- our arrow shows the legs, whoever put it on the screen
  local arrow = _G[LS.arrowName or "LevelSmithArrow"]
  if goal and arrow and nav.provider == "arrow" and arrow:GetScript("OnUpdate") ~= ArrowTick then
    arrow:SetScript("OnUpdate", ArrowTick)
    LS.DressArrow()
  end
end

local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(self, elapsed)
  self.t = (self.t or 0) + elapsed
  if self.t < 0.25 then return end
  local t = self.t
  self.t = 0
  Travel(t)
  if not goal then self:Hide() end
  OwnArrow()
  if LS.DrawWay then LS.DrawWay() end
end)

-- What flights this character isn't known to have would save: minutes, and where the first one leaves
local function MissedFlights(from, to, secs)
  if secs < 180 or (not sure and next(Flights())) then return nil end
  local legs, best = LS.PlanWay(from, to, true)
  if not best or secs - best < 90 then return nil end
  for _, l in ipairs(legs) do
    if l.kind == "fly" and not Flights()[l.from.id] or l.kind == "fly" and not Flights()[l.to.id] then
      return math.floor((secs - best) / 60 + 0.5), LS.FLIGHTS[l.from.id][1]
    end
  end
end

function LS.NavTo(t, rank, key)
  goal = nil; SetLegs(nil)
  local from, place = Here(), t and World(t.map, t.x / 100, t.y / 100)
  local legs, secs
  if from and place then legs, secs = LS.PlanWay(from, place) end
  if not legs or #legs == 0 then
    NavTo(t, rank, key)
    if LS.DrawWay then LS.DrawWay() end
    return
  end
  if nav.target then LS.NavStop() end
  goal = { target = t, place = place, rank = rank, key = rank and (key or LS.prof) or nil, loop = t.loop }
  if t.loop then AddLoop(legs, t.loop) end
  SetLegs(legs)
  since = 0
  Lead()
  LS.Say(("heading to %s (%s), about %d min."):format(t.name, t.zone, max(1, math.floor(secs / 60 + 0.5))))
  for _, l in ipairs(legs) do if l.kind ~= "walk" then LS.Say(BOARD[l.kind]:format(l.name) .. ".") end end
  local save, where = MissedFlights(from, place, secs)
  if save then
    LS.Say(sure and ("Flying would save about %d min, but you haven't discovered those flights yet."):format(save)
      or ("Flying could save about %d min. Open the flight map at %s once, so your flights count."):format(save, where))
  end
  goal.tip = save and not sure
  if t.warn then LS.Say(t.warn) end
  ticker:Show()
  if LS.DrawWay then LS.DrawWay() end
  if LS.Refresh then LS.Refresh() end
end
function LS.NavStop()
  if LS.wayMoving then NavStop() return end                   -- only the point the arrow leads to changes
  local arrow = _G[LS.arrowName or "LevelSmithArrow"]
  if arrow and arrow.tex then arrow.tex:Show() end
  goal = nil; SetLegs(nil); LS.WalkForget()
  NavStop()
  if LS.DrawWay then LS.DrawWay() end
end

-- Which trainer ---------------------------------------------------------------
-- The guide takes the trainer who is nearest in a straight line (State.lua). Here it is the one you get to first, by the way there: from
-- Rut'theran Village the straight line ends outside Darnassus' far gate, while the trainers inside are much closer to the portal.
-- The eight nearest in a straight line are compared, in the background, and again once you are somewhere else.
local PickTrainer, GoTrainer = LS.PickTrainer, LS.GoTrainer
local AGAIN, PAUSE = 300, 60                                  -- yards from where it was worked out; seconds between two goes
local picks, spots, atOnce = {}, {}, false
local function Quickest(list, here, anywhere)
  local near = {}                                             -- here.flood: the walks from here, worked out once for all of them
  for i, t in ipairs(list) do
    if spots[t] == nil then spots[t] = World(t.map, t.x / 100, t.y / 100) or false end
    local w = spots[t]
    if w and w[1] == here[1] then near[#near + 1] = { i = i, w = w, d = Dist(here[2], here[3], w[2], w[3]) } end
  end
  if #near == 0 and anywhere then                             -- none on this continent: by ship
    for i, t in ipairs(list) do if spots[t] then near[#near + 1] = { i = i, w = spots[t], d = 0 } end end
  end
  table.sort(near, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.i < b.i end)
  local best, least
  for k = 1, min(8, #near) do
    if least and near[k].d / FASTEST > least then break end   -- even a straight flight there takes longer
    local _, secs = LS.PlanWay(here, { near[k].w[1], near[k].w[2], near[k].w[3] })
    if secs and (not least or secs < least) then best, least = near[k].i, secs end
  end
  return best, least
end
-- Of each list the place you get to first and the seconds it takes, worked out in the background: done({ { place, secs }, ... }).
-- Returns false when that has to wait (on your way somewhere, in combat, another search); pressed = the player asked for it: now.
function LS.Nearest(lists, done, pressed)
  local here = Here()
  if not here or not pressed and (goal or choosing or (InCombatLockdown and InCombatLockdown())) then return false end
  choosing = "errand"
  LS.WalkRun(function()
    local out = {}
    for k, list in ipairs(lists) do
      local i, secs = Quickest(list, here, true)
      out[k] = { list[i or 1], secs }                         -- no way known from here (on a rock, in a cave): the first
    end
    return out
  end, function(out)
    choosing = nil
    LS.WalkForget()
    done(out or {})
  end, pressed)
  return true
end
function LS.PickTrainer(rank)
  local t, i, n = PickTrainer(rank)
  local db = LS.PDB()
  if n < 2 or (db.trainer and db.trainer[rank]) then return t, i, n end       -- the only one, or the player's own choice
  local here = Here()
  if not here then return t, i, n end
  local key, list, now = LS.prof .. ":" .. rank, LS.TrainersFor(rank), GetTime()
  local e = picks[key]
  if e and e.c ~= here[1] then e = nil end
  local far = not e or Dist(e.x, e.y, here[2], here[3]) > AGAIN
  local function Keep(best) e = { c = here[1], x = here[2], y = here[3], at = now, i = best or i }; picks[key] = e end
  if far and atOnce then Keep(Quickest(list, here))
  elseif far and not goal and not choosing and not (e and now - e.at < PAUSE) and not (UnitOnTaxi and UnitOnTaxi("player"))
      and not (InCombatLockdown and InCombatLockdown()) then
    choosing = key
    LS.WalkRun(function() return Quickest(list, here) end, function(best)
      choosing = nil
      LS.WalkForget()
      Keep(best)
      if LS.Refresh then LS.Refresh() end
    end)
  end
  if e and list[e.i] then return list[e.i], e.i, n end
  return t, i, n
end
local function AtOnce(fn, arg)                                -- pressed before that was done: work it out now
  atOnce = true
  local ok, t = pcall(fn, arg)
  atOnce = false
  if not ok then error(t, 0) end
  return t
end
function LS.GoTrainer(arg) AtOnce(GoTrainer, arg) end
function LS.TrainerNow(rank) return AtOnce(LS.PickTrainer, rank) end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TAXIMAP_OPENED", "TAXI_NODE_STATUS_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
local function Count() local n = 0 for _ in pairs(Flights()) do n = n + 1 end return n end
ev:SetScript("OnEvent", function(_, event)
  C_Timer.After(event == "PLAYER_ENTERING_WORLD" and 2 or 0, function()
    local had = Count()
    pcall(event == "TAXIMAP_OPENED" and NoteFlights or ReadFlights)
    local leg = Leg()
    if Count() > had and goal then
      goal.tip = nil
      local p = Here()
      if p and leg and leg.kind == "walk" and not (UnitOnTaxi and UnitOnTaxi("player")) then Replan(p) end       -- a new flight may be quicker
    end
  end)
end)
