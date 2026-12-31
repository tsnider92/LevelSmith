-- Walking paths (desktop only): the way on foot round cliffs, walls and water, along roads where they aren't much longer.
-- WalkMaps.lua holds the maps, made from the game's terrain, buildings and bridges by tools/walkmaps. A cell is 8.33 yards wide; 16 x 16
-- cells are a block. Each connected part of a block is a region with one centre cell. A path is found over the regions first, then cell
-- by cell inside the blocks along it, a few milliseconds a frame.
--   LS.WalkFlood(place)            what it costs to walk from a place { continent, x, y } to each region, or nil off the maps
--   LS.WalkYards(flood, place)     yards on foot from there to a place; nil when unknown, math.huge when you can't walk there
--   LS.WalkPath(from, to, done)    finds the path in the background; done({ x, y, x, y, ... }, yards) or done(nil). path.jump = the point a
--                                  portal takes you to; the yards leave that jump out
--   LS.WalkHalt(), LS.WalkForget() drop the search under way, and the decoded maps too
local _, LS = ...
local CELL, MID = 25 / 3, 32 * 1600 / 3                       -- yards; world 0 is the middle of 64 tiles
local COST = { [0] = 1.4, 1, 3.5 }                           -- open ground, road, water
local DIAG, HUGE = math.sqrt(2), math.huge
local LAYER, ROW = 2 ^ 24, 4096                               -- cell number = layer * LAYER + y * ROW + x
local JUMP = 12                                               -- cells: a link longer than this is a portal
local FIRST = 40                                              -- decoded cells are characters from here on: 0 nothing, else 1 + kind * 4 + open to the east (1) and south (2)
local floor, abs, min, max, sqrt = math.floor, math.abs, math.min, math.max, math.sqrt
local byte, sub, rep = string.byte, string.sub, string.rep

local running                                                 -- the search under way
local tick = 0
local function Breathe()                                      -- in a background search: go on next frame when this one's share is used up
  tick = tick + 1
  if tick < 60 then return end
  tick = 0
  if running and coroutine.running() == running.co and debugprofilestop() > running.till then coroutine.yield() end
end

-- The maps -------------------------------------------------------------------
-- characters of the data: 92 printable ones, worth 0 to 91
local DIGIT, n = {}, 0
for c = 32, 126 do if c ~= 34 and c ~= 92 and c ~= 93 then DIGIT[c] = n; n = n + 1 end end
local function Two(s, at) return DIGIT[byte(s, at)] * 92 + DIGIT[byte(s, at + 1)] end

