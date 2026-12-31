-- A piece of the game's own map in a window (desktop only): where the next stop is, you on it, and the way there while LevelSmith leads you.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

local DOT = 9                                                  -- units between the dots of the way
local function Art(map)                                        -- pictures of a zone's map: files, their size, and the whole map's size
  local ok, layers = pcall(function() return C_Map.GetMapArtLayers(map) end)
  local l = ok and type(layers) == "table" and layers[1]
  local ok2, files = pcall(function() return C_Map.GetMapArtLayerTextures(map, 1) end)
  if not (l and ok2 and type(files) == "table" and files[1] and (l.layerWidth or 0) > 0) then return nil end
  return files, l.tileWidth, l.tileHeight, l.layerWidth, l.layerHeight
end
local function You(map)
  local ok, x, y = pcall(function() return C_Map.GetPlayerMapPosition(map, "player"):GetXY() end)
  if ok and type(x) == "number" and type(y) == "number" and x > 0 and x < 1 and y > 0 and y < 1 then return x, y end
end
local function OnMap(c, x, y, map)
  local ok, px, py = pcall(function()
    local _, p = C_Map.GetMapPosFromWorldPos(c, CreateVector2D(x, y), map)
    return p:GetXY()
  end)
  if ok and type(px) == "number" and type(py) == "number" then return px, py end
end

