-- Makes the open profession window show a recipe. The craft card, every route row and the Open recipe button come through here.
-- The game's own call is tried first. If the window has not moved to the recipe a moment later, the crafting page and the
-- recipe list are asked directly, then an old-style window. Where the window cannot be read back (so there is no telling
-- whether a way worked) every way that exists is used in turn. Everything is guarded: a client that differs from the one this
-- was written for never raises an error, it gets a plain message, and /ls debug lists what was tried and what the window exposes.
local _, LS = ...
local TS = C_TradeSkillUI
local Safe = LS.Safe

local function Page()
  local pf = _G.ProfessionsFrame
  return type(pf) == "table" and pf.CraftingPage or nil
end

local function Form()
  local page = Page()
  local form = type(page) == "table" and page.SchematicForm or nil
  if type(form) == "table" and type(form.GetRecipeInfo) == "function" then return form end
end

local function FormField(name)
  local page = Page()
  local form = type(page) == "table" and page.SchematicForm or nil
  return type(form) == "table" and form[name] or nil
end

local function ListSelection()
  local page = Page()
  local list = type(page) == "table" and page.RecipeList or nil
  local sb = type(list) == "table" and list.selectionBehavior or nil
  if type(sb) == "table" and type(sb.SelectElementDataByPredicate) == "function" then return sb end
end

-- Where the id of the recipe the window shows can be read from, best first. Each returns a number or nothing.
local READERS = {
  { "form info", function()
    local form = Form()
    local info = form and form:GetRecipeInfo()
    return type(info) == "table" and info.recipeID or nil
  end },
  { "form current", function()
    local info = FormField("currentRecipeInfo")
    return type(info) == "table" and info.recipeID or nil
  end },
  { "form schematic", function()
    local sch = FormField("recipeSchematic")
    return type(sch) == "table" and sch.recipeID or nil
  end },
  { "list selection", function()
    local sb = ListSelection()
    if not (sb and type(sb.GetFirstSelectedElementData) == "function") then return nil end
    local d = sb:GetFirstSelectedElementData()
    if type(d) ~= "table" then return nil end
    local ri = d.recipeInfo
    return (type(ri) == "table" and ri.recipeID) or d.recipeID
  end },
}

-- The recipe the window shows right now, and which reader saw it (nil when nothing is shown or it cannot be read).
function LS.ShownRecipe()
  for _, r in ipairs(READERS) do
    local ok, v = pcall(r[2])
    if ok and type(v) == "number" then return v, r[1] end
  end
end

-- Is there any way to tell which recipe the window shows? (A window that exposes nothing cannot be checked.)
local function Readable()
  return LS.ShownRecipe() ~= nil or Form() ~= nil
end

-- The recipe the window shows is the one wanted: same id, or the same name (a recipe can come back as its other rank).
local function Same(shown, id, name)
  if type(shown) ~= "number" then return false end
  if shown == id then return true end
  if not name then return false end
  local ri = TS and Safe(TS.GetRecipeInfo, shown)
  return type(ri) == "table" and type(ri.name) == "string" and ri.name:lower() == name:lower()
end

-- The recipes tab has to be the one showing, or there is nothing to select in.
local function EnsureRecipesTab()
  local pf, page = _G.ProfessionsFrame, Page()
  if type(pf) == "table" and type(page) == "table" and type(page.IsShown) == "function" and not page:IsShown()
     and type(pf.SetTab) == "function" and pf.recipesTabID then
    pcall(pf.SetTab, pf, pf.recipesTabID)
    return true
  end
end

