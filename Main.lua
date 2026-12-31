-- The desktop edition: when the panel shows, its refresh, and its own commands (Core.lua and Commands.lua have what both editions share).
-- Layouts: "dock" (default) = attached beside your profession window, only shown while it is open.
--          "float" = always-on movable tracker. Close it with the X, or /ls to bring it back.
local _, LS = ...
local f = LS.frame
local ProfessionWindowOpen = LS.ProfessionWindowOpen

function LS.Mode() return LS.DB().mode or "dock" end

function LS.Hide()
  LS.DB().hidden = true
  LS.SetTrack(nil)
  f:Hide()
  if LS.shopFrame then LS.shopFrame:Hide() end
end

function LS.DoRefresh()
  local db0 = LS.DB()
  if LS.Mode() == "dock" and not ProfessionWindowOpen() and not f:IsShown() and LS.dockTarget == nil
     and not LS.TrackKey() and not (LS.shopFrame and LS.shopFrame:IsShown()) and not (LS.optionsFrame and LS.optionsFrame:IsShown()) and LS.state then
    -- docked, no profession window, nothing on screen: nothing to work out until a window opens (bags change all the time while
    -- questing and looting; working the guide out for each of those cost a handheld heat for nothing)
    -- a companion add-on still showing the guide somewhere else gets the few things that can change meanwhile
    if LS.watched and LS.Recount(LS.state) then LS.Publish(LS.state) end
    LS.lastShow = { show = false, open = false, hidden = db0.hidden and true or false, mode = "dock", idle = true }
    return
  end
  local st = LS.GetState()
  LS.state = st
  LS.Publish(st)
  local db = LS.DB()
  local open = ProfessionWindowOpen()
  -- once a session per profession, a short word when the route and the game disagree on something that matters (grey early)
  if open and not st.gather and LS.ProfKey(LS.ProfInfo()) == LS.prof then
    LS.checked = LS.checked or {}
    if not LS.checked[LS.prof] then
      local issues = LS.RouteCheck()
      if issues then
        LS.checked[LS.prof] = true
        local r = LS.NoteCheck(issues)
        if r.grey > 0 then LS.Say(r.grey .. " " .. LS.PROFNAME .. " route steps go grey earlier in your game than the guide expects. Type /ls check for the list.") end
        st.check = r
      end
    end
  end
  local show
  if db.hidden then show = false
  elseif LS.Mode() == "dock" then show = open or LS.Tracking()
  else show = true end
  if st.complete and not open and not LS.Tracking() then show = false end
  LS.lastShow = { show = show, open = open, hidden = db.hidden and true or false, mode = LS.Mode(), at = GetTime and GetTime() or 0 }
  -- a page has the guide's place (Hub.lua): the guide waits under it
  if LS.covered then
    if LS.covered:IsShown() then
      if LS.ShopUpdate then LS.ShopUpdate() end
      if LS.OptionsUpdate then LS.OptionsUpdate() end
      return
    end
    LS.covered = nil
  end
  if not show then
    f:Hide()
    return
  end
  -- gathering has nothing to buy or craft: the More windows belong to the profession you left
  if st.gather then for _, w in ipairs({ LS.shopFrame, LS.optionsFrame }) do if w:IsShown() and not (w == LS.shopFrame and LS.ShopForAll()) then w:Hide() end end end
  LS.ApplyPosition()
  -- draw only when something the panel shows changed (most refreshes change nothing on screen)
  local sig = LS.RenderSig(st)
  if sig ~= LS.lastSig or not f:IsShown() then
    LS.lastSig = nil
    LS.Render(st)
    LS.lastSig = sig
  end
  if f.snag then f.snag:Hide() end
  f:Show()
  LS.MenuPlace()
  if LS.MaybeWelcome then pcall(LS.MaybeWelcome) end
  if LS.T and LS.T.IsTweening and not LS.T.IsTweening("fadein") and f:GetAlpha() < 1 then f:SetAlpha(1) end
  if LS.ShopUpdate then LS.ShopUpdate() end
  if LS.OptionsUpdate then LS.OptionsUpdate() end
end

