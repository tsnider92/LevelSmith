-- Which recipes of the route you still have to learn: what, by which skill, and from whom (desktop edition only).
-- The route picks the best recipe whether you know it or not, so a player needs telling to go and learn it before the step begins.
--   LS.Knows(step)       true, false, or nil when your recipe list hasn't been seen yet (the profession window was never open)
--   LS.RouteRecipes(..)  the route's recipes between two skills, each once: name, by (the skill you need it at), known, how to get it
--   LS.ShopRange(i)      the shopping list of one skill range (1-75, 75-150, 150-225, 225-300)
-- The game's own recipe list has the last word. It is only there while the window is open, so what it said is kept per character.
local _, LS = ...
local TS = LS.TS or C_TradeSkillUI

local function Safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a = pcall(fn, ...)
  if ok then return a end
end

-- Where a route recipe comes from when no trainer teaches it and the step doesn't carry it as formulaName
local QUEST = "a quest from Derotain Mudsipper in Tanaris"
local SOURCE = { ["imperial plate belt"] = QUEST, ["imperial plate bracers"] = QUEST, ["imperial plate boots"] = QUEST,
                 ["imperial plate leggings"] = QUEST }
-- Taught by the Artisan trainers only, although the step begins below 225 (see the notes in the route files)
local ARTISAN = { ["black mageweave shoulders"] = true, ["heavy mithril axe"] = true, ["mithril coif"] = true }

local function Key(s) return tostring(s.name or (s[3] and s[3] > 0 and s[3]) or s.spell or "?"):lower() end
LS.StepKey = Key

-- The open window's learned recipes, read at most every 2 seconds: by ID and by lower-case name
local seen
local function Learned()
  if not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then return nil end
  if not TS or LS.ProfKey(LS.ProfInfo()) ~= LS.prof then return nil end
  if Safe(TS.IsTradeSkillLinked) or Safe(TS.IsTradeSkillGuild) then return nil end      -- somebody else's recipes
  local now = GetTime()
  if seen and seen.prof == LS.prof and now - seen.at < 2 then return seen end
  local ids = Safe(TS.GetAllRecipeIDs)
  if type(ids) ~= "table" or #ids == 0 then return nil end                              -- still loading
  local r = { prof = LS.prof, at = now, id = {}, name = {} }
  for _, rid in ipairs(ids) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    if type(ri) == "table" and ri.learned ~= false then
      r.id[rid] = true
      if type(ri.name) == "string" then r.name[ri.name:lower()] = true end
    end
  end
  seen = r
  return r
end

function LS.Knows(s)
  local pd, key = LS.PDB(), Key(s)
  if type(pd.known) ~= "table" then pd.known = {} end
  local sid = LS.ResolveSpell(s)
  local list = Learned()
  if list then
    local gen = LS.RECIPEID and LS.RECIPEID[LS.prof]
    local gid = gen and s.name and gen[s.name:lower()]
    local yes = (sid and list.id[sid]) or (gid and list.id[gid]) or (s.name and list.name[s.name:lower()])
    for _, n in ipairs(s.tryNames or {}) do yes = yes or list.name[n:lower()] end
    pd.looked, pd.known[key] = true, yes and true or nil
    return yes and true or false
  end
  if pd.known[key] then return true end
  if sid and Safe(IsPlayerSpell, sid) then return true end
  if pd.looked then return false end
end

local function Rank(from, key)
  if ARTISAN[key] or from >= 225 then return "Artisan" end
  -- First Aid's and Cooking's Expert rank is a book from a vendor: their usual trainers teach the recipes
  if from >= 150 and LS.prof ~= "firstaid" and LS.prof ~= "cooking" then return "Expert" end
  return from >= 50 and "Journeyman" or "Apprentice"
end

