-- Navigation to trainers. Providers, in order of preference (auto):
--   1. TomTom (if installed): waypoint + crazy arrow.
--   2. Blizzard's own map waypoint + tracking arrow (if this client has it).
--   3. LevelSmith's own on-screen arrow (always works on the same continent).
-- /ls nav auto|tomtom|blizzard|arrow forces one.
local _, LS = ...

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local TAU = math.pi * 2
local nav = { target = nil, provider = nil }
LS.nav = nav

local function say(t) LS.Say(t) end

local function HasTomTom() return TomTom and type(TomTom.AddWaypoint) == "function" end
local function HasBlizzard()
  return C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
    and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint
end

local function Choose()
  local pref = LS.DB().nav or "auto"
  if pref == "tomtom" then if HasTomTom() then return "tomtom" end
  elseif pref == "blizzard" then if HasBlizzard() then return "blizzard" end
  elseif pref == "arrow" then return "arrow" end
  if pref ~= "auto" then say(pref .. " isn't available here, using the best other option.") end
  if LS.navAuto then return LS.navAuto end                    -- the DS Forever edition
  if HasTomTom() then return "tomtom" end
  if HasBlizzard() then return "blizzard" end
  return "arrow"
end
function LS.NavProviders()
  return (HasTomTom() and "TomTom " or "") .. (HasBlizzard() and "Blizzard " or "") .. "arrow"
end

-- Own arrow ---------------------------------------------------------------
local arrow
local function ContinentOf(map)
  for _ = 1, 10 do
    if not map then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    if not ok or not info then return nil end
    if Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Continent then return map end
    map = info.parentMapID
  end
end

local function WorldSize(map)
  local ok, w, h = pcall(C_Map.GetMapWorldSize, map)
  if ok and w and h and w > 0 and h > 0 then return w, h end
  return 1500, 1000
end

-- Target position on its own zone map, and on the continent map (for cross-zone arrows).
local function TargetOnContinent(t)
  if nav.contPos then return nav.contPos[1], nav.contPos[2], nav.contMap end
  local cont = ContinentOf(t.map)
  if not cont then return nil end
  local ok, inst, wv = pcall(C_Map.GetWorldPosFromMapPos, t.map, CreateVector2D(t.x / 100, t.y / 100))
  if not ok or not inst or not wv then return nil end
  local ok2, _, mp = pcall(C_Map.GetMapPosFromWorldPos, inst, wv, cont)
  if not ok2 or not mp then return nil end
  local x, y = mp:GetXY()
  nav.contPos, nav.contMap = { x, y }, cont
  return x, y, cont
end

local function BuildArrow()
  if arrow then return arrow end
  local T, C = LS.T, LS.T.C
  local a = T.Box(UIParent, LS.arrowName or "LevelSmithArrow")   -- the DS Forever edition has its own name for it
  a:SetSize(216, 68)
  a:SetFrameStrata("HIGH")
  a:SetClampedToScreen(true)
  T.Skin(a, C.bg, C.border, true)
  a:SetMovable(true); a:EnableMouse(true); a:RegisterForDrag("LeftButton")
  a:SetScript("OnDragStart", a.StartMoving)
  a:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local l, t = self:GetLeft(), self:GetTop()
    if l and t then LS.DB().arrowLeft, LS.DB().arrowTop = l, t end
  end)
  a.bar = a:CreateTexture(nil, "ARTWORK")
  a.bar:SetPoint("TOPLEFT", a, "TOPLEFT", 1, -1); a.bar:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 1, 1); a.bar:SetWidth(3)
  a.tex = a:CreateTexture(nil, "ARTWORK")
  a.tex:SetSize(40, 40); a.tex:SetPoint("LEFT", a, "LEFT", 16, 0)
  a.tex:SetTexture("Interface\\Minimap\\ROTATING-MINIMAPARROW")
  a.dist = T.Text(a, 20, C.text); a.dist:SetWordWrap(false)
  a.dist:SetPoint("TOPLEFT", a, "TOPLEFT", 66, -9); a.dist:SetWidth(120)
  a.sub = T.Text(a, 11, C.dim); a.sub:SetWordWrap(false)
  a.sub:SetPoint("TOPLEFT", a, "TOPLEFT", 66, -33); a.sub:SetWidth(142)
  a.hint = T.Text(a, 10, C.faint); a.hint:SetWordWrap(false)
  a.hint:SetPoint("TOPLEFT", a, "TOPLEFT", 66, -48); a.hint:SetWidth(142)
  a.stop = T.IconButton(a, 18, "close", "Stop navigation")
  a.stop:SetPoint("TOPRIGHT", a, "TOPRIGHT", -5, -5)
  T.OnClick(a.stop, function() LS.NavStop() end)
  T.OnAccent(function(c)
    a.bar:SetColorTexture(c[1], c[2], c[3], 1)
    a.tex:SetVertexColor(c[1], c[2], c[3], 1)
  end)
  a.bar:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
  a.tex:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 1)
  a:Hide()
  arrow = a
  return a
end

local function PlaceArrow(a)
  local db = LS.DB()
  a:ClearAllPoints()
  if db.arrowLeft and db.arrowTop then
    a:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.arrowLeft, db.arrowTop)
  else
    a:SetPoint("TOP", UIParent, "TOP", 0, -170)
  end
end

-- a text rewritten only when it changes (the arrow ticks ten times a second)
local function Put(fs, text) if fs.lsText ~= text then fs.lsText = text; fs:SetText(text) end end