-- Everything the panel's drawing depends on, as one string: the state, the settings it reads, the window and the screen.
local function Sig(v, out)
  local t = type(v)
  if t == "table" then
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    out[#out + 1] = "{"
    for _, k in ipairs(keys) do
      local x = v[k]; if x == nil then x = v[tonumber(k)] end
      out[#out + 1] = k; out[#out + 1] = "="; Sig(x, out); out[#out + 1] = ";"
    end
    out[#out + 1] = "}"
  elseif t ~= "function" and t ~= "userdata" then
    out[#out + 1] = tostring(v)
  end
end
function LS.RenderSig(st)
  local db = LS.DB()
  local out = {}
  Sig(st, out)
  Sig({ db.alpha, db.compact, db.scale, db.mode, db.dockX, db.locked, db.nav, LS.style, LS.navTarget and LS.navTarget.name,
        LS.OpenWindowFrame() ~= nil, LS.windowOpen, UIParent and UIParent:GetHeight(), f:GetScale(), LS.PriceSource and LS.PriceSource(),
        (f.doneUntil and GetTime() < f.doneUntil) and "done" or "" }, out)
  return table.concat(out)
end

-- The windows in the middle of the screen share one layer, and two of them at once draw through each other: opening one puts the
-- others away.
local MIDDLE = { LS.pickerFrame, LS.movesFrame, LS.pairFrame, LS.altsFrame, LS.gearFrame, LS.plannerFrame, LS.optionsFrame, LS.shopFrame, LS.routeFrame, LS.earnFrame, LS.pathsFrame }
function LS.CloseWindows(except)
  for _, w in ipairs(MIDDLE) do if w ~= except and w:IsShown() then w:Hide() end end
  if except ~= LS.settings and LS.settings:IsShown() then LS.settings:Hide() end
end
for _, w in ipairs(MIDDLE) do w:HookScript("OnShow", function(self) LS.CloseWindows(self) end) end

-- A refresh failed (Core.lua): the panel says so instead of vanishing.
function LS.OnSnag()
  if f:IsShown() then
    if not f.snag then
      f.snag = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      f.snag:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -40); f.snag:SetPoint("RIGHT", f, "RIGHT", -14, 0)
      f.snag:SetJustifyH("LEFT")
    end
    f.snag:SetText("LevelSmith hit a snag drawing this. Trying again... (/ls debug shows why)")
    f.snag:Show()
    f:SetAlpha(1)
  end
end

-- opening a profession window brings a hidden docked panel back
function LS.OnWindowOpen() if LS.Mode() == "dock" then LS.DB().hidden = false end end

function LS.OnLogin()
  local db = LS.DB()
  LS.OfferStart()
  if db.seenVersion == LS.version then return end
  db.seenVersion = LS.version
  LS.Say("v" .. LS.version .. " loaded. Click its icon on the minimap, or type /ls, to choose a profession and start its guide.")
end

-- The desktop panel's part of the public API (version 3): a frame whose top-left corner the docked panel takes while a window is open
-- (nil = beside the window, as always)
function LevelSmithAPI.SetDockTarget(frame)
  if frame ~= nil and type(frame) ~= "table" then return end
  if LS.dockTarget ~= frame then LS.dockTarget = frame; if f:IsShown() then LS.ApplyPosition() end end
end

-- Slash commands ----------------------------------------------------------------------------------------------
local say, Cmd = LS.Say, LS.Cmd

-- Everything is on the panel (More, Settings); help shows the three commands you need, /ls help all the rest.
local HELP = {
  "|cff9fb4ffLevelSmith|r: type /ls and click a profession. Everything else is on the panel.",
  "  /ls                  choose a profession",
  "  /ls show, /ls hide   show or hide the panel",
  "  /ls settings         style, size, arrow and layout",
  "  /ls help all         every command (for macros and controllers)",
}
local HELP_ALL = {
  "|cff9fb4ffLevelSmith|r commands:",
  "  /ls more             what to do next: other recipes, farming, what to sell",
  "  /ls route            every step to 300, what it costs and the skill your gold reaches",
  "  /ls pair             two professions side by side: what to gather for the one you craft with",
  "  /ls best             the best move now: craft, sell, train or switch character, from what you have",
  "  /ls gear             gear and enchants your professions can make for you and your alts",
  "  /ls alts             gear to make and send to your other characters, and what they can make for you",
  "  /ls craft [n|all]    craft the craft-now recipe (good for a macro or a controller)",
  "  /ls open             show the craft-now recipe in your profession window",
  "  /ls go [rank]        walk to a trainer;  /ls next other trainer;  /ls stop cancel",
  "  /ls check            check this profession's route against your game's recipe list",
  "  /ls auto [on|off]    let the craft card follow LevelSmith's advice",
  "  /ls spec [name|auto] the spec gear is judged for (default: from your talents)",
  "  /ls de [on|off]      disenchant line in item tooltips, and the bag summary at vendors",
  "  /ls bags             the gear in your bags: sell, disenchant or vendor",
  "  /ls mat [on|off]     farming help in material tooltips",
  "  /ls quiet [on|off]   only answers to what you do, and errors, in chat",
  "  /ls report           something wrong? the details to copy, and where to send them",
  "  /ls plan, /ls shop, /ls advice, /ls new, /ls welcome, /ls status",
  "  /ls prof <name>      switch profession: alchemy, blacksmithing, cooking, enchanting,",
  "                       engineering, first aid, leatherworking, tailoring",
  "                       mining, herbalism, skinning, fishing (each stays on screen until you close it)",
  "  /ls dock, /ls float, /ls compact, /ls lock, /ls reset",
  "  /ls scale <70-150>, /ls alpha <40-100>, /ls nav <auto|tomtom|blizzard|arrow>, /ls dockx <n>, /ls debug",
}

function Cmd.help(arg) for _, l in ipairs(arg == "all" and HELP_ALL or HELP) do print(l) end end
function Cmd.picker() LS.TogglePicker() end
function Cmd.pair() LS.TogglePair() end
function Cmd.alts() LS.ToggleAlts() end
function Cmd.route() LS.ToggleRoute() end
function Cmd.earn() LS.ToggleEarn() end
function Cmd.specialize() LS.TogglePaths() end
function Cmd.poisons() LS.TogglePoisons() end
function Cmd.gear() LS.ToggleGear() end
function Cmd.best() LS.ToggleMoves() end
function Cmd.more() if LS.ShowMore then LS.ShowMore() end end

function Cmd.toggle()
  local db = LS.DB()
  db.hidden = not db.hidden
  if db.hidden then say("hidden. Type /ls to choose a profession, or /ls show to bring it back.")
  elseif LS.Mode() == "dock" and not ProfessionWindowOpen() then say("it will appear when you open one of your profession windows.")
  else say("shown.") end
  LS.Refresh()
end

function Cmd.dock()
  local db = LS.DB(); db.mode = "dock"; db.hidden = false
  say("docked beside your profession window."); LS.Refresh()
end
function Cmd.float()
  local db = LS.DB(); db.mode = "float"; db.hidden = false
  say("floating tracker. Drag it anywhere."); LS.Refresh()
end
function Cmd.settings() LS.ToggleSettings() end
function Cmd.options(arg) if arg == "chat" then LS.PrintOptions() else LS.ToggleOptions() end end
Cmd.advice = Cmd.options
function Cmd.plan(arg) if arg == "chat" then LS.PrintPlan() else LS.TogglePlanner() end end
function Cmd.welcome() if LS.ShowWelcome then LS.ShowWelcome() end end
function Cmd.new() if LS.ShowNews then LS.ShowNews() end end
function Cmd.compact() local db = LS.DB(); db.compact = not db.compact; LS.Refresh() end
function Cmd.shop(arg)
  if arg == "chat" then LS.PrintShop()
  elseif arg == "auc" or arg == "auctionator" then LS.SendToAuctionator()
  else LS.ToggleShop() end
end
function Cmd.lock()
  local db = LS.DB(); db.locked = not db.locked
  say("panel " .. (db.locked and "locked" or "unlocked") .. ".")
  if LS.RefreshSettings then LS.RefreshSettings() end
end
function Cmd.reset()
  local db = LS.DB()
  db.left, db.top, db.dockX, db.scale, db.alpha = nil, nil, nil, nil, nil
  db.mode, db.hidden, db.compact, db.locked = "dock", false, false, false
  if db.mapIcon then db.mapIcon.angle = nil end
  LS.MapIconUpdate(); say("layout reset."); LS.Refresh()
end
function Cmd.dockx(arg)
  local db = LS.DB()
  local n = tonumber(arg:match("^(-?%d+)"))
  if n then db.dockX = n; say("dock offset " .. n .. "."); LS.Refresh()
  else say("use /ls dockx 50 (bigger moves the panel right, smaller moves it left). Now: " .. (db.dockX or 50)) end
end

function Cmd.scale(arg)
  local db = LS.DB()
  local n = tonumber(arg:match("^([%d%.]+)"))
  if not n then say("use /ls scale 100 (percent, 70 to 150). Now: " .. math.floor((db.scale or 1) * 100 + 0.5)); return end
  if n > 5 then n = n / 100 end
  db.scale = math.max(0.7, math.min(1.5, n))
  say("size " .. math.floor(db.scale * 100 + 0.5) .. "%."); LS.Refresh()
  if LS.RefreshSettings then LS.RefreshSettings() end
end

function Cmd.alpha(arg)
  local db = LS.DB()
  local n = tonumber(arg:match("^([%d%.]+)"))
  if not n then say("use /ls alpha 100 (percent, 40 to 100). Now: " .. math.floor((db.alpha or 1) * 100 + 0.5)); return end
  if n > 1.5 then n = n / 100 end
  db.alpha = math.max(0.4, math.min(1, n))
  say("background " .. math.floor(db.alpha * 100 + 0.5) .. "%."); LS.Refresh()
  if LS.RefreshSettings then LS.RefreshSettings() end
end

-- The add-on button in the minimap's add-on menu (where the client has one): left-click shows the profession picker,
-- right-click opens settings.
function LevelSmith_OnAddonCompartmentClick(_, button)
  if button == "RightButton" then LS.ToggleSettings() else LS.TogglePicker() end
end
function LevelSmith_OnAddonCompartmentEnter(_, frame)
  if not GameTooltip then return end
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  LS.Tip():AddLine("LevelSmith")
  LS.Tip():AddLine("Click: choose a profession", 1, 1, 1)
  LS.Tip():AddLine("Right-click: settings", 1, 1, 1)
  GameTooltip:Show()
end
function LevelSmith_OnAddonCompartmentLeave() if GameTooltip then GameTooltip:Hide() end end

if LS.L10N.Tooltips then LS.L10N.Tooltips(); LS.L10N.Professions() end