function LS.NewMapView(parent, w, h)
  local v = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  v:SetSize(w, h)
  v.surface = "dark"
  T.Skin(v, { 0.02, 0.018, 0.015, 1 }, { 0, 0, 0, 1 })
  local win = CreateFrame("Frame", nil, v)
  win:SetPoint("TOPLEFT", v, "TOPLEFT", 2, -2); win:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -2, 2)
  if win.SetClipsChildren then win:SetClipsChildren(true) end
  local paper = CreateFrame("Frame", nil, win)                 -- the whole map, moved about behind the window
  local top = CreateFrame("Frame", nil, win); top:SetAllPoints(win); top:SetFrameLevel((paper:GetFrameLevel() or 1) + 2)
  v.tiles, v.dots = {}, {}
  v.goal = top:CreateTexture(nil, "ARTWORK", nil, 2); v.goal:SetSize(26, 26); v.goal:SetTexCoord(0.08, 0.92, 0.08, 0.92); T.Round(v.goal, top)
  v.ring = top:CreateTexture(nil, "ARTWORK", nil, 3); v.ring:SetSize(38, 38); v.ring:SetPoint("CENTER", v.goal, "CENTER", 0, 0); T.Art(v.ring, "profession-ring-frame-c60-2x")
  v.me = top:CreateTexture(nil, "OVERLAY"); v.me:SetSize(30, 30); v.me:SetTexture("Interface\\Minimap\\MinimapArrow")
  v.rim = T.Box(v); v.rim:SetAllPoints(v); v.rim:SetFrameLevel((top:GetFrameLevel() or 1) + 2)
  if v.rim.SetBackdrop then v.rim:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 }) end
  v.none = T.Text(top, 11, C.dim); v.none:SetPoint("CENTER", top, "CENTER", 0, 0); v.none:SetWidth(w - 24); v.none:SetJustifyH("CENTER")
  T.OnStyle(function()
    local c = LS.style == "book" and { 0.30, 0.17, 0.07 } or LS.style == "classic" and { 0.42, 0.29, 0.18 } or { 0.30, 0.28, 0.26 }
    if v.rim.SetBackdropBorderColor then v.rim:SetBackdropBorderColor(c[1], c[2], c[3], 1) end
    v.ring:SetDesaturated(LS.style == "forge")
  end)

  local function Lay(self, map)
    if self.map == map then return self.ok end
    self.map = map
    local files, tw, th, lw, lh = Art(map)
    self.ok = files ~= nil
    self.lw, self.lh = lw, lh
    for _, t in ipairs(self.tiles) do t:Hide() end
    if not files then return false end
    local cols = math.ceil(lw / tw)
    self.parts = {}
    for i, file in ipairs(files) do
      local t = self.tiles[i]
      if not t then t = paper:CreateTexture(nil, "BACKGROUND"); self.tiles[i] = t end
      t:SetTexture(file); t:Show()
      self.parts[i] = { ((i - 1) % cols) * tw, floor((i - 1) / cols) * th, tw, th }
    end
    return true
  end
  -- the way's lines on this map, as places from 0 to 1
  local function Way(map)
    local out = {}
    for i = LS.wayAt or 1, #(LS.wayLegs or {}) do
      local leg = LS.wayLegs[i]
      if leg.kind == "walk" and leg.path then
        for k = i == LS.wayAt and leg.next or 1, #leg.path / 2 do
          local x, y = OnMap(leg.from[1], leg.path[k * 2 - 1], leg.path[k * 2], map)
          if x then out[#out + 1] = { x, y } end
        end
      end
    end
    return out
  end
  -- t = { map, x, y } in percent, as the trainers have them; icon = what waits there
  function v:Go(t, icon)
    self.t = t
    local W, H = w - 4, h - 4
    local ok = t and t.map and t.x and Lay(self, t.map)
    self.none:SetText(ok and "" or t and t.zone or "")
    paper:SetShown(ok and true or false); self.goal:SetShown(ok and true or false); self.ring:SetShown(ok and true or false)
    self.goal:SetTexture(icon)
    if not ok then self.me:Hide(); for _, d in ipairs(self.dots) do d:Hide() end return end
    local gx, gy = t.x / 100, t.y / 100
    local px, py = You(t.map)
    -- as close as still shows both of you; far apart, only the goal
    local lw, lh = self.lw, self.lh
    local k = 0.62
    if px then k = min(k, W * 0.74 / max(1, math.abs(px - gx) * lw), H * 0.62 / max(1, math.abs(py - gy) * lh)) end
    k = max(k, W / lw, H / lh)
    local cx, cy = gx, gy
    if px then cx, cy = (gx + px) / 2, (gy + py) / 2 end
    local x0 = max(0, min(lw * k - W, cx * lw * k - W / 2))
    local y0 = max(0, min(lh * k - H, cy * lh * k - H / 2))
    paper:SetSize(lw * k, lh * k); paper:ClearAllPoints(); paper:SetPoint("TOPLEFT", win, "TOPLEFT", -x0, y0)
    for i, p in ipairs(self.parts) do
      local tile = self.tiles[i]
      tile:ClearAllPoints(); tile:SetPoint("TOPLEFT", paper, "TOPLEFT", p[1] * k, -p[2] * k); tile:SetSize(p[3] * k, p[4] * k)
    end
    local function Put(tex, x, y) tex:ClearAllPoints(); tex:SetPoint("CENTER", win, "TOPLEFT", x * lw * k - x0, -(y * lh * k - y0)) end
    Put(self.goal, gx, gy)
    self.me:SetShown(px ~= nil)
    if px then
      Put(self.me, px, py)
      local f = GetPlayerFacing and GetPlayerFacing()
      if type(f) == "number" and not (issecretvalue and issecretvalue(f)) then self.me:SetRotation(f) end
    end
    local n = 0
    local way = LS.navTarget and Way(t.map) or {}
    if px and way[1] then table.insert(way, 1, { px, py }) end
    local left = DOT
    for i = 2, #way do
      local a, b = way[i - 1], way[i]
      local dx, dy = (b[1] - a[1]) * lw * k, (b[2] - a[2]) * lh * k
      local d = sqrt(dx * dx + dy * dy)
      while d > 0 and left <= d and n < 160 do
        n = n + 1
        local s = self.dots[n]
        if not s then
          s = top:CreateTexture(nil, "ARTWORK", nil, 1); s:SetSize(6, 6); s:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask"); s:SetVertexColor(1, 0.82, 0.10, 1)
          s.under = top:CreateTexture(nil, "ARTWORK", nil, 0); s.under:SetSize(9, 9); s.under:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask"); s.under:SetVertexColor(0, 0, 0, 0.8)
          s.under:SetPoint("CENTER", s, "CENTER", 0, 0)
          self.dots[n] = s
        end
        local q = left / d
        Put(s, a[1] + (b[1] - a[1]) * q, a[2] + (b[2] - a[2]) * q)
        s:Show(); s.under:Show()
        left = left + DOT
      end
      left = left - d
    end
    for i = n + 1, #self.dots do self.dots[i]:Hide(); self.dots[i].under:Hide() end
  end
  -- you walk: once a second is enough
  local since = 0
  v:SetScript("OnUpdate", function(self, dt)
    since = since + dt
    if since < 1 then return end
    since = 0
    if self.t then self:Go(self.t, self.goal:GetTexture()) end
  end)
  v:EnableMouse(true)
  v:SetScript("OnEnter", function(self) if self.t and self.t.zone then T.ShowTip(self, "ANCHOR_TOP", self.t.name or self.t.zone, self.t.zone, "Click to open the map.") end end)
  v:SetScript("OnLeave", T.HideTip)
  v:SetScript("OnMouseUp", function(self) if self.t and self.t.map and OpenWorldMap and not InCombatLockdown() then T.Click(); pcall(OpenWorldMap, self.t.map) end end)
  return v
end
