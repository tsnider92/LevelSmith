-- The DS Forever edition: the guide without the desktop panel and its windows. The bottom screen shows it (LevelSmith_DSForever sends
-- it there) and its Guide tab has the choices. On the top screen there are only the profession picker (/ls), its cost comparison, the
-- guide window with its button (Guide.lua), the card for a profession just chosen (StartCard.lua) and the arrow to a trainer; lists go to chat.
-- Core.lua, Commands.lua and the guide's data and logic are the desktop edition's own files.
local _, LS = ...
local say, Cmd = LS.Say, LS.Cmd
LS.edition = "DS Forever"

-- With no profession window open only a few things can change (materials, training), and bags change all the time while questing and
-- looting: working the whole guide out for each of those costs a handheld heat for nothing.
local function Work()
  local st, open = LS.state, LS.ProfessionWindowOpen()
  local key = LS.TrackKey()
  if st and not open and not st.unlearned and not st.gather and (key == nil or key == st.key) then
    if LS.Recount(st) then LS.Publish(st) end
    return
  end
  LS.state = LS.GetState()
  LS.Publish(LS.state)
end
function LS.DoRefresh() Work(); LS.CardUpdate(); LS.GuideUpdate() end

function LS.OnLogin()
  local db = LS.DB()
  if db.seenVersion == LS.version then return end
  db.seenVersion = LS.version
  say("v" .. LS.version .. " for DS Forever loaded. Open a profession and its guide is on the bottom screen, or type /ls to choose one.")
end

-- Choosing always shows something here at once (StartCard.lua). A crafting profession is the bottom screen's guide too; a gathering one
-- has no page there, so the bottom screen keeps the guide it has.
local Choose = LS.Choose
function LS.Choose(key)
  if not LS.IsGather(key) then Choose(key) end
  LS.ShowCard(key)
  return true
end
local Track = LS.Track
function LS.Track(key)                                       -- /ls prof mining
  if key then return LS.Choose(key) end
  return Track(key)
end
LS.pickNote = "The first step shows on this screen. After that the guide is on the bottom screen."

-- typed again it stays open: on a handheld a /ls that shuts the picker reads as one that does nothing
function Cmd.picker() LS.TogglePicker(true) end
function Cmd.help()
  for _, l in ipairs({
    "|cff9fb4ffDS LevelSmith|r: the guide is on the bottom screen, in the Professions room's Guide tab.",
    "  /ls                  choose a profession",
    "  /ls guide            open or close the guide on this screen (or tap the LevelSmith button)",
    "  /ls button           show or hide the LevelSmith button",
    "  /ls shop, /ls advice the shopping list, and what to craft, sell or wear next, in chat",
    "  /ls plan             what each profession would cost to level",
    "  /ls go, /ls next     walk to a trainer;  another trainer",
    "  /ls craft [n|all]    craft the step's recipe",
  }) do print(l) end
end
function Cmd.guide() LS.ToggleGuide() end
function Cmd.button() LS.ShowGuideButton(LS.DB().noButton) end
function Cmd.reset()                                         -- everything back in its place
  local db = LS.DB()
  for _, k in ipairs({ "buttonLeft", "buttonTop", "noButton", "guideLeft", "guideTop", "cardLeft", "cardTop", "arrowLeft", "arrowTop" }) do db[k] = nil end
  LS.GuideButtonUpdate(); LS.guideWindow:Hide(); LS.Refresh()
  say("the button, the guide and the card are back in their places.")
end
function Cmd.shop() LS.PrintShop() end
function Cmd.options() LS.PrintOptions() end
Cmd.advice = Cmd.options
function Cmd.plan(arg) if arg == "chat" then LS.PrintPlan() else LS.TogglePlanner() end end

function LevelSmith_OnAddonCompartmentClick() LS.TogglePicker(true) end

-- A gathering profession kept on screen by the desktop edition would leave the bottom screen without a guide.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  LS.GuideButtonUpdate()
  if LS.TrackKey() and LS.IsGather(LS.TrackKey()) then LS.SetTrack(nil) end
end)
