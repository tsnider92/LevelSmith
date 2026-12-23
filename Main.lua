-- Events, visibility and slash commands.
-- Layouts: "dock" (default) = attached beside your profession window, only shown while it is open.
--          "float" = always-on movable tracker. Close it with the X, or /ls to bring it back.
local _, LS = ...
local f = LS.frame
local WINDOWS = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }

function LS.Mode() return LS.DB().mode or "dock" end

function LS.OpenWindowFrame()
  for _, n in ipairs(WINDOWS) do
    local fr = _G[n]
    if fr and fr.IsShown and fr:IsShown() then return fr end
  end
end

-- A profession window is open and it belongs to a profession LevelSmith has a route for.
local function ProfessionWindowOpen()
  if not (LS.OpenWindowFrame() or LS.windowOpen) then return false end
  local info = LS.ProfInfo()
  if not info then return true end
  if LS.ProfKey(info) ~= nil then return true end
  -- a window whose profession can't be read yet (seen while dead or a ghost, or while it is still loading): the guide's own,
  -- rather than hiding the panel; a window of a profession without a route still hides it
  local named = (type(info.professionName) == "string" and info.professionName ~= "")
  local id = tonumber(info.professionID) or 0
  return not named and id == 0
end

function LS.Hide()
  LS.DB().hidden = true
  LS.SetTrack(nil)
  f:Hide()
  if LS.shopFrame then LS.shopFrame:Hide() end
end