local RUN = {}                                                -- a character stands for 1 to 7 equal cells, the last one for 32 empty ones
for c, d in pairs(DIGIT) do RUN[c] = d < 91 and rep(string.char(FIRST + floor(d / 7)), d % 7 + 1) or rep(string.char(FIRST), 32) end
local maps = {}
local function Map(c)
  if maps[c] ~= nil then return maps[c] end
  local W = LS.WALK and LS.WALK[c]
  if not W then maps[c] = false return false end
  local m = { rows = {}, blocks = {}, W = W, cross = {} }
  -- regions: centre cell, and links to later regions with their cost
  local s, at, x, y, l, to, cost = W.regions, 1, {}, {}, {}, {}, {}
  local i, len = 0, #s
  while at <= len do
    Breathe()                                                 -- a tenth of a second for a continent: not in one frame
    i = i + 1
    x[i], y[i] = Two(s, at), Two(s, at + 2)
    local k = DIGIT[byte(s, at + 4)]
    l[i] = k % 4
    to[i], cost[i] = to[i] or {}, cost[i] or {}
    at = at + 5
    for _ = 1, floor(k / 4) do
      local j, w = i + Two(s, at), Two(s, at + 2)
      to[j], cost[j] = to[j] or {}, cost[j] or {}
      local a, b = to[i], to[j]
      a[#a + 1] = j; cost[i][#a] = w
      b[#b + 1] = i; cost[j][#b] = w
      at = at + 4
    end
  end
  m.x, m.y, m.l, m.to, m.cost, m.centre = x, y, l, to, cost, {}
  for r = 1, i do Breathe(); m.centre[l[r] * LAYER + y[r] * ROW + x[r]] = r end
  maps[c] = m
  return m
end
-- the 256 cells of a block as a string, or false
local function Block(m, l, bx, by)
  local key = l * 65536 + by * 256 + bx
  local b = m.blocks[key]
  if b ~= nil then return b end
  local row = m.rows[l * 256 + by]
  if not row then
    row = {}
    local s, at = m.W[l] and m.W[l][by] or "", 1
    while at <= #s do
      local size = Two(s, at + 2)
      row[Two(s, at)] = { at + 4, at + 3 + size }
      at = at + 4 + size
    end
    m.rows[l * 256 + by] = row
  end
  local span = row[bx]
  if not span then m.blocks[key] = false return false end
  local out, s = {}, m.W[l][by]
  for at = span[1], span[2] do out[#out + 1] = RUN[byte(s, at)] end
  b = table.concat(out)
  m.blocks[key] = b
  return b
end
local function Cell(m, l, x, y)
  local b = m.blocks[l * 65536 + floor(y / 16) * 256 + floor(x / 16)]
  if b == nil then b = Block(m, l, floor(x / 16), floor(y / 16)) end
  return b and byte(b, y % 16 * 16 + x % 16 + 1) - FIRST or 0
end
-- ways between layers: ramps, bridge ends, stairs. By cell, for a block row at a time
local function Cross(m, id)
  local y = floor(id % LAYER / ROW)
  local by = floor(y / 16)
  local t = m.cross[by]
  if not t then
    t = {}
    m.cross[by] = t
    for add = -1, 1 do                                        -- a link is kept with its first cell; the other end can lie in the next row
      local s = m.W.cross[by + add] or ""
      local at, bx, stop = 1, 0, 0
      while at <= #s do
        if at >= stop then bx, stop, at = Two(s, at), at + 4 + 3 * Two(s, at + 2), at + 4 end
        local n = DIGIT[byte(s, at)] * 8464 + Two(s, at + 1)  -- place in the block + 256 * (layer + 4 * the other's layer + 16 * which way)
        local k = floor(n / 256)
        local ax, ay, d = bx * 16 + n % 16, (by + add) * 16 + floor(n / 16) % 16, floor(k / 16)
        local a, b = k % 4 * LAYER + ay * ROW + ax, floor(k / 4) % 4 * LAYER + (ay + floor(d / 3) - 1) * ROW + ax + d % 3 - 1
        for _, e in ipairs({ { a, b }, { b, a } }) do
          if floor(e[1] % LAYER / ROW / 16) == by then t[e[1]] = t[e[1]] or {}; table.insert(t[e[1]], e[2]) end
        end
        at = at + 3
      end
    end
    for _, e in ipairs(m.W.links or {}) do                    -- lifts and portals: { cell, cell, cost }
      for k = 1, 2 do
        if floor(e[k] % LAYER / ROW / 16) == by then t[e[k]] = t[e[k]] or {}; table.insert(t[e[k]], { e[3 - k], e[3] }) end
      end
    end
  end
  return t[id]
end

-- Search --------------------------------------------------------------------
-- a heap of numbers, the smallest first
local function Push(h, v, id)
  local i = h.n + 1
  h.n = i
  while i > 1 do
    local p = floor(i / 2)
    if h[p] <= v then break end
    h[i], h.id[i] = h[p], h.id[p]
    i = p
  end
  h[i], h.id[i] = v, id
end
local function Pop(h)
  local top, id, size = h[1], h.id[1], h.n - 1
  local v, vid = h[size + 1], h.id[size + 1]
  h.n = size
  local i = 1
  while true do
    local c = i * 2
    if c > size then break end
    if c < size and h[c + 1] < h[c] then c = c + 1 end
    if h[c] >= v then break end
    h[i], h.id[i] = h[c], h.id[c]
    i = c
  end
  h[i], h.id[i] = v, vid
  return top, id
end
local function Heap() return { n = 0, id = {} } end

-- calls fn(cell, steps, its cost) for each cell next to this one that you can walk to
local function Around(m, id, fn)
  local l = floor(id / LAYER)
  local r = id - l * LAYER
  local y = floor(r / ROW)
  local x = r - y * ROW
  local v = Cell(m, l, x, y)
  if v == 0 then return end
  local c = COST[floor((v - 1) / 4)]
  local w, no = Cell(m, l, x - 1, y), Cell(m, l, x, y - 1)
  local east, south = (v - 1) % 2 == 1, (v - 1) % 4 >= 2
  local west, north = w > 0 and (w - 1) % 2 == 1, no > 0 and (no - 1) % 4 >= 2
  local e, s = east and Cell(m, l, x + 1, y) or 0, south and Cell(m, l, x, y + 1) or 0
  local function K(k) return (c + COST[floor((k - 1) / 4)]) / 2 end
  if east then fn(id + 1, 1, K(e)) end
  if west then fn(id - 1, 1, K(w)) end
  if south then fn(id + ROW, 1, K(s)) end
  if north then fn(id - ROW, 1, K(no)) end
  -- over a corner only where both ways round it are open
  if east and south and (e - 1) % 4 >= 2 and (s - 1) % 2 == 1 then fn(id + ROW + 1, DIAG, K(Cell(m, l, x + 1, y + 1))) end
  if west and south and (w - 1) % 4 >= 2 then
    local k = Cell(m, l, x - 1, y + 1)
    if k > 0 and (k - 1) % 2 == 1 then fn(id + ROW - 1, DIAG, K(k)) end
  end
  if east and north and (no - 1) % 2 == 1 then
    local k = Cell(m, l, x + 1, y - 1)
    if k > 0 and (k - 1) % 4 >= 2 then fn(id - ROW + 1, DIAG, K(k)) end
  end
  if west and north then
    local k = Cell(m, l, x - 1, y - 1)
    if k > 0 and (k - 1) % 4 == 3 then fn(id - ROW - 1, DIAG, K(k)) end
  end
  local more = Cross(m, id)
  if more then
    for _, k in ipairs(more) do
      if type(k) == "table" then fn(k[1], 1, k[2])
      else
        local kl = floor(k / LAYER)
        local kr = k - kl * LAYER
        local kv = Cell(m, kl, kr % ROW, floor(kr / ROW))
        if kv > 0 then fn(k, 1, K(kv)) end
      end
    end
  end
end

-- the cells you may be standing on at a place: one in each layer, or the nearest ones when there is nothing right there
local function Stand(m, x, y)
  local cx, cy = floor((MID - y) / CELL), floor((MID - x) / CELL)
  for far = 0, 8 do
    local out, best = {}, {}
    for dy = -far, far do
      for dx = -far, far do
        if max(abs(dx), abs(dy)) == far then
          for l = 0, 3 do
            local d = dx * dx + dy * dy
            if Cell(m, l, cx + dx, cy + dy) > 0 and d < (best[l] or HUGE) then best[l] = d; out[l] = l * LAYER + (cy + dy) * ROW + cx + dx end
          end
        end
      end
    end
    if next(out) then return out end
  end
end
-- the regions whose centres are close to a place, with the cost to get there
local function Regions(m, x, y)
  local start = Stand(m, x, y)
  if not start then return nil end
  local bx, by = floor((MID - y) / CELL / 16), floor((MID - x) / CELL / 16)
  local g, heap, out = {}, Heap(), {}
  for _, id in pairs(start) do g[id] = 0; Push(heap, 0, id) end
  while heap.n > 0 do
    local w, id = Pop(heap)
    if w <= g[id] then
      Breathe()
      local r = m.centre[id]
      if r then out[r] = w end
      Around(m, id, function(k, steps, c)
        local kr = k % LAYER
        if abs(floor(kr % ROW / 16) - bx) < 2 and abs(floor(kr / ROW / 16) - by) < 2 then
          local t = w + steps * c
          if t < (g[k] or HUGE) then g[k] = t; Push(heap, t, k) end
        end
      end)
    end
  end
  return next(out) and out or nil, start
end

local function Middle(id)                                     -- where a cell is in the world
  local r = id % LAYER
  return MID - (floor(r / ROW) + 0.5) * CELL, MID - (r % ROW + 0.5) * CELL
end
local function Jumps(a, b)
  local ax, ay = Middle(a); local bx, by = Middle(b)
  return max(abs(ax - bx), abs(ay - by)) > JUMP * CELL
end

function LS.WalkFlood(p)
  local m = Map(p[1])
  local start = m and Regions(m, p[2], p[3])
  if not start then return nil end
  local g, heap = {}, Heap()
  for r, w in pairs(start) do g[r] = w; Push(heap, w, r) end
  while heap.n > 0 do
    local w, r = Pop(heap)
    if w <= g[r] then
      Breathe()
      local cost = m.cost[r]
      for i, k in ipairs(m.to[r]) do
        local t = w + cost[i]
        if t < (g[k] or HUGE) then g[k] = t; Push(heap, t, k) end
      end
    end
  end
  return { c = p[1], x = p[2], y = p[3], g = g }
end
local doors = {}                                              -- by dock or flight master: the regions round it, the same in every search
function LS.WalkYards(flood, p)
  if not flood or flood.c ~= p[1] then return nil end
  local straight = sqrt((flood.x - p[2]) ^ 2 + (flood.y - p[3]) ^ 2)
  if straight < 200 then return straight * 1.3 end
  p.near = p.near or p.id and doors[p.id] or Regions(Map(p[1]), p[2], p[3])
  if p.id then doors[p.id] = p.near end
  if not p.near then return nil end
  local best = HUGE
  for r, w in pairs(p.near) do if flood.g[r] then best = min(best, flood.g[r] + w) end end
  for _, e in ipairs(Map(p[1]).W.links or {}) do              -- by portal it can be nearer than the straight line
    local ax, ay = Middle(e[1]); local bx, by = Middle(e[2])
    if sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) > JUMP * CELL then
      local function To(x, y, q) return sqrt((x - q[1]) ^ 2 + (y - q[2]) ^ 2) end
      local from, to = { flood.x, flood.y }, { p[2], p[3] }
      straight = min(straight, To(ax, ay, from) + To(bx, by, to), To(bx, by, from) + To(ax, ay, to))
    end
  end
  return max(straight, best * CELL / 1.5)                    -- costs count open ground as 1.4 and follow the grid
end

-- the blocks along the quickest way over the regions
local function Corridor(m, from, to)
  local a, b = Regions(m, from[2], from[3]), Regions(m, to[2], to[3])
  if not (a and b) then return nil end
  local gx, gy = (MID - to[3]) / CELL, (MID - to[2]) / CELL
  local function Rest(r) return sqrt((m.x[r] - gx) ^ 2 + (m.y[r] - gy) ^ 2) end
  local g, back, heap = {}, {}, Heap()
  for r, w in pairs(a) do g[r] = w; Push(heap, w + Rest(r), r) end
  local best, last, done = HUGE, nil, {}
  while heap.n > 0 do
    local f, r = Pop(heap)
    if f >= best then break end
    if not done[r] then
      done[r] = true
      Breathe()
      local w = g[r]
      if b[r] and w + b[r] < best then best, last = w + b[r], r end
      local cost = m.cost[r]
      for i, k in ipairs(m.to[r]) do
        local t = w + cost[i]
        if t < (g[k] or HUGE) then g[k], back[k] = t, r; Push(heap, t + Rest(k), k) end
      end
    end
  end
  if not last then return nil end
  local blocks, r = {}, last
  local function Open(x, y)
    for dy = -1, 1 do for dx = -1, 1 do blocks[(floor(y / 16) + dy) * 256 + floor(x / 16) + dx] = true end end
  end
  Open(gx, gy); Open((MID - from[3]) / CELL, (MID - from[2]) / CELL)
  while r do Open(m.x[r], m.y[r]); r = back[r] end
  return blocks
end

-- cost of the straight line between two cells of one layer, or nil when something is in the way
local function Straight(m, a, b)
  local l = floor(a / LAYER)
  if floor(b / LAYER) ~= l then return nil end
  local ra, rb = a % LAYER, b % LAYER
  local x, y, x2, y2 = ra % ROW, floor(ra / ROW), rb % ROW, floor(rb / ROW)
  local dx, dy = abs(x2 - x), abs(y2 - y)
  local sx, sy = x2 > x and 1 or -1, y2 > y and 1 or -1
  local steps, sum, err = dx + dy, 0, dx - dy
  local v = Cell(m, l, x, y)
  sum = COST[floor((v - 1) / 4)]
  for _ = 1, steps do                                         -- through every cell the line touches
    if err > 0 or (err == 0 and dx >= dy) then
      if sx > 0 then if (v - 1) % 2 ~= 1 then return nil end end
      x = x + sx; err = err - 2 * dy
      v = Cell(m, l, x, y)
      if v == 0 or (sx < 0 and (v - 1) % 2 ~= 1) then return nil end
    else
      if sy > 0 then if (v - 1) % 4 < 2 then return nil end end
      y = y + sy; err = err + 2 * dx
      v = Cell(m, l, x, y)
      if v == 0 or (sy < 0 and (v - 1) % 4 < 2) then return nil end
    end
    sum = sum + COST[floor((v - 1) / 4)]
  end
  return sum / (steps + 1) * sqrt(dx * dx + dy * dy)
end

local function Find(from, to)
  local m = Map(from[1])
  if not m or from[1] ~= to[1] then return nil end
  local blocks = Corridor(m, from, to)
  if not blocks then return nil end
  local starts, ends, goals = Stand(m, from[2], from[3]), Stand(m, to[2], to[3]), {}
  for _, id in pairs(ends) do goals[id] = true end
  local gx, gy = floor((MID - to[3]) / CELL), floor((MID - to[2]) / CELL)
  local function Rest(id)
    local r = id % LAYER
    local dx, dy = abs(r % ROW - gx), abs(floor(r / ROW) - gy)
    return max(dx, dy) + (DIAG - 1) * min(dx, dy)
  end
  local g, back, done, heap, last = {}, {}, {}, Heap(), nil
  for _, id in pairs(starts) do g[id] = 0; Push(heap, Rest(id), id) end
  while heap.n > 0 do
    local _, id = Pop(heap)
    if goals[id] then last = id break end
    if not done[id] then
      done[id] = true
      Breathe()
      local w = g[id]
      Around(m, id, function(k, steps, c)
        if not done[k] then
          local r = k % LAYER
          if blocks[floor(r / ROW / 16) * 256 + floor(r % ROW / 16)] then
            local t = w + steps * c
            if t < (g[k] or HUGE) then g[k], back[k] = t, id; Push(heap, t + Rest(k), k) end
          end
        end
      end)
    end
  end
  if not last then return nil end
  local cells = {}
  while last do table.insert(cells, last); last = back[last] end
  -- corners only: go straight where that costs no more
  local out, i, yards = { from[2], from[3] }, #cells, 0
  while i > 1 do
    local j, try = i - 1, i - 1
    local jump = Jumps(cells[i], cells[try])
    if jump then out.jump = #out / 2 + 1 end
    while try >= 1 and i - try <= 60 and not jump do
      Breathe()
      local s = Straight(m, cells[i], cells[try])
      if s and s <= (g[cells[try]] - g[cells[i]]) * 1.01 + 0.3 then j = try end
      if try == 1 then break end
      try = max(1, try - (i - try > 12 and 4 or 1))
    end
    i = j
    if i > 1 then
      local x, y = Middle(cells[i])
      out[#out + 1] = x; out[#out + 1] = y
    end
  end
  out[#out + 1] = to[2]; out[#out + 1] = to[3]
  for k = 3, #out, 2 do if (k + 1) / 2 ~= out.jump then yards = yards + sqrt((out[k] - out[k - 2]) ^ 2 + (out[k + 1] - out[k - 1]) ^ 2) end end
  return out, yards
end

-- In the background ----------------------------------------------------------
local SHARE, HURRY = 4, 10                                    -- milliseconds a frame; when the player pressed something and waits
local worker = CreateFrame("Frame")
worker:Hide()
worker:SetScript("OnUpdate", function(self)
  local job = running
  if not job then self:Hide() return end
  job.till = debugprofilestop() + (job.hurry and HURRY or SHARE)
  local ok, err = coroutine.resume(job.co)
  if not ok then LS.walkError = err end
  if running ~= job then return end
  if not ok or coroutine.status(job.co) == "dead" then
    running = nil
    self:Hide()
    if not ok then job.failed() end
  end
end)
function LS.WalkHalt() running = nil; worker:Hide() end
function LS.WalkForget() LS.WalkHalt(); maps = {} end          -- the way ended: the decoded maps can go
-- fn runs a few milliseconds a frame (hurry: more of them); done gets what it returns, or nothing after an error
function LS.WalkRun(fn, done, hurry)
  running = { failed = done, hurry = hurry, co = coroutine.create(function()
    local a, b = fn()
    running = nil
    done(a, b)
  end) }
  worker:Show()
end
function LS.WalkPath(from, to, done) LS.WalkRun(function() return Find(from, to) end, done) end
LS.WalkFind = Find                                            -- at once, for the tests
