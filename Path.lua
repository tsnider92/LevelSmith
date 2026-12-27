-- The path on the world map and the minimap (desktop only). Journey.lua plans the legs; here they are drawn: walking in the accent colour along Walk.lua's path,
-- flights and ships in blue, what lies behind you left out.
local _, LS = ...
local T = LS.T
local RIDE = { 0.45, 0.75, 1 }
local EDGE = { 0, 0, 0 }
local floor, min, max, sqrt = math.floor, math.min, math.max, math.sqrt

local function On() return LS.DB().path ~= false end

-- A layer that lines are drawn on: Start, Line for each, Finish. A line is a dark one with a coloured one on it
local function Layer(parent, level)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:SetFrameLevel((parent:GetFrameLevel() or 1) + level)
  f:EnableMouse(false)
  f.pool, f.n = {}, 0
  function f:Start() self.n = 0 end
  function f:Piece(x1, y1, x2, y2, thick, c, a, layer)
    self.n = self.n + 1
    local l = self.pool[self.n]
    if not l then l = self:CreateLine(nil, "OVERLAY"); self.pool[self.n] = l end
    l:SetDrawLayer("OVERLAY", layer)
    l:SetColorTexture(c[1], c[2], c[3], a)
    l:SetThickness(thick)
    l:SetStartPoint(self.anchor, self, x1, y1); l:SetEndPoint(self.anchor, self, x2, y2)
    l:Show()
  end
  function f:Line(x1, y1, x2, y2, thick, c)
    self:Piece(x1, y1, x2, y2, thick * 1.9, EDGE, 0.55, 1)
    self:Piece(x1, y1, x2, y2, thick, c, 0.95, 2)
  end
  function f:Finish() for i = self.n + 1, #self.pool do self.pool[i]:Hide() end end
  return f
end

-- the part of a line inside a rectangle, or nil (Liang and Barsky)
local function Inside(x1, y1, x2, y2, l, b, r, t)
  local dx, dy, a, z = x2 - x1, y2 - y1, 0, 1
  for _, e in ipairs({ { -dx, x1 - l }, { dx, r - x1 }, { -dy, y1 - b }, { dy, t - y1 } }) do
    local p, q = e[1], e[2]
    if p == 0 then if q < 0 then return nil end
    else
      local k = q / p
      if p < 0 then a = max(a, k) else z = min(z, k) end
      if a > z then return nil end
    end
  end
  return x1 + a * dx, y1 + a * dy, x1 + z * dx, y1 + z * dy
end