local function OnUpdate(self, elapsed)
  self.t = (self.t or 0) + elapsed
  if self.t < 0.1 then return end
  self.t = 0
  local tg = nav.target
  if not tg then return end
  self.tex:SetRotation(0)
  local pmap = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  Put(self.sub, tg.name)
  if not pmap then Put(self.dist, "?"); Put(self.hint, "No map position here"); return end

  local mapForCalc, px, py, tx, ty
  if pmap == tg.map then
    local pos = C_Map.GetPlayerMapPosition(pmap, "player")
    if not pos then Put(self.dist, "?"); Put(self.hint, "You are inside an instance"); return end
    px, py = pos:GetXY(); tx, ty = tg.x / 100, tg.y / 100; mapForCalc = pmap
  else
    local cont = ContinentOf(pmap)
    local ttx, tty, tcont = TargetOnContinent(tg)
    if not cont or not tcont or cont ~= tcont then
      Put(self.dist, "Travel"); Put(self.hint, "Go to " .. tg.zone); return
    end
    local pos = C_Map.GetPlayerMapPosition(cont, "player")
    if not pos then Put(self.dist, "?"); Put(self.hint, "No position on this continent map"); return end
    px, py = pos:GetXY(); tx, ty = ttx, tty; mapForCalc = cont
  end

  local w, h = WorldSize(mapForCalc)
  local dx, dy = (tx - px) * w, (ty - py) * h
  local dist = math.sqrt(dx * dx + dy * dy)
  Put(self.dist, string.format("%d yd", math.floor(dist)))

  if dist < 20 then
    say("arrived at " .. tg.name .. ".")
    LS.NavStop()
    return
  end
  local facing = GetPlayerFacing and GetPlayerFacing()
  if not facing then Put(self.hint, "Direction unavailable while mounted") return end
  -- bearing clockwise from north to the target; map y grows southward
  local bearing = atan2(dx, -dy)
  local rel = (bearing + facing) % TAU          -- clockwise turn needed from where you face
  self.tex:SetRotation(-rel)                    -- SetRotation is counter-clockwise
  local clock = math.floor(rel / (TAU / 12) + 0.5) % 12
  if clock == 0 then clock = 12 end
  Put(self.hint, clock .. " o'clock")
end

-- Public API ----------------------------------------------------------------
function LS.NavStop()
  local was = nav.target
  if nav.provider == "tomtom" and nav.uid and TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, nav.uid) end
  if nav.provider == "blizzard" and C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
  if arrow then arrow:Hide(); arrow:SetScript("OnUpdate", nil) end
  nav.target, nav.provider, nav.uid, nav.contPos, nav.contMap = nil, nil, nil, nil, nil
  nav.rank, nav.key = nil, nil
  LS.navTarget = nil
  if was and LS.Refresh then LS.Refresh() end
end

-- rank: the training it leads to, of profession [key] (the one shown when nil): the way ends once that is learned
function LS.NavTo(t, rank, key)
  if not t then say("no trainer data for your faction.") return end
  if nav.target then LS.NavStop() end
  local provider = Choose()
  local title = t.title or ("Train " .. (rank or "") .. " " .. (LS.PROFNAME or "") .. ": " .. t.name)
  local ok = false
  if provider == "tomtom" then
    local good, uid = pcall(TomTom.AddWaypoint, TomTom, t.map, t.x / 100, t.y / 100,
      { title = title, persistent = false, minimap = true, world = true, crazy = true, from = "LevelSmith" })
    if good and uid then nav.uid = uid; ok = true else provider = HasBlizzard() and "blizzard" or "arrow" end
  end
  if provider == "blizzard" and not ok then
    local good = pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(t.map, t.x / 100, t.y / 100))
      C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    end)
    if good then ok = true else provider = "arrow" end
  end
  if provider == "arrow" and not ok then
    local a = BuildArrow()
    PlaceArrow(a)
    a:SetScript("OnUpdate", OnUpdate)
    a:Show()
    ok = true
  end
  nav.target, nav.provider = t, provider
  nav.rank, nav.key = rank, rank and (key or LS.prof) or nil
  LS.navTarget = t
  local label = { tomtom = "TomTom arrow", blizzard = "the Blizzard map waypoint", arrow = "LevelSmith's arrow (drag it to move)" }
  say("heading to " .. t.name .. " (" .. t.zone .. ") with " .. label[provider] .. ". Click Stop navigation to cancel.")
  if t.warn then say(t.warn) end
  if LS.Refresh then LS.Refresh() end
end

-- The training the way leads to was learned, from this trainer or another one: nothing left to walk to.
local function Learned()
  if not (nav.target and nav.key) then return false end
  local was, done = LS.prof, false
  LS.SetProfession(nav.key)
  local ok, skill = pcall(LS.ReadSkill)
  if ok and skill then
    done = nav.rank == "Apprentice"
    local cap = LS.PDB().maxSkill
    for _, t in ipairs(LS.TRAINING) do if t.rank == nav.rank and cap and cap > t.capSkill then done = true end end
  end
  LS.SetProfession(was)
  return done
end
local ending = false
function LS.NavCheck()
  if ending or not Learned() then return end
  ending = true
  C_Timer.After(0, function() ending = false; if Learned() then LS.NavStop() end end)       -- not in the middle of a refresh
end
LS.RegisterCallback(LS.NavCheck)

function LS.GoTrainer(arg)
  local rank
  if arg then
    arg = arg:lower()
    for _, r in ipairs({ "Apprentice", "Journeyman", "Expert", "Artisan" }) do
      if r:lower():sub(1, #arg) == arg then rank = r end
    end
    if not rank then say("use /ls go apprentice, journeyman, expert or artisan.") return end
  else
    local st = LS.state or LS.GetState()
    if st and st.training then rank = st.training.rank end
  end
  if not rank then say("no training due right now. Use /ls go apprentice, journeyman, expert or artisan.") return end
  local t = LS.PickTrainer(rank)
  LS.NavTo(t, rank)
end
