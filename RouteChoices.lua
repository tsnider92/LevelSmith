-- Cheaper recipes than the route's, compared at your own prices (desktop edition only: DS LevelSmith doesn't load this file).
-- Each one won on most days in most auction houses when the routes were run against 48 days of WoW Forever prices, but not on all of
-- them, so none is in the route itself. The craft card names one only while it is cheaper for you right now.
--   A recipe's cost here = the materials you still have to buy + the recipe if you don't know it - what a vendor pays for the results.
-- Counting the results matters: two recipes can take the same gold in materials and give very different amounts back.
-- LS.CheaperRecipes(skill) is the list for the open profession, cheapest first.
local _, LS = ...

--   from, to      the skills it is worth comparing over (yellow, grey: where it changes colour)
--   out, sell     what one craft makes and what a vendor pays for it, until the game itself has told us
--   plan          the item that teaches it; price = what a vendor (npc) wants for it, otherwise it's an auction house buy
LS.CHOICES = {
  blacksmithing = {
    { from = 235, to = 260, spell = 10005, name = "Dazzling Mithril Rapier", yellow = 240, grey = 265, out = 7944, sell = 14671, plan = 7993,
      m = { {1206,2}, {1705,2}, {3860,14}, {4338,2}, {7909,1}, {7966,1} } },
    { from = 270, to = 290, spell = 23632, name = "Girdle of the Dawn", yellow = 285, grey = 305, out = 19051, sell = 9365, plan = 19203,
      price = 22000, npc = "Quartermaster Miranda Breechlock, Eastern Plaguelands", m = { {6037,6}, {12359,8}, {12811,1} } },
    { from = 275, to = 300, spell = 16662, name = "Thorium Leggings", yellow = 295, grey = 315, out = 12414, sell = 17376, plan = 12704,
      m = { {11186,4}, {12359,26} } },
  },
  engineering = {
    { from = 286, to = 300, spell = 19800, name = "Thorium Shells", yellow = 305, grey = 325, out = 15997, makes = 200, sell = 10, plan = 16051,
      m = { {12359,2}, {15992,1} } },
  },
  leatherworking = {
    { from = 143, to = 175, spell = 4096, name = "Raptor Hide Harness", yellow = 160, grey = 180, out = 4455, sell = 3096, plan = 13287,
      price = 2500, npc = "Tunkk, Arathi Highlands", side = "Horde", m = { {2321,2}, {4234,4}, {4461,6} } },
    { from = 235, to = 265, spell = 1255048, name = "Blue Suede Shoes", yellow = 255, grey = 275, out = 252467, sell = 0, plan = 252859,
      m = { {6260,1}, {8170,8}, {14341,1} } },
    { from = 240, to = 260, spell = 19051, name = "Heavy Scorpid Vest", yellow = 260, grey = 280, out = 15076, sell = 16604, plan = 15727,
      m = { {8170,6}, {14341,1}, {15408,6} } },
    { from = 250, to = 280, spell = 19066, name = "Frostsaber Boots", yellow = 270, grey = 290, out = 15071, sell = 11443, plan = 15740,
      price = 16000, npc = "Qia, Everlook, Winterspring", m = { {8170,4}, {14341,1}, {15422,6} } },
    { from = 250, to = 270, spell = 19063, name = "Chimeric Boots", yellow = 270, grey = 290, out = 15073, sell = 11530, plan = 15737,
      m = { {8170,4}, {14341,1}, {15423,8} } },
    { from = 260, to = 290, spell = 19074, name = "Frostsaber Leggings", yellow = 280, grey = 300, out = 15069, sell = 17012, plan = 15747,
      m = { {8170,6}, {14341,1}, {15422,8} } },
    { from = 265, to = 290, spell = 19081, name = "Chimeric Vest", yellow = 285, grey = 305, out = 15075, sell = 18449, plan = 15755,
      m = { {8170,10}, {14341,1}, {15423,10} } },
  },
  tailoring = {
    { from = 240, to = 260, spell = 18420, name = "Brightcloth Cloak", yellow = 245, grey = 275, out = 14103, sell = 9716, plan = 14484,
      m = { {3577,2}, {14048,4}, {14341,1} } },
    { from = 260, to = 290, spell = 18446, name = "Wizardweave Robe", yellow = 270, grey = 300, out = 14128, sell = 16093, plan = 14500,
      m = { {11176,2}, {14048,8}, {14341,1} } },
    { from = 280, to = 300, spell = 18450, name = "Wizardweave Turban", yellow = 275, grey = 305, out = 14130, sell = 12768, plan = 14505,
      m = { {7910,1}, {11176,4}, {14048,6}, {14341,1} } },
  },
}

-- Bolts aren't always on the auction house and most tailors make them: priced as the cheaper of the two
local CLOTH = { [14048] = { 14047, 5 } }
local function Each(id)
  local p, c = LS.Price(id), CLOTH[id]
  local raw = c and LS.Price(c[1])
  raw = raw and raw * c[2]
  return p and raw and math.min(p, raw) or p or raw
