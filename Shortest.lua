-- Walking paths around hills, walls and water (desktop only), from the add-on Shortest Path Forever when the player has it. LevelSmith
-- only asks it to lead the way, through the functions it offers other add-ons (ShortestPathForever.API); nothing of it is in LevelSmith.
-- It then shows its own arrow and path. Without it, or when it can't lead there, Journey.lua's arrow and lines do.
local _, LS = ...
local nav = LS.nav
local NavTo, NavStop = LS.NavTo, LS.NavStop
local OWNER = "LevelSmith"
local LOOK, PATIENCE = 1, 8                                   -- seconds between two looks, and until a way must have started
local lead                                                    -- the way it leads: { target, rank, key, waited, seen, gone }

local function API()
  local s = ShortestPathForever
  local a = type(s) == "table" and s.API
  return type(a) == "table" and type(a.Navigate) == "function" and type(a.Journey) == "function" and a or nil
end
function LS.HasShortest() return API() ~= nil end
local function Wanted()
  local db = LS.DB()
  return db.shortest ~= false and (db.nav == nil or db.nav == "auto" or db.nav == "arrow")
end

local function Ours()                                         -- does it have our way, and is it leading?
  local a = API()
  local ok, j = pcall(a and a.Journey or error)
  if ok and type(j) == "table" and j.owner == OWNER then return true, j.guided ~= false end
  return false, false
end

local function Look(w)
  if lead ~= w then return end
  if nav.target ~= w.target then lead = nil return end
  local has, leads = Ours()
  if has and (leads or w.seen) then w.seen, w.gone = true, 0   -- paused later: the player's choice
  elseif w.seen then
    w.gone = w.gone + 1
    if w.gone >= 2 then LS.NavStop() return end               -- arrived, or the player went somewhere else with it
  else
    w.waited = w.waited + LOOK
    if w.waited >= PATIENCE then
      LS.NavStop()
      LS.Say("Shortest Path Forever can't lead there right now, so LevelSmith's arrow leads.")
      NavTo(w.target, w.rank, w.key)
      return
    end
  end
  C_Timer.After(LOOK, function() Look(w) end)
end

function LS.NavTo(t, rank, key)
  local a = t and t.map and Wanted() and API()
  if a then
    if nav.target then LS.NavStop() end
    local ok, started = pcall(a.Navigate, OWNER, t.map, t.x / 100, t.y / 100, t.name)
    if ok and started then
      nav.target, nav.provider = t, "shortest"
      nav.rank, nav.key = rank, rank and (key or LS.prof) or nil
      LS.navTarget = t
      lead = { target = t, rank = rank, key = nav.key, waited = 0, gone = 0 }
      local w = lead
      LS.Say(("heading to %s (%s) with Shortest Path Forever."):format(t.name, t.zone))
      if t.warn then LS.Say(t.warn) end
      C_Timer.After(LOOK, function() Look(w) end)
      if LS.Refresh then LS.Refresh() end
      return
    end
  end
  NavTo(t, rank, key)
  local db = LS.DB()
  if nav.target and Wanted() and not a and not db.shortestTip then          -- said once
    db.shortestTip = true
    LS.Say("Want paths around hills and walls? Install the free add-on Shortest Path Forever, and Go there will use it.")
  end
end

function LS.NavStop()
  if lead and nav.target == lead.target and not LS.wayMoving then
    local a = API()
    if a and type(a.Pause) == "function" and Ours() then pcall(a.Pause, OWNER) end      -- never someone else's journey
    lead = nil
  end
  NavStop()
end