-- The route's recipes used between two skills, each once, in the order you need them
function LS.RouteRecipes(from, to)
  local out, had, get, first = {}, {}, {}, {}
  local function Add(s, by, step)
    local key = Key(s)
    -- a step's formulaName is about its side recipe when it names that one (the Philosopher's Stone)
    local text = step.formulaName or (step.formula and (LS.ITEM[step.formula] or LS.ItemName(step.formula))) or nil
    for _, a in ipairs(step.also or {}) do
      local mine = text and a.name and text:find(a.name, 1, true)
      if (mine and a ~= s) or (not mine and a == s) then text = nil end
    end
    get[key] = get[key] or SOURCE[key] or text                -- a later step with the same recipe doesn't repeat how to get it
    first[key] = first[key] or by
    if had[key] or by >= to or step[2] <= from then return end
    had[key] = true
    local sid = LS.ResolveSpell(s)
    local e = { key = key, name = s.name, by = first[key], spell = sid, makes = s.makes, known = LS.Knows(s), get = get[key] }
    if not e.name then
      local ri = sid and TS and Safe(TS.GetRecipeInfo, sid)
      e.name = (type(ri) == "table" and ri.name) or (C_Spell and Safe(C_Spell.GetSpellName, sid)) or (LS.PDB().names or {})[step[1]] or ("Recipe " .. tostring(sid))
    end
    if not e.get then
      e.rank = Rank(first[key], key)
      e.trainer = LS.PickTrainer(e.rank)
    end
    out[#out + 1] = e
  end
  for _, s in ipairs(LS.route or {}) do
    Add(s, s[1], s)
    for _, a in ipairs(s.also or {}) do Add(a, s[1], s) end
  end
  return out
end

-- "Lilyssia Nightbreeze, Stormwind City", or the item or quest that teaches it: "Recipe: ... (vendor in ...)"
function LS.LearnFrom(e)
  if e.get then return e.get end
  return e.trainer and (e.trainer.name .. ", " .. e.trainer.zone) or "a trainer"
end
function LS.LearnText(e)
  if not e.get then return "It's taught by " .. LS.LearnFrom(e) .. "." end
  return (e.get == QUEST and "It comes from " or "") .. e.get:gsub("%.$", "") .. "."
end

-- Shows the way to the trainer who teaches a recipe. The way ends once you know it.
local goal
function LS.GoLearn(e)
  if LS.navTarget then LS.NavStop() return end
  local t = e and (e.rank and LS.TrainerNow(e.rank) or e.trainer)
  if not t then return end
  LS.NavTo({ name = t.name, zone = t.zone, map = t.map, x = t.x, y = t.y, warn = t.warn, title = "Learn " .. e.name .. ": " .. t.name })
  goal = { target = LS.navTarget, prof = LS.prof, key = e.key }
end

-- The state the panel draws, with what to learn added. The recipe the route wants comes first: with "follow this advice" on, the
-- card would otherwise swap it for one you already know and never say so.
local GetState = LS.GetState
function LS.GetState()
  LS.Detect()
  local learn
  local skill = LS.ReadSkill()
  local crafting = not LS.P.gather and skill
  if crafting then
    for _, s in ipairs(LS.route) do
      if skill < s[2] then
        if LS.Knows(s) == false then learn = Key(s) end
        break
      end
    end
  end
  local smart = LS.SmartOn
  if learn then LS.SmartOn = function() return false end end
  local ok, st = pcall(GetState)
  LS.SmartOn = smart
  if not ok then error(st, 0) end
  if not crafting or st.complete or st.unlearned or not st.step then return st end
  if st.step.hold then learn = nil end                         -- still making parts: the next recipe is only coming up

  -- until its window was open once, nothing says which recipes this character knows: that comes first
  st.peek = LS.Knows(st.step) == nil and not LS.PDB().looked and not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) or nil
  local list = LS.RouteRecipes(st.skill, LS.TOTAL)
  local top = LS.NextBracket(st.skill)
  if st.skill >= top - 15 and top < LS.TOTAL then top = LS.NextBracket(top) end           -- about to train: what comes after it
  st.learnNext = {}
  for _, e in ipairs(list) do
    if e.known == false then
      if e.key == learn and not st.step.picked then
        st.step.learned = false
        e.name = st.step.name                                  -- the game's own spelling
        if not st.capped then st.learn = e end
      elseif e.by < top and #st.learnNext < 3 then
        st.learnNext[#st.learnNext + 1] = e
      end
    end
  end
  for _, r in ipairs(st.ladder) do
    for _, s in ipairs(LS.route) do if s[1] == r.from and s[2] == r.to then r.learn = LS.Knows(s) == false or nil end end
  end
  if goal and goal.prof == LS.prof and LS.navTarget == goal.target and LS.PDB().known[goal.key] then
    goal = nil
    C_Timer.After(0, function() if LS.navTarget then LS.NavStop() end end)                -- not in the middle of a refresh
  end
  return st
end

-- A recipe learned at a trainer or from an item, with the window closed
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "NEW_RECIPE_LEARNED")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_LIST_UPDATE")
ev:SetScript("OnEvent", function(_, event, rid)
  seen = nil
  if event ~= "NEW_RECIPE_LEARNED" or not rid then return end
  local ri = TS and Safe(TS.GetRecipeInfo, rid)
  local name = type(ri) == "table" and type(ri.name) == "string" and ri.name:lower() or nil
  local was = LS.prof
  for key, P in pairs(LS.PROFS) do
    if not P.gather then
      LS.SetProfession(key)
      for _, s in ipairs(P.route) do
        local each = { s }
        for _, a in ipairs(s.also or {}) do each[#each + 1] = a end
        for _, x in ipairs(each) do
          if LS.ResolveSpell(x) == rid or (name and x.name and x.name:lower() == name) then
            local pd = LS.PDB()
            pd.known = pd.known or {}; pd.known[Key(x)] = true
          end
        end
      end
    end
  end
  LS.SetProfession(was)
  if LS.Refresh then LS.Refresh() end
end)

-- Shopping by skill range ----------------------------------------------------------------------------------------------
LS.RANGES = { { 1, 75 }, { 75, 150 }, { 150, 225 }, { 225, 300 } }
function LS.RangeOf(skill)
  for i, r in ipairs(LS.RANGES) do if skill < r[2] then return i end end
  return #LS.RANGES
end

-- What to buy for one range. The materials in your bags go to the ranges in order, and what an earlier range crafts for a later one
-- (Fire Oil, bolts) isn't bought again: so it's what you need up to the range's end, minus what you need up to its start.
-- Returns list, from, to, totals like LS.ShopList; nil when your skill is already past the range.
function LS.ShopRange(i, key, set)
  if key then                                                      -- another profession than the one on screen (Pair.lua)
    local keep = LS.prof
    LS.SetProfession(key)
    local ok, list, from, to, totals = pcall(LS.ShopRange, i, nil, true)
    LS.SetProfession(keep)
    if not ok then error(list, 0) end
    return list, from, to, totals
  end
  if not set then LS.Detect() end
  local lo, hi = LS.RANGES[i][1], LS.RANGES[i][2]
  local skill = LS.ReadSkill() or 1
  if skill >= hi then return nil, lo, hi end
  local list, _, totals = LS.ShopList(LS.prof, skill, hi == LS.TOTAL and LS.TOTAL or hi)
  if skill >= lo then return list, skill, hi, totals end
  local before = {}
  for _, e in ipairs(LS.ShopList(LS.prof, skill, lo)) do before[e.id] = e end
  local out = {}
  local sum = { cost = 0, priced = 0, unpriced = 0, source = totals.source, untilSkill = hi, back = LS.SellBack(lo, hi < LS.TOTAL and hi or nil) }
  for _, e in ipairs(list) do
    local b = before[e.id]
    local n = e.missing - (b and b.missing or 0)
    if n > 0 then
      local left = b and 0 or e.have                          -- an earlier range uses up what you have of it
      out[#out + 1] = { id = e.id, name = e.name, missing = n, need = n + left, have = left, vendor = e.vendor, price = e.price, src = e.src,
                        cost = e.price and e.price * n or nil, goes = {} }
      for _, g in ipairs(e.goes or {}) do if g.to > lo then table.insert(out[#out].goes, g) end end
      if e.price then sum.cost, sum.priced = sum.cost + e.price * n, sum.priced + 1 else sum.unpriced = sum.unpriced + 1 end
      if e.src == "vendor" then sum.vendor = (sum.vendor or 0) + 1 end
    end
  end
  return out, lo, hi, sum
end
