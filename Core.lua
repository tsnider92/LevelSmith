-- Shared by both editions (desktop and DS Forever): which profession window is open, the game's events, the refresh, and the public API.
-- Draws nothing. The edition's own main file (Main.lua, DSForever/DSForever.lua) loads after this one and sets:
--   LS.DoRefresh()      work out the state and show it (required)
--   LS.OnWindowOpen()   a profession window has just opened
--   LS.OnLogin()        entering the world
--   LS.OnSnag()         a refresh failed; it is tried again shortly
local _, LS = ...
local WINDOWS = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }
LS.WINDOWS = WINDOWS

-- WoW Forever's profession book (K) is a page of ProfessionsFrame, not a window of its own: with it showing, no profession is open.
local function Book(fr)
  local page = fr.BookPage
  return type(page) == "table" and page.IsShown and page or nil
end

function LS.OpenWindowFrame()
  for _, n in ipairs(WINDOWS) do
    local fr = _G[n]
    if fr and fr.IsShown and fr:IsShown() and not (Book(fr) and Book(fr):IsShown()) then return fr end
  end
end

-- A profession window is open and it belongs to a profession LevelSmith has a route for.
function LS.ProfessionWindowOpen()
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

-- Never let a drawing problem spill errors all over the screen: remember it, tell the player once, keep going.
function LS.Refresh()
  local ok, err = xpcall(LS.DoRefresh, function(e)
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
  if LS.OnSnag then pcall(LS.OnSnag) end
  if not LS.retryQueued and C_Timer and C_Timer.After then
    LS.retryQueued = true
    C_Timer.After(1.5, function() LS.retryQueued = false; LS.Refresh() end)
  end
  if not LS.errorTold then
    LS.errorTold = true
    LS.Say("something went wrong. The addon keeps running; type /ls debug and send me the last line.")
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
      local book = Book(fr)
      if book and book.HookScript then
        pcall(book.HookScript, book, "OnShow", function() LS.windowOpen = false; Queue() end)
        pcall(book.HookScript, book, "OnHide", function() Queue() end)
      end
    end
  end
end
LS.HookWindows = HookWindows

ev:SetScript("OnEvent", function(_, event)
  HookWindows()
  if event == "TRADE_SKILL_SHOW" then
    LS.windowOpen = true
    if LS.OnWindowOpen then LS.OnWindowOpen() end
  elseif event == "TRADE_SKILL_CLOSE" then
    LS.windowOpen = false
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if not LS.waitingItems then return end          -- only refresh if we were waiting for an item name
    LS.waitingItems = false
    if LS.waitingGear then LS.waitingGear = false; if LS.AdviceReset then LS.AdviceReset() end end   -- crafted gear to judge
  elseif event == "PLAYER_ENTERING_WORLD" then
    if LS.OnLogin then LS.OnLogin() end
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
  -- version 3: is a profession window of a guided profession open (Main.lua adds SetDockTarget for the desktop panel)
  WindowOpen = function() return LS.ProfessionWindowOpen() end,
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
  OpenPicker = function() LS.TogglePicker(true) end,          -- the profession picker, on the game's screen
  SetShopScope = function(scope)
    LS.DB().shopScope = scope == "rank" and "rank" or "all"
    if LS.ShopUpdate then LS.ShopUpdate() end
  end,
}