-- Each way returns true when it was able to ask (the caller then checks whether the window moved), false when it does not
-- exist in this client. `wait` = how long the window gets to react before the next way is tried.
local WAYS = {
  { name = "game call", wait = 0.22, fn = function(id)
    if not (TS and type(TS.OpenRecipe) == "function") then return false end
    TS.OpenRecipe(id)
    return true
  end },
  { name = "crafting page", wait = 0.12, fn = function(id)
    local page = Page()
    if not (type(page) == "table" and type(page.SelectRecipe) == "function" and TS and type(TS.GetRecipeInfo) == "function") then return false end
    local info = TS.GetRecipeInfo(id)
    if type(info) ~= "table" then return false end
    page:SelectRecipe(info)
    return true
  end },
  { name = "recipe list", wait = 0.12, fn = function(id)
    local sb = ListSelection()
    if not sb then return false end
    sb:SelectElementDataByPredicate(function(arg)
      local d = arg
      if type(arg) == "table" and type(arg.GetData) == "function" then d = arg:GetData() end   -- a node or its data
      if type(d) ~= "table" then return false end
      local ri = d.recipeInfo
      if type(ri) == "table" and ri.recipeID == id then return true end
      return d.recipeID == id
    end)
    return true
  end },
  { name = "old-style window", wait = 0.12, fn = function(_, name)
    local g = _G
    local want = type(name) == "string" and name:lower()
    if not want then return false end
    local asked = false
    local tsf = g.TradeSkillFrame
    if type(tsf) == "table" and type(tsf.IsShown) == "function" and tsf:IsShown()
       and g.GetNumTradeSkills and g.GetTradeSkillInfo and g.TradeSkillFrame_SetSelection then
      for i = 1, g.GetNumTradeSkills() do
        local nm, kind = g.GetTradeSkillInfo(i)
        if kind ~= "header" and type(nm) == "string" and nm:lower() == want then g.TradeSkillFrame_SetSelection(i); asked = true; break end
      end
    end
    local cf = g.CraftFrame
    if not asked and type(cf) == "table" and type(cf.IsShown) == "function" and cf:IsShown()
       and g.GetNumCrafts and g.GetCraftInfo and g.CraftFrame_SetSelection then
      for i = 1, g.GetNumCrafts() do
        local nm = g.GetCraftInfo(i)
        if type(nm) == "string" and nm:lower() == want then g.CraftFrame_SetSelection(i); asked = true; break end
      end
    end
    return asked
  end },
}

local token = 0      -- a newer click makes the timers of an older one stop
local told = false   -- the /ls debug hint is added to the first failure only

local function After(sec, fn)
  if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

