-- Quiet chat (desktop only): with it on, LevelSmith only writes what you asked for by a click or a command, and errors.
-- What's hushed are the lines that come on their own: a newer version, the bag summary at a vendor, the hello after an update, and
-- a route that differs from your game. LS.SetQuiet(on) for the settings, /ls quiet for the chat.
local _, LS = ...
local hush = 0
local Say = LS.Say
function LS.Say(...)
  if hush > 0 and LS.DB().quiet then return end
  return Say(...)
end

local function Hushed(name)
  local fn = LS[name]
  if type(fn) ~= "function" then return end
  LS[name] = function(...)
    hush = hush + 1
    local r = { pcall(fn, ...) }
    hush = hush - 1
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, 8)
  end
end
Hushed("OnVersionMessage"); Hushed("OnLogin")
-- A refresh may break, and then Core.lua needs its error untouched: Report.lua ends the hush (LS.Speak) before it says so
local Refresh = LS.DoRefresh
function LS.DoRefresh(...)
  local before = hush
  hush = before + 1
  Refresh(...)
  hush = before
end
function LS.Speak() hush = 0 end

-- Core.lua prints the bag summary itself when a vendor opens; /ls bags asks for it
local Bags = LS.BagSummary
local asked
function LS.BagSummary(...)
  if LS.DB().quiet and not asked then return nil end
  return Bags(...)
end
local Cmd = LS.Cmd
local bags = Cmd.bags
function Cmd.bags(...) asked = true; local ok, err = pcall(bags, ...); asked = nil; if not ok then error(err, 0) end end

function LS.SetQuiet(on)
  LS.DB().quiet = on and true or nil
  if LS.RefreshSettings then LS.RefreshSettings() end
end
function Cmd.quiet(arg)
  local db = LS.DB()
  if arg == "on" then LS.SetQuiet(true) elseif arg == "off" then LS.SetQuiet(false) else LS.SetQuiet(not db.quiet) end
  LS.Say(db.quiet and "quiet chat is on: only answers to what you click or type, and errors." or "quiet chat is off.")
end