end

-- What n crafts still cost to buy for, after your bags. nil when a price is missing.
local function Buy(mats, n)
  local sum = 0
  for _, m in ipairs(mats) do
    local left, c = m[2] * n - LS.Have(m[1]), CLOTH[m[1]]
    if left > 0 and c then left = left - math.floor(LS.Have(c[1]) / c[2]) end
    if left > 0 then
      local p = Each(m[1])
      if not p then return nil end
      sum = sum + p * left
    end
  end
  return sum
end

-- Crafts from one skill to another: a sure point until yellow, then a falling chance that reaches nothing at grey (the usual rule; WoW
-- Forever's own odds aren't published), and a few to spare like the route's own counts
local function Crafts(c, from, to)
  local n = 0
  for skill = from, to - 1 do n = n + (skill < c.yellow and 1 or (c.grey - c.yellow) / (c.grey - skill)) end
  return math.ceil(n * 1.05)
end

local function Known(c)
  local TS = C_TradeSkillUI
  if not (TS and TS.GetRecipeInfo) then return false end
  local ok, ri = pcall(TS.GetRecipeInfo, LS.ResolveSpell({ name = c.name }) or c.spell)
  return ok and type(ri) == "table" and ri.learned == true
end

-- Every choice that fits this skill and can be priced, cheapest first, beside the guide's recipe over the same skill points:
-- { name, spell, crafts, cost, guide = the guide's cost, saves, known, npc, recipe = its price }
function LS.CheaperRecipes(skill)
  local list = {}
  local step
  for _, s in ipairs(not LS.P.gather and LS.route or {}) do if skill < s[2] then step = s break end end
  local choices = LS.CHOICES[LS.prof or ""]
  if not (step and choices) or skill < step[1] then return list end
  local made = LS.OUTPUT[LS.ResolveSpell(step) or 0]
  if not made and step.name then made = LS.OUTPUT[(LS.RECIPEID[LS.prof] or {})[step.name:lower()] or 0] end
  local back = made and LS.SellPrice(made[1])
  if not back then return list end
  local side = UnitFactionGroup and UnitFactionGroup("player")
  for _, c in ipairs(choices) do
    if skill >= c.from and skill < c.to and (not c.side or c.side == side) then
      local to = math.min(c.to, step[2])
      local n, crafts = math.ceil(step[4] * (to - skill) / (step[2] - step[1])), Crafts(c, skill, to)
      local guide, cost, known = Buy(step.m, n), Buy(c.m, crafts), Known(c)
      local recipe = known and 0 or c.price or LS.AuctionPrice(c.plan)
      if guide and cost and recipe then
        guide = guide - back * made[2] * n
        cost = cost + recipe - (LS.SellPrice(c.out) or c.sell) * (c.makes or 1) * crafts
        list[#list + 1] = { name = c.name, spell = c.spell, crafts = crafts, to = to, cost = cost, guide = guide, saves = guide - cost,
                            known = known, npc = c.npc, recipe = recipe }
      end
    end
  end
  table.sort(list, function(a, b) if a.saves ~= b.saves then return a.saves > b.saves end return a.name < b.name end)
  return list
end

-- The craft card's Cheaper line. State.lua writes one from materials alone; where a choice fits, this one replaces it.
local function Compared(skill)
  for _, c in ipairs(LS.CHOICES[LS.prof or ""] or {}) do if skill >= c.from and skill < c.to then return true end end
end
local GetState = LS.GetState
function LS.GetState()
  local st = GetState()
  local s = st and st.step
  local skill = s and st.skill and math.floor(st.skill)
  if not skill or not Compared(skill) then return st end
  s.cheaper, s.cheaperSave, s.cheaperName, s.cheaperKnown = nil, nil, nil, nil
  if s.picked or s.smart or s.grey then return st end
  local c = LS.CheaperRecipes(skill)[1]
  if c and c.guide > 0 and c.saves >= math.max(500, c.guide * 0.1) then       -- nothing to save when the guide's recipe already pays for itself
    local M = LS.T.Money
    s.cheaper = c.name .. ": about " .. M(math.max(0, c.cost)) .. " for " .. c.crafts .. " crafts instead of " .. M(math.max(0, c.guide))
      .. ", counting its recipe and what vendors pay."
      .. (c.known and " You know it: pick it in More." or c.npc and (" Recipe: " .. c.npc .. ".") or " Buy its recipe on the auction house.")
    s.cheaperSave, s.cheaperName, s.cheaperKnown = c.saves, c.name, c.known
  end
  return st
end

-- Blue Suede Shoes take slightly cheaper materials but vendors pay nothing for them, so they cost more in the end
for _, s in ipairs(LS.PROFS.leatherworking.route) do
  if s.alt then s.alt[2] = s.alt[2]:gsub(" Saves about 13 gold%.", " Vendors pay nothing for them, so they usually cost more in the end.") end
end