-- id = the recipe's id (nil when the step could not be matched to a recipe), label = its name for messages,
-- done(ok, result) = called once when the outcome is known (the interface uses it to flash what was clicked).
-- Returns true when the request was started, false when it could not be (a message says why).
function LS.OpenRecipe(id, label, done)
  local name = (type(label) == "string" and label ~= "") and label or nil
  label = name or "that recipe"
  local rec = { id = id, label = label, tried = {}, asked = 0 }
  token = token + 1
  local mine = token

  local function Finish(result, ok, message)
    rec.result, rec.ok = result, ok
    rec.shown, rec.shownHow = LS.ShownRecipe()
    LS.lastOpen = rec
    if message then LS.Say(message) end
    if done then pcall(done, ok, result) end
    return ok
  end

  if not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then
    return Finish("no window", false, "open your profession window first, then click " .. label .. " again.")
  end
  local info = LS.ProfInfo and LS.ProfInfo()
  if type(info) == "table" and LS.ProfKey and LS.ProfKey(info) ~= LS.prof then
    local wname = type(info.professionName) == "string" and info.professionName or "another profession"
    return Finish("wrong profession", false, "your open window is " .. wname .. ", but this guide is for " .. tostring(LS.PROFNAME)
      .. ". Open that profession's window, then click again.")
  end
  if not (type(id) == "number" and id > 0) then
    return Finish("not matched", false, "I can't find " .. label .. " in your profession window's recipe list. It may not be learned yet"
      .. " (see the Get note on the card). If it is learned, type /ls debug and send me what it prints.")
  end

  -- companions hear about every recipe the player picks (LevelSmith: DS Forever selects it in the bottom screen's Professions room)
  for _, fn in ipairs(LS.pickListeners or {}) do pcall(fn, id, name) end

  EnsureRecipesTab()
  if Same(LS.ShownRecipe(), id, name) then return Finish("already shown", true) end

  local readable = Readable()
  rec.readable = readable
  local ri = TS and Safe(TS.GetRecipeInfo, id)
  local unlearned = type(ri) == "table" and ri.learned == false

  local function Failed()
    local msg
    if unlearned then
      msg = "you haven't learned " .. label .. " yet, so your profession window can't show it. The Get note on the card says where to learn it."
    elseif rec.asked == 0 and (rec.errors or 0) > 0 then
      msg = "your profession window raised an error when I asked it to show " .. label .. ". Click it in the window's list instead."
    elseif rec.asked == 0 then
      msg = "this profession window has no way for me to switch recipes. Click " .. label .. " in its list instead."
    else
      msg = "I asked your profession window to show " .. label .. " but can't see it switch. If it didn't, click it in the window's list."
    end
    if not unlearned and not told then
      told = true
      msg = msg .. " Type /ls debug and send me the 'open recipe' lines and I'll fix it."
    end
    Finish("failed", false, msg)
  end

  local i = 0
  local function Step()
    if mine ~= token then return end
    i = i + 1
    local way = WAYS[i]
    if not way then
      if rec.asked > 0 and not readable then
        -- nothing could be read back, so there is no telling; every way that exists has been asked
        return Finish("asked (cannot confirm): " .. table.concat(rec.tried, ", "), true)
      end
      return Failed()
    end
    local ok, did = pcall(way.fn, id, name)
    if not (ok and did) then
      if not ok then rec.errors = (rec.errors or 0) + 1 end
      rec.skipped = (rec.skipped or "") .. way.name .. (ok and " (not in this client)" or " (error)") .. "; "
      return Step()
    end
    rec.asked = rec.asked + 1
    rec.tried[#rec.tried + 1] = way.name
    After(way.wait, function()
      if mine ~= token then return end
      if readable and Same(LS.ShownRecipe(), id, name) then return Finish("ok via " .. way.name, true) end
      Step()
    end)
  end
  Step()
  return true
end

-- The recipe on the craft card right now.
function LS.OpenCurrent()
  local st = LS.state or LS.GetState()
  if LS.NoRecipes() then return false end
  if not st or st.complete or not st.step then
    LS.Say("this route is finished: there is no next recipe to open.")
    return false
  end
  return LS.OpenRecipe(st.step.spell, st.step.name)
end

-- Opens the followed profession's window (from a click only: the game refuses it otherwise).
function LS.CanOpenProfession() return TS and type(TS.OpenTradeSkill) == "function" end
function LS.OpenProfession()
  local ok, opened
  if LS.CanOpenProfession() then ok, opened = pcall(TS.OpenTradeSkill, LS.P.skillLine) end
  if not ok or opened == false then LS.Say("press K and click " .. tostring(LS.PROFNAME) .. " to open its window.") return false end
  return true
end

-- What the open window exposes and what the last click did, as lines for /ls debug.
function LS.OpenReport()
  local out = {}
  local function yn(v) return v and "yes" or "no" end
  local pf, page = _G.ProfessionsFrame, Page()
  out[#out + 1] = "open recipe: game call C_TradeSkillUI.OpenRecipe " .. yn(TS and type(TS.OpenRecipe) == "function")
  out[#out + 1] = "open recipe: ProfessionsFrame " .. yn(pf) .. ", CraftingPage " .. yn(page)
    .. ", SelectRecipe " .. yn(type(page) == "table" and type(page.SelectRecipe) == "function")
    .. ", recipe list selection " .. yn(ListSelection())
    .. ", recipes tab id " .. tostring(type(pf) == "table" and pf.recipesTabID or nil)
  local shown, how = LS.ShownRecipe()
  if shown then
    local ri = TS and Safe(TS.GetRecipeInfo, shown)
    out[#out + 1] = "open recipe: the window shows " .. shown .. (type(ri) == "table" and ri.name and (" (" .. ri.name .. ")") or "") .. " (read from: " .. how .. ")"
  else
    out[#out + 1] = "open recipe: cannot read which recipe the window shows (readers: " .. (Form() and "form " or "no form, ") .. "list " .. yn(ListSelection()) .. ")"
  end
  local st = LS.state
  if st and st.step then
    out[#out + 1] = "open recipe: craft card step is " .. tostring(st.step.name) .. ", recipe id " .. tostring(st.step.spell)
  end
  local r = LS.lastOpen
  if r then
    out[#out + 1] = "open recipe: last click on " .. tostring(r.label) .. " (id " .. tostring(r.id) .. "): " .. tostring(r.result)
      .. " | asked: " .. (#r.tried > 0 and table.concat(r.tried, ", ") or "nothing")
      .. (r.skipped and (" | skipped: " .. r.skipped) or "")
      .. " | window then showed " .. tostring(r.shown) .. (r.shownHow and (" via " .. r.shownHow) or "")
  else
    out[#out + 1] = "open recipe: no click yet. Click the recipe on the card, then type /ls debug again."
  end
  return out
end

-- Crafts the craft-now recipe without touching the profession window: for a controller (the AYN Thor), a macro "/ls craft" or the
-- key binding. One call to the game's own C_TradeSkillUI.CraftRecipe, the call the window's Create button makes.
-- arg: nil = what the step still needs (capped by what the bags allow), a number = that many, "all" = as many as can be made.
-- At an untrained skill cap, nil crafts nothing and says to train first.
-- An enchant goes on an item, so it is cast once and the game then asks for the item.
function LS.CraftCurrent(arg)
  local st = LS.state or LS.GetState()
  if LS.NoRecipes() then return false end
  if not st or st.complete or not st.step then
    LS.Say("this route is finished: there is nothing left to craft.")
    return false
  end
  local name = st.step.name or "that recipe"
  -- at a skill cap the step gives no points: only craft when the player asks for a number (or all) on purpose
  if st.capped and arg ~= "all" and not tonumber(arg or "") then
    LS.Say("crafting gives no skill points at " .. st.training.capSkill .. " until you learn " .. st.training.rank .. " " .. tostring(LS.PROFNAME)
      .. ". Train first (/ls go). To craft anyway, type how many: /ls craft 5.")
    return false
  end
  if not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then
    LS.Say("open your " .. tostring(LS.PROFNAME) .. " window first, then craft again.")
    return false
  end
  local info = LS.ProfInfo and LS.ProfInfo()
  if type(info) == "table" and LS.ProfKey and LS.ProfKey(info) ~= LS.prof then
    LS.Say("your open window is " .. (type(info.professionName) == "string" and info.professionName or "another profession")
      .. ", but this guide is for " .. tostring(LS.PROFNAME) .. ".")
    return false
  end
  local id = st.step.spell
  if not (type(id) == "number" and id > 0) then
    LS.Say("I can't find " .. name .. " in your recipe list yet. It may not be learned (see the Get note on the card).")
    return false
  end
  if not (TS and type(TS.CraftRecipe) == "function") then
    LS.Say("this client has no way for add-ons to craft. Use the Create button in the profession window.")
    return false
  end
  local ri = Safe(TS.GetRecipeInfo, id)
  if type(ri) == "table" and ri.learned == false then
    LS.Say("you haven't learned " .. name .. " yet. The Get note on the card says where to learn it.")
    return false
  end
  local enchant = type(ri) == "table" and ri.isEnchantingRecipe == true
  local can = Safe(TS.GetCraftableCount, id)
  if type(can) ~= "number" and type(ri) == "table" and type(ri.numAvailable) == "number" then can = ri.numAvailable end
  if type(can) == "number" and can < 1 then
    LS.Say("you don't have the materials for " .. name .. " yet. Type /ls shop to see what to buy.")
    return false
  end
  local want
  if arg == "all" then want = can or st.step.craftsLeft
  else want = tonumber(arg) or st.step.craftsLeft end
  want = math.floor(tonumber(want) or 1)
  if type(can) == "number" and want > can then want = can end
  if want < 1 then want = 1 end
  if enchant then want = 1 end
  local ok = pcall(TS.CraftRecipe, id, want)
  if not ok then
    LS.Say("the game refused to craft " .. name .. ". Try the Create button in the profession window.")
    return false
  end
  if enchant then
    LS.Say("enchanting: " .. name .. ". Now pick the item to put it on.")
  else
    LS.Say("crafting " .. want .. " x " .. name .. ".")
  end
  return true, want
end