-- The route against this game, kept for the panel's ROUTE line: grey = steps the game says go grey before they end (the route is
-- wrong for this game there); missing = steps whose recipe isn't in the window's list (often just not learned yet).
LS.checkResult = {}
function LS.NoteCheck(issues)
  local r = { grey = 0, missing = 0, steps = #LS.route, greyKnown = issues.greyKnown or 0 }
  for _, x in ipairs(issues) do
    if x.kind == "grey" then r.grey = r.grey + 1 elseif x.kind == "missing" then r.missing = r.missing + 1 end
  end
  LS.checkResult[LS.prof] = r
  return r
end

local function DoRefresh()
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
  if st.complete and not open then show = false end
  LS.lastShow = { show = show, open = open, hidden = db.hidden and true or false, mode = LS.Mode(), at = GetTime and GetTime() or 0 }
  if not show then
    f:Hide()
    return
  end
  -- gathering has nothing to buy or craft: the More windows belong to the profession you left
  if st.gather then for _, w in ipairs({ LS.shopFrame, LS.optionsFrame }) do if w:IsShown() then w:Hide() end end end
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
  Sig({ db.alpha, db.compact, db.scale, db.mode, db.dockX, db.locked, db.nav, LS.navTarget and LS.navTarget.name,
        LS.OpenWindowFrame() ~= nil, LS.windowOpen, UIParent and UIParent:GetHeight(), f:GetScale(), LS.PriceSource and LS.PriceSource(),
        (f.doneUntil and GetTime() < f.doneUntil) and "done" or "" }, out)
  return table.concat(out)
end

-- Never let a drawing problem spill errors all over the screen: remember it, tell the player once, keep going.
function LS.Refresh()
  local ok, err = xpcall(DoRefresh, function(e)
    local trace = debugstack and debugstack(2, 8, 0) or ""
    return tostring(e) .. (trace ~= "" and ("\n" .. trace) or "")
  end)
  if ok then return end
  local first = tostring(err):match("^[^\n]*") or "?"
  if LS.lastErrorLine ~= first then
    LS.lastErrorLine = first
    if geterrorhandler then pcall(geterrorhandler(), "LevelSmith: " .. first) end
  end
  LS.lastError = err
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
  if not LS.retryQueued and C_Timer and C_Timer.After then
    LS.retryQueued = true
    C_Timer.After(1.5, function() LS.retryQueued = false; LS.Refresh() end)
  end
  if not LS.errorTold then
    LS.errorTold = true
    LS.Say("something went wrong while drawing. The addon keeps running; type /ls debug and send me the last line.")
  end
end

-- One refresh per burst of events. The noisy ones (every bag change while looting or crafting, the recipe list's updates) wait
-- longer, so a stream of them costs at most a little over one refresh a second.
local pending
local function Queue(delay)
  if pending then return end
  pending = true
  C_Timer.After(delay or 0.2, function() pending = false; LS.Refresh() end)
end
local NOISY = { BAG_UPDATE_DELAYED = true, TRADE_SKILL_LIST_UPDATE = true, GET_ITEM_INFO_RECEIVED = true }

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE",
                     "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED",
                     "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "LOADING_SCREEN_DISABLED",
                     "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
  pcall(ev.RegisterEvent, ev, e)
end

-- The windows themselves: a window that opens or closes without the trade-skill events (seen around dying and releasing)
-- still brings the panel up or puts it away. Hooked once, when each window first exists.
local hooked = {}
local function HookWindows()
  for _, n in ipairs(WINDOWS) do
    local fr = _G[n]
    if fr and not hooked[n] and fr.HookScript then
      hooked[n] = true
      pcall(fr.HookScript, fr, "OnShow", function() Queue() end)
      pcall(fr.HookScript, fr, "OnHide", function() if not LS.OpenWindowFrame() then LS.windowOpen = false end Queue() end)
    end
  end
end
LS.HookWindows = HookWindows

local function Welcome()
  local db = LS.DB()
  if db.seenVersion == LS.version then return end
  db.seenVersion = LS.version
  LS.Say("v" .. LS.version .. " loaded. Open a profession window (K) and the guide appears beside it. Type /ls settings to adjust it, /ls help for everything.")
end

ev:SetScript("OnEvent", function(_, event)
  HookWindows()
  if event == "TRADE_SKILL_SHOW" then
    LS.windowOpen = true
    if LS.Mode() == "dock" then LS.DB().hidden = false end  -- opening the window brings it back
  elseif event == "TRADE_SKILL_CLOSE" then
    LS.windowOpen = false
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if not LS.waitingItems then return end          -- only refresh if we were waiting for an item name
    LS.waitingItems = false
    if LS.waitingGear then LS.waitingGear = false; if LS.AdviceReset then LS.AdviceReset() end end   -- crafted gear to judge
  elseif event == "PLAYER_ENTERING_WORLD" then
    Welcome()
  elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
    -- at a vendor: one line on the gear in your bags (sell, disenchant or vendor), once per visit
    if event == "MERCHANT_SHOW" and LS.DB().deTips ~= false and LS.BagSummary then
      local ok, line = pcall(LS.BagSummary)
      if ok and line then LS.Say(line) end
    end
    -- learn what this vendor charges for crafting materials; redraw only if a price changed and something shows prices
    local ok, n = pcall(LS.LearnMerchant)
    if not (ok and n and n > 0) then return end
    if LS.ShopUpdate then pcall(LS.ShopUpdate) end
    if LS.OptionsUpdate then pcall(LS.OptionsUpdate) end
  end
  Queue(NOISY[event] and 0.75 or 0.2)
end)

-- Slash commands ----------------------------------------------------------------------------------------------
local say = function(t) LS.Say(t) end
local Cmd = {}

-- Everything is on the panel (More, Settings); help shows the three commands you need, /ls help all the rest.
local HELP = {
  "|cff9fb4ffLevelSmith|r: everything is on the panel. Its More button has Next, Shopping and Gear.",
  "  /ls                  show or hide the panel",
  "  /ls settings         layout, size, navigation, and the profession planner",
  "  /ls help all         every command (for macros and controllers)",
}
local HELP_ALL = {
  "|cff9fb4ffLevelSmith|r commands:",
  "  /ls more             the More window (Next, Shopping, Gear)",
  "  /ls craft [n|all]    craft the craft-now recipe (good for a macro or a controller)",
  "  /ls open             show the craft-now recipe in your profession window",
  "  /ls go [rank]        walk to a trainer;  /ls next other trainer;  /ls stop cancel",
  "  /ls check            check this profession's route against your game's recipe list",
  "  /ls auto [on|off]    let the craft card follow LevelSmith's advice",
  "  /ls spec [name|auto] the spec gear is judged for (default: from your talents)",
  "  /ls de [on|off]      disenchant line in item tooltips, and the bag summary at vendors",
  "  /ls bags             the gear in your bags: sell, disenchant or vendor",
  "  /ls mat [on|off]     farming help in material tooltips",
  "  /ls plan, /ls shop, /ls advice, /ls new, /ls welcome, /ls status",
  "  /ls prof <name>      switch profession: alchemy, blacksmithing, cooking, enchanting,",
  "                       engineering, first aid, leatherworking, tailoring",
  "                       mining, herbalism, skinning, fishing (these stay on screen while you gather)",
  "  /ls dock, /ls float, /ls compact, /ls lock, /ls reset",
  "  /ls scale <70-150>, /ls alpha <40-100>, /ls nav <auto|tomtom|blizzard|arrow>, /ls dockx <n>, /ls debug",
}

function Cmd.help(arg) for _, l in ipairs(arg == "all" and HELP_ALL or HELP) do print(l) end end
function Cmd.more() if LS.ShowMore then LS.ShowMore() end end

function Cmd.toggle()
  local db = LS.DB()
  db.hidden = not db.hidden
  if db.hidden then say("hidden. Type /ls to show it again.")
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
function Cmd.open() LS.OpenCurrent() end
function Cmd.options(arg) if arg == "chat" then LS.PrintOptions() else LS.ToggleOptions() end end
Cmd.advice = Cmd.options
function Cmd.check()
  if LS.NoRecipes() then return end
  local issues = LS.RouteCheck()
  if not issues then say("open your " .. tostring(LS.PROFNAME) .. " window first, then type /ls check.") return end
  LS.NoteCheck(issues); LS.Refresh()
  local gk = issues.greyKnown or 0
  if #issues == 0 then
    if gk == 0 then
      say("every " .. LS.PROFNAME .. " route step is in your recipe list. Your game doesn't say where recipes go grey, so that part can't be checked here: the craft card still warns you the moment a recipe actually turns grey.")
    else
      say("the " .. LS.PROFNAME .. " route matches your game: every step is in your recipe list and none goes grey early (" .. gk .. " of " .. #LS.route .. " steps had a grey level to check).")
    end
    return
  end
  say(#issues .. " " .. LS.PROFNAME .. " steps need a look (send me these lines and I'll fix the route):")
  for _, x in ipairs(issues) do print("  " .. x.text) end
  print("  'not in your recipe list' is normal for recipes you haven't learned yet; the card's Get note says where they come from.")
end
function Cmd.plan(arg) if arg == "chat" then LS.PrintPlan() else LS.TogglePlanner() end end
function Cmd.spec(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local trees = LS.SpecTrees()
  if arg == "" then
    local _, name, how = LS.Spec()
    local names = {}
    for _, t in ipairs(trees) do names[#names + 1] = t[1]:lower() end
    say("upgrades are judged for your " .. LS.SpecName() .. (how == "talents" and " (from your talents)" or how == "set" and " (you set it)" or " (your class's leveling default until you spend talent points)")
      .. ". Change it: /ls spec " .. table.concat(names, " | ") .. " | auto")
    return
  end
  if arg == "auto" then LS.DB().spec = nil
  else
    local found
    for _, t in ipairs(trees) do if t[1]:lower() == arg:lower() then found = t[1] end end
    if not found then say("no " .. arg .. " spec for your class. Try /ls spec on its own for the list.") return end
    LS.DB().spec = found
  end
  if LS.AdviceReset then LS.AdviceReset() end
  LS.Refresh()
  if LS.OptionsUpdate then LS.OptionsUpdate() end
  say("upgrades are now judged for your " .. LS.SpecName() .. ".")
end
function Cmd.welcome() if LS.ShowWelcome then LS.ShowWelcome() end end
function Cmd.new() if LS.ShowNews then LS.ShowNews() end end
function Cmd.de(arg)
  local db = LS.DB()
  local on
  if arg == "on" then on = true elseif arg == "off" then on = false else on = db.deTips == false end
  db.deTips = on
  if LS.RefreshSettings then LS.RefreshSettings() end
  say(on and "item tooltips show what an item likely disenchants into, what that's worth, and whether to sell or disenchant it."
         or "disenchant advice in item tooltips is off.")
end
function Cmd.mat(arg)
  local db = LS.DB()
  local on
  if arg == "on" then on = true elseif arg == "off" then on = false else on = db.matTips == false end
  db.matTips = on
  if LS.RefreshSettings then LS.RefreshSettings() end
  say(on and "material tooltips show how many you need, how to get it, the best place and what else to farm on the same trip."
         or "farming help in material tooltips is off.")
end
function Cmd.bags()
  local list, s = LS.BagAdvice()
  if #list == 0 then say("no gear in your bags that can be disenchanted.") return end
  say("the gear in your bags, best first:")
  local M, P, C = LS.T.Money, LS.T.Paint, LS.T.C
  local WORD = { auction = "auction", disenchant = s.enchanter and "disenchant" or "as dust", vendor = "vendor", unknown = "no prices yet" }
  for i, v in ipairs(list) do
    if i > 20 then print("  and " .. (#list - 20) .. " more") break end
    local col = (v.action == "disenchant" and C.good) or (v.action == "auction" and C.info) or C.dim
    print("  " .. v.link .. "  " .. P(col, WORD[v.action] or v.action) .. (v.value and ("  " .. M(v.value)) or "")
      .. ((v.gain or 0) > 0 and v.action ~= "vendor" and P(C.faint, "  (+" .. M(v.gain) .. " over the vendor)") or ""))
  end
  local line = LS.BagSummary()
  if line then say(line:gsub(" /ls bags lists them%.", "")) end
end
function Cmd.auto(arg)
  local on
  if arg == "on" then on = true elseif arg == "off" then on = false else on = not LS.SmartOn() end
  LS.SetSmart(on)
  say(on and "the craft card follows LevelSmith's advice: guaranteed points with your own materials first, never green."
         or "the craft card follows the guide's route.")
  if LS.OptionsUpdate then LS.OptionsUpdate() end
end
Cmd.cheapest = Cmd.auto
function Cmd.craft(arg) LS.CraftCurrent(arg ~= "" and arg or nil) end
function Cmd.go(arg) LS.GoTrainer(arg:match("^(%a+)")) end
function Cmd.stop() LS.NavStop() end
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
  say("layout reset."); LS.Refresh()
end
function Cmd.next()
  local t = LS.state and LS.state.training
  if t then LS.NextTrainer(t.rank); LS.Refresh() else say("no training needed right now.") end
end

-- Short names people actually type. Anything else is matched as the start of a profession name ("ench", "first").
local PROF_ALIAS = { lw = "leatherworking", bs = "blacksmithing", fa = "firstaid", alch = "alchemy", eng = "engineering",
                     ench = "enchanting", tail = "tailoring", cook = "cooking", herb = "herbalism", herbs = "herbalism", skin = "skinning", fish = "fishing", smith = "blacksmithing", leather = "leatherworking" }

-- Returns the profession key for what was typed, or nil plus the list of keys it could have meant.
local function MatchProfession(arg)
  local want = (arg or ""):lower():gsub("[^%a]", "")          -- "first aid" and "first-aid" both become "firstaid"
  if want == "" then return nil, {} end
  want = PROF_ALIAS[want] or want
  local hits = {}
  for k, P in pairs(LS.PROFS) do
    local full = P.name:lower():gsub("[^%a]", "")
    if full == want then return k, { k } end                    -- an exact name always wins
    if full:sub(1, #want) == want then hits[#hits + 1] = k end
  end
  table.sort(hits)
  if #hits == 1 then return hits[1], hits end
  return nil, hits
end

local function SortedKeys()
  local all = {}
  for k in pairs(LS.PROFS) do all[#all + 1] = k end
  table.sort(all)
  return all
end

function Cmd.prof(arg)
  local key, hits = MatchProfession(arg)
  local windowOpen = LS.OpenWindowFrame() or LS.windowOpen
  if key and LS.IsGather(key) and not windowOpen then LS.Track(key) return end
  if key and not windowOpen then LS.SetTrack(nil) end          -- a crafting profession takes over from the one kept on screen
  if key then
    -- the guide always follows an open profession window, so there is nothing to switch while one is open
    local openKey = (LS.OpenWindowFrame() or LS.windowOpen) and LS.ProfKey(LS.ProfInfo())
    if openKey and openKey ~= key then
      say("the guide follows the profession window you have open (" .. LS.PROFS[openKey].name .. "). Close it first, or open "
        .. LS.PROFS[key].name .. " instead.")
      return
    end
    LS.SetProfession(key); LS.CharDB().active = key; LS.DB().hidden = false
    say("tracking " .. LS.PROFNAME .. "."); LS.Refresh()
    return
  end
  local names = {}
  for _, k in ipairs(#hits > 1 and hits or SortedKeys()) do names[#names + 1] = LS.PROFS[k].name:lower() end
  if #hits > 1 then
    say("that could be " .. table.concat(names, " or ") .. ". Type a few more letters.")
  else
    say("use /ls prof " .. table.concat(names, " | ") .. " (now: " .. LS.PROFNAME .. ").")
  end
end

function Cmd.status()
  say("all professions:")
  for _, r in ipairs(LS.Overview()) do
    if not r.skill then
      print("  " .. r.name .. ": not seen yet (open its window once)")
    elseif not r.step then
      print("  " .. r.name .. " " .. r.skill .. "/" .. r.total .. ": route complete")
    else
      local line = "  " .. r.name .. " " .. r.skill .. "/" .. r.total .. ": "
      local t = r.training
      line = line .. (t and t.atCap and "train first, then " or "") .. (r.gather and "gather " or "craft ") .. r.step .. " (" .. r.range .. ")"
      if t then
        line = line .. " | train " .. t.rank .. ": " .. (t.status == "ready" and "ready now" or (t.status == "level" and ("needs level " .. t.minLevel) or ("at skill " .. t.minSkill)))
        if t.trainer then line = line .. " (" .. t.trainer.name .. ", " .. t.trainer.zone .. ")" end
      end
      print(line)
    end
  end
end

function Cmd.dockx(arg)
  local db = LS.DB()
  local n = tonumber(arg:match("^(-?%d+)"))
  if n then db.dockX = n; say("dock offset " .. n .. "."); LS.Refresh()
  else say("use /ls dockx 50 (bigger moves the panel right, smaller moves it left). Now: " .. (db.dockX or 50)) end
end

function Cmd.nav(arg)
  local db = LS.DB()
  local m = arg:match("^(%a+)")
  if m == "auto" or m == "tomtom" or m == "blizzard" or m == "arrow" then
    db.nav = m; say("navigation: " .. m)
    if LS.RefreshSettings then LS.RefreshSettings() end
  else
    say("use /ls nav auto, tomtom, blizzard or arrow (now: " .. (db.nav or "auto") .. ").")
  end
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

function Cmd.export()
  local ex = LS.DB().export or {}
  print("LS1|" .. tostring(ex.skill) .. "|" .. tostring(ex.recipe) .. "|" .. tostring(ex.craftsLeft)
    .. "|" .. tostring(ex.until_) .. "|" .. table.concat(ex.need or {}, ";"))
end

function Cmd.debug()
  local db = LS.DB()
  local TS = C_TradeSkillUI
  local info = LS.ProfInfo()
  print("|cff9fb4ffLevelSmith debug|r  v" .. tostring(LS.version))
  if LS.lastError then print("last error: " .. tostring(LS.lastError)) else print("last error: none") end
  local ls = LS.lastShow
  print("player dead:", tostring(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")), "| last refresh:", ls and ((ls.show and "shown" or "hidden")
    .. " (window open " .. tostring(ls.open) .. ", hidden setting " .. tostring(ls.hidden) .. ", " .. tostring(ls.mode) .. ")") or "none",
    "| panel shown:", tostring(LS.frame:IsShown()), "alpha:", string.format("%.2f", LS.frame:GetAlpha() or -1))
  print("layout:", LS.Mode(), "hidden:", tostring(db.hidden), "scale:", tostring(db.scale), "alpha:", tostring(db.alpha),
        "view:", tostring(LS.frame.layoutMode), "tracking:", tostring(LS.prof), "key from window:", tostring((LS.ProfKey(info))))
  print("font:", tostring(LS.T and LS.T.FONT), "| nav options here:", LS.NavProviders and LS.NavProviders() or "?",
        "| GetPlayerFacing:", GetPlayerFacing and "yes" or "NO", "| GetMapWorldSize:", (C_Map and C_Map.GetMapWorldSize) and "yes" or "NO")
  print("TomTom:", TomTom and "yes" or "no", "Auctionator:", LS.PriceSource() or "no", "nav:", db.nav or "auto",
        "player map:", tostring(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")))
  print("faction:", tostring(UnitFactionGroup and UnitFactionGroup("player")), "maxSkill saved:", tostring(LS.PDB().maxSkill))
  print("C_TradeSkillUI:", TS and "yes" or "NO")
  for _, fn in ipairs({ "GetBaseProfessionInfo", "GetProfessionInfoBySkillLineID", "GetRecipeInfo", "GetRecipeSchematic", "OpenRecipe" }) do
    print("  " .. fn .. ":", (TS and TS[fn]) and "yes" or "NO")
  end
  print("Enum.TradeskillRelativeDifficulty:", (Enum and Enum.TradeskillRelativeDifficulty) and "yes" or "NO")
  for _, n in ipairs(WINDOWS) do
    local fr = _G[n]
    print("  frame " .. n .. ":", fr and "exists" or "no", fr and fr.IsShown and (fr:IsShown() and "shown" or "hidden") or "")
  end
  local pf = _G.ProfessionsFrame
  if pf then
    pcall(function()
      for k, v in pairs(pf) do
        if type(k) == "string" and type(v) == "table" and v.IsShown and k:find("Page") then
          print("  ProfessionsFrame." .. k .. ":", v:IsShown() and "SHOWN" or "hidden")
        end
      end
    end)
  end
  pcall(function()
    local seen = {}
    for k, v in pairs(_G) do
      if type(k) == "string" and type(v) == "table" and k:find("Frame$") and not k:find("^LevelSmith")
         and (k:find("Profession") or k:find("TradeSkill") or k:find("Craft") or k:find("Cooking") or k:find("FirstAid")) then
        local ok, shown = pcall(function() return v.IsShown and v:IsShown() and v.GetParent and v:GetParent() == UIParent end)
        if ok and shown then seen[#seen + 1] = k end
      end
    end
    table.sort(seen)
    print("top-level frames shown that look like profession windows: " .. (#seen > 0 and table.concat(seen, ", ") or "none"))
  end)
  if info then
    print("profession:", info.professionName, "id", info.professionID, "skill", info.skillLevel, "/", info.maxSkillLevel)
  else
    print("No profession info (open your profession window first).")
  end
  -- Can the route's recipes be matched to this window's recipes? (Recipe names are the risky part.)
  if TS and info and LS.ProfKey(info) == LS.prof then
    local map, n, display = LS.RecipeMap()
    if not map then
      print("recipe list: not loaded yet. Wait a second and type /ls debug again.")
    else
      local matched, missing = 0, {}
      for _, s in ipairs(LS.route) do
        local ok
        if s[3] and s[3] > 0 then
          ok = LS.Safe(TS.GetRecipeInfo, s[3]) ~= nil
        elseif s.name then
          ok = map[s.name:lower()] ~= nil
          for _, nm in ipairs(s.tryNames or {}) do ok = ok or map[nm:lower()] ~= nil end
        else
          ok = true
        end
        if ok then matched = matched + 1 else missing[#missing + 1] = s.name or ("spell " .. tostring(s[3])) end
      end
      print("recipes in this window:", n, "| " .. LS.PROFNAME .. " route steps matched:", matched .. "/" .. #LS.route)
      if #missing > 0 then
        print("  not matched (recipe not learned yet, or the name differs): " .. table.concat(missing, "; "))
        local names = {}
        for _, shown in pairs(display or {}) do names[#names + 1] = shown end
        table.sort(names)
        print("  recipes the window lists: " .. table.concat(names, "; "):sub(1, 1200))
      end
    end
  else
    print("Open this profession's window and type /ls debug again to see how many route steps match its recipes.")
  end
  -- Showing a recipe in the profession window: what this window exposes, and what the last click did.
  local okRep, rep = pcall(LS.OpenReport)
  if okRep and type(rep) == "table" then
    for _, line in ipairs(rep) do print(line) end
  else
    print("open recipe: report failed (" .. tostring(rep) .. ")")
  end
  local ri = TS and LS.Safe(TS.GetRecipeInfo, 7418)
  print("recipe 7418:", ri and (tostring(ri.name) .. " diff=" .. tostring(ri.relativeDifficulty) .. " learned=" .. tostring(ri.learned)) or "nil")
  local sc = TS and LS.Safe(TS.GetRecipeSchematic, 7418, false)
  print("schematic 7418:", sc and (#(sc.reagentSlotSchematics or {}) .. " reagent slots") or "nil")
  local skill, live = LS.ReadSkill()
  print("skill:", tostring(skill), live and "(live)" or "(saved)")
end

-- The add-on button in the minimap's add-on menu (where the client has one): left-click shows the profession planner,
-- right-click opens settings.
function LevelSmith_OnAddonCompartmentClick(_, button)
  if button == "RightButton" then LS.ToggleSettings() else LS.TogglePlanner() end
end
function LevelSmith_OnAddonCompartmentEnter(_, frame)
  if not GameTooltip then return end
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  GameTooltip:AddLine("LevelSmith")
  GameTooltip:AddLine("Click: profession planner", 1, 1, 1)
  GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
  GameTooltip:AddLine("Open a profession window for the guide.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end
function LevelSmith_OnAddonCompartmentLeave() if GameTooltip then GameTooltip:Hide() end end

SLASH_LEVELSMITH1, SLASH_LEVELSMITH2, SLASH_LEVELSMITH3 = "/ls", "/levelsmith", "/lsmith"
SlashCmdList.LEVELSMITH = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  local word, arg = msg:match("^(%S*)%s*(.-)$")
  if word == "" then word = "toggle" end
  if word == "show" or word == "hide" then
    local db = LS.DB()
    if (word == "show") == (not db.hidden) then LS.Refresh() return end
    word = "toggle"
  end
  local fn = Cmd[word]
  if type(fn) == "function" then
    local ok, err = pcall(fn, arg)
    if not ok then say("that command hit a snag (" .. tostring(err):match("^[^\n]*") .. "). Type /ls debug.") LS.lastError = tostring(err) end
  else
    Cmd.help()
  end
end

-- Key bindings (Bindings.xml): Options > Keybindings > AddOns > LevelSmith. A binding is a key press, so crafting from it is allowed.
BINDING_HEADER_LEVELSMITH = "LevelSmith"
BINDING_NAME_LEVELSMITH_CRAFT = "Craft the craft-now recipe"
BINDING_NAME_LEVELSMITH_OPEN = "Show the craft-now recipe in the window"
BINDING_NAME_LEVELSMITH_GO = "Go to the next trainer / stop"
BINDING_NAME_LEVELSMITH_TOGGLE = "Show or hide the panel"
BINDING_NAME_LEVELSMITH_SHOP = "Shopping list"
function LevelSmith_Binding(what)
  if what == "craft" then LS.CraftCurrent()
  elseif what == "open" then LS.OpenCurrent()
  elseif what == "go" then if LS.navTarget then LS.NavStop() else LS.GoTrainer() end
  elseif what == "toggle" then Cmd.toggle()
  elseif what == "shop" then LS.ToggleShop() end
end

-- Public, read-only API for companion add-ons such as "LevelSmith: DS Forever" (API version 1).
-- RegisterCallback(fn): fn(state) runs after every refresh, with the same table the panel draws from. Treat it as read-only.
-- GetState(): the last state, or nil before the first refresh.
_G.LevelSmithAPI = {
  version = 5,
  RegisterCallback = function(fn) if type(fn) == "function" then LS.RegisterCallback(fn) end end,
  GetState = function() return LS.state end,
  Refresh = function() LS.Refresh() end,
  Craft = function(arg) return LS.CraftCurrent(arg) end,      -- version 2
  OpenRecipe = function() return LS.OpenCurrent() end,        -- version 2
  -- version 3: is a profession window of a guided profession open; a frame whose top-left corner the docked panel takes while a
  -- window is open (nil = beside the window, as always)
  WindowOpen = function() return ProfessionWindowOpen() end,
  -- version 4: fn(recipeID, name) whenever the player picks a recipe in LevelSmith (the card, a route row, Open recipe, /ls open)
  RegisterPick = function(fn)
    if type(fn) ~= "function" then return end
    LS.pickListeners = LS.pickListeners or {}
    LS.pickListeners[#LS.pickListeners + 1] = fn
  end,
  -- version 5: the guide is on show somewhere with no profession window open, so material counts and training keep up there too
  Watch = function(on) LS.watched = on and true or nil end,
  -- version 5: the panel's choices, for a companion that shows them elsewhere. PickRecipe(id): the step's recipe (nil = the guide's
  -- own); AdviceOn / SetAdvice: the card follows LevelSmith's advice; NextTrainer: the next one that teaches the rank that is due;
  -- Shop(): the shopping list and its totals; SetShopScope("rank" | "all"): up to the next training, or the whole route
  PickRecipe = function(id) if not LS.P.gather then LS.PickOption(id) end end,
  AdviceOn = function() return LS.SmartOn() and true or false end,
  SetAdvice = function(on) LS.SetSmart(on) end,
  NextTrainer = function()
    local t = LS.state and LS.state.training
    if t then LS.NextTrainer(t.rank); LS.Refresh() end
  end,
  Shop = function()
    local list, _, totals = LS.ShopList()
    return list, totals, LS.ShopScope()
  end,
  SetShopScope = function(scope)
    LS.DB().shopScope = scope == "rank" and "rank" or "all"
    if LS.ShopUpdate then LS.ShopUpdate() end
  end,
  SetDockTarget = function(frame)
    if frame ~= nil and type(frame) ~= "table" then return end
    if LS.dockTarget ~= frame then LS.dockTarget = frame; if f:IsShown() then LS.ApplyPosition() end end
  end,
}