-- the lines still ahead: { continent, x, y, ... }, each with its colour. The walk you're on starts where you are
local function Ahead(here)
  local out = {}
  for i = 1, #(LS.wayLegs or {}) do
    local leg = LS.wayLegs[i]
    if i < (LS.wayAt or 1) then                                -- behind you: only a farming round stays on the map
      if leg.round then
        local l = { leg.from[1], leg.from[2], leg.from[3], c = T.accent }
        for k = 3, #(leg.path or {}) do l[#l + 1] = leg.path[k] end
        if not leg.path then l[4], l[5] = leg.to[2], leg.to[3] end
        out[#out + 1] = l
      end
    else
    if leg.kind == "walk" then
      local from = i == LS.wayAt and here or leg.from
      if leg.path then
        local l = { from[1], from[2], from[3], c = T.accent }
        for k = i == LS.wayAt and leg.next or 2, #leg.path / 2 do
          local x, y = leg.path[k * 2 - 1], leg.path[k * 2]
          if k == leg.path.jump then out[#out + 1] = l; l = { from[1], x, y, c = T.accent }           -- a portal: the line goes on at its other end
          else l[#l + 1] = x; l[#l + 1] = y end
        end
        out[#out + 1] = l
      elseif from[1] == leg.to[1] then out[#out + 1] = { from[1], from[2], from[3], leg.to[2], leg.to[3], c = T.accent } end
    else for _, l in ipairs(leg.lines) do l.c = RIDE; out[#out + 1] = l end end
    end
  end
  return out
end

-- World map: the canvas is as large as the map picture; places go from 0 to 1 across it
local world
local function OnMap(c, x, y, map)
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(x, y), map)
  if not (ok and pos) then return nil end
  local okXY, px, py = pcall(pos.GetXY, pos)
  if okXY and type(px) == "number" and type(py) == "number" then return px, py end
end
-- The add-on OpenMap lays one large map of its own over the game's and says where a place is on it (OpenMapAPI, its docs/api.md).
-- Zoomed in, the game's map under it is one zone while the view shows the zones around it too: places outside 0 to 1 still count.
local VIEW = 5                                                 -- how many times the zone's size around it a line is drawn
local function OpenMap()
  local OM = OpenMapAPI
  if type(OM) ~= "table" or OM.major ~= 1 or (OM.version or 0) < 2 then return nil end
  local ok, on = pcall(OM.IsStitched)
  return ok and on and OM or nil
end
local function OnOpenMap(c, x, y)
  local ok, px, py = pcall(OpenMapAPI.CanvasFromWorldPos, c, x, y)
  if ok and type(px) == "number" and type(py) == "number" then return px, py end
end
local function DrawWorld(here)
  local W = WorldMapFrame
  if not (W and W.GetCanvas and W.GetMapID) then return end
  local show = LS.wayLegs and On() and W:IsShown()
  if not world then
    if not show then return end
    world = Layer(W:GetCanvas(), 150); world.anchor = "TOPLEFT"
  end
  world:SetShown(show and true or false)
  if not show then return end
  local OM, map = OpenMap(), W:GetMapID()
  local Spot, lo, hi = OnMap, 0, 1
  local level = (W:GetCanvas():GetFrameLevel() or 1) + 150
  if OM then
    Spot, lo, hi = OnOpenMap, -VIEW, 1 + VIEW
    local ok, top = pcall(OM.ArtTopLevel)
    if ok and type(top) == "number" then level = max(level, top + 5) end
  end
  if world:GetFrameLevel() ~= level then world:SetFrameLevel(level) end
  local w, h = world:GetSize()
  local ok, scale = pcall(function() return W:GetCanvasScale() end)
  local thick = 3 / (ok and type(scale) == "number" and scale > 0 and scale or 1)
  world:Start()
  for _, l in ipairs(map and Ahead(here) or {}) do
    local ax, ay = Spot(l[1], l[2], l[3], map)
    for k = 4, #l, 2 do
      local bx, by = Spot(l[1], l[k], l[k + 1], map)
      if ax and bx then
        local x1, y1, x2, y2 = Inside(ax, ay, bx, by, lo, lo, hi, hi)
        if x1 then world:Line(x1 * w, -y1 * h, x2 * w, -y2 * h, thick, l.c) end
      end
      ax, ay = bx, by
    end
  end
  world:Finish()
end

-- Minimap: you are its centre; how many yards it shows depends on the zoom
local mini
local YARDS = { [0] = 233, 200, 167, 133, 100, 67 }            -- from the middle to the edge, outdoors
local function Radius()
  local ok, r = pcall(function() return C_Minimap.GetViewRadius() end)
  if ok and type(r) == "number" and r > 0 then return r end
  return YARDS[Minimap:GetZoom() or 0] or YARDS[0]
end
local function Round(x1, y1, x2, y2, r)                       -- the part of a line inside the circle
  local dx, dy = x2 - x1, y2 - y1
  local a, b, c = dx * dx + dy * dy, 2 * (x1 * dx + y1 * dy), x1 * x1 + y1 * y1 - r * r
  local root = b * b - 4 * a * c
  if a == 0 or root <= 0 then return nil end
  root = sqrt(root)
  local s, e = max(0, (-b - root) / (2 * a)), min(1, (-b + root) / (2 * a))
  if s >= e then return nil end
  return x1 + s * dx, y1 + s * dy, x1 + e * dx, y1 + e * dy
end
local function DrawMini(here)
  if not (Minimap and Minimap.GetZoom) then return end
  local show = LS.wayLegs and On() and here and Minimap:IsVisible()
  if not mini then
    if not show then return end
    mini = Layer(Minimap, 2); mini.anchor = "CENTER"
  end
  mini:SetShown(show and true or false)
  if not show then return end
  local half = Minimap:GetWidth() / 2
  local k = half / Radius()
  local turn = GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing() or 0
  local cos, sin = math.cos(turn), math.sin(turn)
  local function Spot(x, y)
    local e, n = (here[3] - y) * k, (x - here[2]) * k
    return e * cos + n * sin, n * cos - e * sin
  end
  mini:Start()
  for _, l in ipairs(Ahead(here)) do
    if l[1] == here[1] then
      local ax, ay = Spot(l[2], l[3])
      for i = 4, #l, 2 do
        local bx, by = Spot(l[i], l[i + 1])
        local x1, y1, x2, y2 = Round(ax, ay, bx, by, half * 0.94)
        if x1 then mini:Line(x1, y1, x2, y2, 2, l.c) end
        ax, ay = bx, by
      end
    end
  end
  mini:Finish()
end

function LS.DrawWay()
  local here = LS.wayLegs and LS.WorldHere() or nil
  if LS.wayLegs and not here then here = LS.wayLegs[LS.wayAt].from end
  pcall(DrawWorld, here)
  pcall(DrawMini, here)
end

-- the map shows another zone: at once, not at the next tick
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if WorldMapFrame and hooksecurefunc then
    for _, m in ipairs({ "OnMapChanged", "Show" }) do
      if WorldMapFrame[m] then pcall(hooksecurefunc, WorldMapFrame, m, function() if LS.wayLegs then LS.DrawWay() end end) end
    end
  end
  local OM = OpenMapAPI
  if type(OM) == "table" and OM.major == 1 and OM.RegisterCallback then
    for _, e in ipairs({ "OpenMap_StitchedChanged", "OpenMap_ViewChanged" }) do
      pcall(OM.RegisterCallback, ev, e, function() if LS.wayLegs then LS.DrawWay() end end)
    end
  end
end)
