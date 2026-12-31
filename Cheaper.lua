-- The cheaper route (desktop only): where RouteChoices.lua's recipes beat the route's at your prices, one click on the Route page puts them
-- in, and another brings the guide's own steps back. It never changes a route by itself. What you chose is kept per character, so the plan
-- stays the same from one scan to the next; the page says when it has stopped being the cheaper one.
--   LS.CheaperRoute()       { saves, list } for the open profession from your skill up, or nil
--   LS.UseCheaper(on)       puts them in, or takes them out again    LS.SwapWorth()  what your choice still saves now, nil without one
--   LS.RouteRecipes         every recipe still to learn also gets cost (copper), where it can be bought
local _, LS = ...
local max, min, ceil = math.max, math.min, math.ceil

-- The recipes to buy ------------------------------------------------------------------------------------------------------
-- The recipe's own item, and what a vendor asks where one sells it (the game's own buy price)
local SHEETS = {
  ["enchant boots - greater stamina"] = { 16215 }, ["enchant bracer - greater stamina"] = { 11225 }, ["lesser mana oil"] = { 20754, 10000 },
  ["wizard oil"] = { 20755, 20000 }, ["enchant shield - greater stamina"] = { 16217, 12000 }, ["runed arcanite rod"] = { 16243, 22000 },
  ["heavy silk bandage"] = { 16112, 2200 }, ["mageweave bandage"] = { 16113, 5000 },
  ["runecloth gloves"] = { 14481, 16000 }, ["runecloth shoulders"] = { 14504 },
  ["runic leather headband"] = { 15756, 22000 }, ["wicked leather gauntlets"] = { 15725, 12000 },
  ["brilliant smallfish"] = { 6325, 40 }, ["bristle whisker catfish"] = { 6330, 1200 }, ["filet of redgill"] = { 13941, 16000 },
  ["longjaw mud snapper"] = { 6328, 400 }, ["roast raptor"] = { 12228, 5000 }, ["tender wolf steak"] = { 18046, 12000 },
  ["elixir of greater defense"] = { 13478, 13000 }, ["nature protection potion"] = { 6057, 2000 }, ["philosopher's stone"] = { 9303, 8000 },
  ["thorium tube"] = { 16047, 16000 }, ["thorium widget"] = { 16042, 12000 },
}
for _, list in pairs(LS.CHOICES) do
  for _, c in ipairs(list) do if c.plan or c.price then SHEETS[c.name:lower()] = SHEETS[c.name:lower()] or { c.plan, c.price } end end
end
-- Alchemy.lua is shared with DS LevelSmith and says gold where the vendor asks silver: the price is shown from the list above instead
for _, s in ipairs(LS.PROFS.alchemy.route) do
  if s.formulaName then s.formulaName = s.formulaName:gsub(", %d+ gold %(", " (") end
end

local Recipes = LS.RouteRecipes
function LS.RouteRecipes(...)
  local out = Recipes(...)
  for _, e in ipairs(out) do
    local s = not e.known and e.get and SHEETS[e.key]
    if s then
      local ah = s[1] and LS.AuctionPrice(s[1])
      e.sheet, e.cost = s[1], ah and s[2] and min(ah, s[2]) or ah or s[2]
      e.auction = ah and (not s[2] or ah <= s[2]) or nil
    end
  end
  return out
end

-- Putting them in ---------------------------------------------------------------------------------------------------------
local base = {}                                               -- the guide's steps where Trainer.lua doesn't keep them
for prof in pairs(LS.CHOICES) do
  if not LS.TRAINERSWAPS[prof] then base[prof] = { unpack(LS.PROFS[prof].route) } end
