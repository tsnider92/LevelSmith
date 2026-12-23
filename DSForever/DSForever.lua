-- The DS Forever edition: the guide without the desktop panel and its windows. The bottom screen shows it (LevelSmith_DSForever sends
-- it there) and its Guide tab has the choices. On the top screen there are only the profession picker (/ls) and its cost comparison;
-- lists go to chat.
-- Core.lua, Commands.lua and the guide's data and logic are the desktop edition's own files.
local _, LS = ...
local say, Cmd = LS.Say, LS.Cmd
LS.edition = "DS Forever"

-- With no profession window open only a few things can change (materials, training), and bags change all the time while questing and
-- looting: working the whole guide out for each of those costs a handheld heat for nothing.
function LS.DoRefresh()
  local st, open = LS.state, LS.ProfessionWindowOpen()
  local key = LS.TrackKey()
  if st and not open and not st.unlearned and not st.gather and (key == nil or key == st.key) then
    if LS.Recount(st) then LS.Publish(st) end
    return
  end
  LS.state = LS.GetState()
  LS.Publish(LS.state)
end

function LS.OnLogin()
  local db = LS.DB()
  if db.seenVersion == LS.version then return end
  db.seenVersion = LS.version
  say("v" .. LS.version .. " for DS Forever loaded. Open a profession and its guide is on the bottom screen, or type /ls to choose one.")
end

-- The bottom screen has no page for gathering yet: the picker says in chat what the desktop card would.
local function SayGather()
  local skill = LS.ReadGather()
  local st = { skill = skill or 1, total = LS.TOTAL, ladder = {}, training = skill and LS.TrainingStatus(skill) or nil }
  LS.GatherState(st, skill)
  local s = st.step
  if st.unlearned then
    local t = st.training and st.training.trainer
    say(LS.PROFNAME .. ": learn it first" .. (t and (" from " .. t.name .. ", " .. t.zone) or "") .. ".")
  elseif s then
    local z = s.zones and s.zones[1]
    say(LS.PROFNAME .. " " .. st.skill .. ": gather " .. s.name .. " until " .. s.to .. (z and (", in " .. z.zone) or "") .. ".")
  end
end
local Choose = LS.Choose
function LS.Choose(key)
  if not LS.IsGather(key) then return Choose(key) end
  local was = LS.prof
  LS.SetProfession(key)
  SayGather()
  LS.SetProfession(was)
  say("the bottom screen has no page for gathering professions yet.")
  return true
end
local Track = LS.Track
function LS.Track(key)                                       -- /ls prof mining
  if key and LS.IsGather(key) then return LS.Choose(key) end
  return Track(key)
end

function Cmd.picker() LS.TogglePicker() end
function Cmd.help()
  for _, l in ipairs({
    "|cff9fb4ffLevelSmith for DS Forever|r: the guide is on the bottom screen, in the Professions room's Guide tab.",
    "  /ls                  choose a profession",
    "  /ls shop, /ls advice the shopping list, and what to craft, sell or wear next, in chat",
    "  /ls plan             what each profession would cost to level",
    "  /ls go, /ls next     walk to a trainer;  another trainer",
    "  /ls craft [n|all]    craft the step's recipe",
  }) do print(l) end
end
function Cmd.shop() LS.PrintShop() end
function Cmd.options() LS.PrintOptions() end
Cmd.advice = Cmd.options
function Cmd.plan(arg) if arg == "chat" then LS.PrintPlan() else LS.TogglePlanner() end end

function LevelSmith_OnAddonCompartmentClick() LS.TogglePicker() end

-- A gathering profession kept on screen by the desktop edition would leave the bottom screen without a guide.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() if LS.TrackKey() and LS.IsGather(LS.TrackKey()) then LS.SetTrack(nil) end end)
