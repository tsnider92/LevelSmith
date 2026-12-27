-- Makes sure that something shows the way (desktop only). Nav.lua hands the destination to TomTom and trusts it from there, but TomTom
-- can keep its arrow hidden: the destination is on another continent or inside a dungeon, the arrow is switched off in TomTom's options,
-- or the same waypoint was already there, which doesn't bring the arrow back. So here the arrow is asked for by name, and looked for a
-- moment later. When it isn't on the screen, LevelSmith's own arrow leads, and it steps back as soon as TomTom's appears.
local _, LS = ...
local nav = LS.nav
local NavTo, NavStop = LS.NavTo, LS.NavStop
local LOOK = 0.5                                              -- seconds between two looks
local ARRIVAL = 15                                            -- yards: TomTom's own default
local way                                                     -- the way TomTom has: { target, uid, args, own = our arrow leads }

local function Quiet(fn)                                      -- a change of arrows isn't a new start: no chat line, no refresh
  local say, refresh, moving, last = LS.Say, LS.Refresh, LS.wayMoving, LS.navTarget
  LS.Say, LS.Refresh, LS.wayMoving = function() end, nil, true
  local ok, err = pcall(fn)
  LS.Say, LS.Refresh, LS.wayMoving, LS.navTarget = say, refresh, moving, last
  if not ok then error(err, 0) end
end

local function Profile()
  local p = TomTom.db and TomTom.db.profile or TomTom.profile
  return type(p) == "table" and type(p.arrow) == "table" and p.arrow or {}
end
-- Can't tell (this TomTom's arrow has another name)? Then it counts as missing: two arrows are better than none
local function Showing()
  local a = TomTomCrazyArrow
  if type(a) ~= "table" or not a.IsVisible then return false end
  return a:IsVisible() and (not a.GetEffectiveAlpha or a:GetEffectiveAlpha() > 0.05) or false
end
local function Measured(uid)                                  -- can TomTom tell how far it is? Not to another continent
  if not TomTom.GetDistanceToWaypoint then return true end
  local ok, dist = pcall(TomTom.GetDistanceToWaypoint, TomTom, uid)
  return not ok or dist ~= nil
end
local function Remove(uid) if TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, uid) end end

local function Lead(w)
  local db, key = LS.DB(), nav.key
  local pref = db.nav
  Quiet(function()
    nav.provider = nil                                        -- the waypoint stays on TomTom's map while our arrow leads
    db.nav = "arrow"
    local ok, err = pcall(NavTo, w.target, w.rank, key)
    db.nav = pref
    if not ok then error(err, 0) end
  end)
  if LS.DressArrow then LS.DressArrow() end
  way, w.own = w, true                                      -- the change ended the old way
  if not Measured(w.uid) then LS.Say("TomTom can't point there from here, so LevelSmith's arrow leads for now.")
  elseif Profile().enable == false then LS.Say("TomTom's arrow is switched off in its options, so LevelSmith's arrow leads.")
  else LS.Say("TomTom's arrow didn't appear, so LevelSmith's arrow leads.") end
end

local function Look(w)
  if way ~= w then return end
  if nav.target ~= w.target then way = nil return end
  local shown = Showing()
  if w.own then
    local ours = _G[LS.arrowName or "LevelSmithArrow"]
    if ours then ours:SetShown(not shown) end
  elseif shown then w.seen = true
  -- once it has been seen, a missing arrow is the player's choice or the end of the way, unless TomTom lost the distance
  elseif not (w.seen and Measured(w.uid)) then Lead(w) end
  C_Timer.After(LOOK, function() Look(w) end)
end

function LS.NavTo(t, rank, key)
  NavTo(t, rank, key)
  if nav.provider ~= "tomtom" or not nav.uid then return end
  local w = { target = t, uid = nav.uid, rank = rank }
  way = w
  if TomTom.SetCrazyArrow and Showing() == false then
    local title = type(w.uid) == "table" and w.uid.title or t.name
    pcall(TomTom.SetCrazyArrow, TomTom, w.uid, tonumber(Profile().arrival) or ARRIVAL, title)
  end
  C_Timer.After(LOOK, function() Look(w) end)
end

function LS.NavStop()
  local w = way
  if w and w.own and nav.target == w.target and nav.provider == "arrow" then Remove(w.uid) end
  way = nil
  NavStop()
end