end
local function Set(route, list) for i = 1, max(#route, #list) do route[i] = list[i] end end

local function Part(s, from, to, train)                       -- a piece of a step, with its share of the crafts
  local p = {}
  for k, v in pairs(s) do p[k] = v end
  p[1], p[2] = from, to
  p[4] = max(1, ceil(s[4] * (to - from) / (s[2] - s[1])))
  if not train then p.train = nil end
  return p
end
local function Choice(prof, spell) for _, c in ipairs(LS.CHOICES[prof]) do if c.spell == spell then return c end end end

local made = {}                                               -- the same steps again while nothing changed: other files remember them
local function With(prof, steps, swaps)
  for _, w in ipairs(swaps) do
    local out, c = {}, Choice(prof, w.spell)
    for _, s in ipairs(steps) do
      if not c or w.from >= s[2] or w.to <= s[1] then out[#out + 1] = s
      else
        local lo, hi = max(w.from, s[1]), min(w.to, s[2])
        if s[1] < lo then out[#out + 1] = Part(s, s[1], lo, true) end
        local n = { lo, hi, c.spell, LS.ChoiceCrafts(c, lo, hi), name = c.name, m = c.m, enchant = not c.out or nil, swapped = true,
                    train = s[1] == lo and s.train or nil,
                    formulaName = not c.trainer and (c.npc and "Buy its recipe from " .. c.npc or "Buy its recipe on the auction house") or nil }
        out[#out + 1] = n
        if hi < s[2] then out[#out + 1] = Part(s, hi, s[2]) end
      end
    end
    steps = out
  end
  return steps
end
for prof, list in pairs(LS.CHOICES) do
  for _, c in ipairs(list) do
    if c.out then LS.OUTPUT[c.spell] = LS.OUTPUT[c.spell] or { c.out, c.makes or 1 } end
    LS.RECIPEID[prof] = LS.RECIPEID[prof] or {}
    LS.RECIPEID[prof][c.name:lower()] = LS.RECIPEID[prof][c.name:lower()] or c.spell
  end
end

local First = LS.TrainerFirst
local on = {}                                                 -- [profession] = the steps in its route now
function LS.TrainerFirst(prof)
  local swaps = LS.CHOICES[prof] and LS.PDB(prof).swaps
  if not on[prof] and not swaps then return First(prof) end
  local route = LS.PROFS[prof].route
  local before = { unpack(route) }
  if base[prof] then Set(route, base[prof]) end
  First(prof)
  if swaps then
    local key = {}
    for _, s in ipairs(route) do key[#key + 1] = tostring(s) end
    for _, w in ipairs(swaps) do key[#key + 1] = w.from .. "-" .. w.to .. ":" .. w.spell end
    key = table.concat(key, ",")
    local m = made[prof]
    if not m or m.key ~= key then m = { key = key, steps = With(prof, { unpack(route) }, swaps) }; made[prof] = m end
    Set(route, m.steps)
  end
  on[prof] = swaps and true or nil
  if #before ~= #route then return true end
  for i, s in ipairs(route) do if before[i] ~= s then return true end end
  return false
end

-- Looking for them --------------------------------------------------------------------------------------------------------
-- A step that makes parts for a later one, or carries a side recipe or a tool, stays as it is
local function Free(s)
  if s.makes or s.makesName or s.once or s.also then return false end
  return true
end
-- The best choice inside a step from a skill on, at your prices
function LS.StepCheaper(s, skill)
  local best
  local function Try(at)
    local c = LS.CheaperRecipes(at)[1]
    if c and c.guide > 0 and c.saves >= max(500, c.guide * 0.1) and (not best or c.saves > best.saves) then best = c; c.at = at end
  end
  local lo = max(skill, s[1])
  Try(lo)
  for _, c in ipairs(LS.CHOICES[LS.prof] or {}) do if c.from > lo and c.from < s[2] then Try(c.from) end end
  return best
end

local LEAST = 5000                                            -- copper: a route isn't worth changing for less
function LS.CheaperRoute()
  if LS.P.gather or not LS.CHOICES[LS.prof] then return nil end
  local skill = LS.ReadSkill()
  if not skill then return nil end
  local out, had = { saves = 0, list = {} }, {}
  for _, s in ipairs(LS.route) do
    if skill < s[2] and Free(s) then
      local c = LS.StepCheaper(s, math.floor(skill))
      if c then
        out.list[#out.list + 1] = c
        out.saves = out.saves + c.saves + (had[c.spell] and c.recipe or 0)      -- its recipe is bought once
        had[c.spell] = true
      end
    end
  end
  return out.saves >= LEAST and out or nil
end
function LS.UseCheaper(yes)
  local pd = LS.PDB()
  if yes then
    local R = LS.CheaperRoute()
    if not R then return end
    pd.swaps = pd.swaps or {}
    for _, c in ipairs(R.list) do pd.swaps[#pd.swaps + 1] = { from = c.at, to = c.to, spell = c.spell } end
  else pd.swaps = nil end
  pd.pick = nil
  LS.TrainerFirst(LS.prof)
  LS.Refresh()
end
function LS.SwapWorth()
  local swaps = LS.PDB().swaps
  local skill = swaps and LS.ReadSkill()
  if not skill then return nil end
  local sum, any = 0, false
  local pd = LS.PDB()
  pd.swaps = nil
  LS.TrainerFirst(LS.prof)                                    -- against the guide's own steps
  local ok, err = pcall(function()
    for _, w in ipairs(swaps) do
      if skill < w.to then
        for _, c in ipairs(LS.CheaperRecipes(max(math.floor(skill), w.from))) do
          if c.spell == w.spell then sum, any = sum + c.saves, true end
        end
      end
    end
  end)
  pd.swaps = swaps
  LS.TrainerFirst(LS.prof)
  if not ok then error(err, 0) end
  return any and sum or nil
end

-- Saying so ---------------------------------------------------------------------------------------------------------------
-- Once per finding: after a visit to the auction house, or some time after you log in
function LS.CheaperNotice()
  if LS.DB().quiet or InCombatLockdown and InCombatLockdown() then return end      -- the Route page shows it anyway
  LS.Detect()
  local R = LS.CheaperRoute()
  if not R then return end
  local ids = {}
  for _, c in ipairs(R.list) do ids[#ids + 1] = c.spell end
  local key, pd, now = table.concat(ids, ","), LS.PDB(), time and time() or 0
  if pd.cheaperTold and pd.cheaperTold.key == key and now - (pd.cheaperTold.at or 0) < 7 * 86400 then return end
  pd.cheaperTold = { key = key, at = now }
  LS.Say(("%s: other recipes would save you about %s at today's prices. Open Route to switch."):format(LS.PROFNAME, LS.T.Money(R.saves)))
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "AUCTION_HOUSE_CLOSED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then for prof in pairs(LS.CHOICES) do LS.TrainerFirst(prof) end end
  C_Timer.After(e == "PLAYER_LOGIN" and 20 or 3, function() LS.CheaperNotice() end)
end)
