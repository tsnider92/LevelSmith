-- Stay near (desktop edition only): the route learns from trainers and only sends you to a vendor for a recipe when nothing else works.
-- The route files hold the route with the fewest crafts, which buys some recipes from far-off vendors. Where trainer recipes cover the same
-- skill points, those take their place here. Your choice in Settings, or a vendor recipe you already know, brings the route's own step back.
--   LS.TrainerFirst(prof)      brings a profession's route up to date; true when it changed
-- Skill numbers, materials and what a craft makes: the game's own data (tools/gamedata.json, checked by tests/desktop/test_trainer.py).
-- Which recipes trainers teach: https://talentsforever.com/professions (CC BY 4.0). Crafts: a sure point until yellow, then a falling chance.
local _, LS = ...

for id, name in pairs({ [769] = "Chunk of Boar Meat", [2677] = "Boar Ribs", [5503] = "Clam Meat", [12205] = "White Spider Meat",
                        [12208] = "Tender Wolf Meat", [3821] = "Goldthorn", [3358] = "Khadgar's Whisker", [11174] = "Lesser Nether Essence" }) do
  LS.ITEM[id] = LS.ITEM[id] or name
end

local BOAR = { 2540, name = "Roasted Boar Meat", m = { {769,1} }, out = 2681 }
local CLAMS = { 6499, name = "Boiled Clams", m = { {5503,1}, {159,1} }, out = 5525 }
local RIBS = { 2546, name = "Dry Pork Ribs", m = { {2677,1}, {2678,1} }, out = 2687 }
local DEVILED = { 6500, name = "Goblin Deviled Clams", m = { {5504,1}, {2692,1} }, out = 5527 }
local SPIDER = { 21175, name = "Spider Sausage", m = { {12205,2} }, out = 17222 }
local WOLF = { 22480, name = "Tender Wolf Steak", m = { {12208,1}, {3713,1} }, out = 18045 }
local AGILITY = { 11449, name = "Elixir of Agility", m = { {3820,1}, {3821,1}, {3372,1} }, out = 8949 }
local MANA = { 11448, name = "Greater Mana Potion", m = { {3821,1}, {3358,1}, {3372,1} }, out = 6149 }
local STRENGTH = { 13939, name = "Enchant Bracer - Greater Strength", m = { {11176,1}, {11174,2} } }
local STAMINA = { 20017, name = "Enchant Shield - Greater Stamina", m = { {11176,6} } }

local MORE = "Vendor recipes in Settings brings it back."
-- by profession: the part of the route it replaces, and the steps { from, to, crafts, recipe, more fields }; "train" and "once" come from the
-- route's own step with the same start
local SWAPS = {
  cooking = {
    { 1, 50, { 1, 50, 53, BOAR, note = "You know this from the start, like Charred Wolf Meat and Herb Baked Egg: cook whichever meat your zone drops. In WoW Forever the campfire is an item: Cooking teaches Basic Campfire Kit, made from Simple Wood with Flint and Tinder in your bags (trade supplies vendors sell both). Place a kit to cook." } },
    { 50, 100, { 50, 90, 42, CLAMS, note = "Clams drop from coastal mobs. Dry Pork Ribs from 80 work as well.", train = true },
               { 90, 100, 11, RIBS } },
    { 100, 150, { 100, 125, 27, RIBS, alt = "Or Crab Cake from 75 to 115 (1 Crawler Meat, 1 Mild Spices). Your trainer teaches both." },
                { 125, 150, 27, DEVILED, train = 100 } },
    { 175, 225, { 175, 200, 72, DEVILED, alt = "Fewer crafts with Roast Raptor (55), but its recipe is a trip to a vendor. " .. MORE,
                  note = "Many crafts give no point here. Spider Sausage takes over at 200." },
                { 200, 225, 27, SPIDER, note = "A skill-up on every craft." } },
    { 225, 300, { 225, 285, 71, WOLF, train = true, once = true,
                  formulaName = "Recipe: Tender Wolf Steak (Dirge Quikcleave in the Gadgetzan inn, Tanaris)",
                  note = "The Artisan quest takes you to Dirge Quikcleave anyway, so buy the recipe there. Buy the Giant Eggs and Zesty Clam Meat on the auction house. Alterac Swiss: Ben Trias in Stormwind, Dwane Wertle in Dustwallow Marsh or Innkeeper Abeqwa at Freewind Post." },
                { 285, 300, 56, WOLF, note = "Green by now, so many crafts give no point, but there is no recipe to buy." } },
  },
  alchemy = {
    { 195, 225, { 195, 205, 11, AGILITY },
                { 205, 225, 22, MANA, alt = "Vendors in Gadgetzan and Booty Bay sell Nature Protection Potion (20 gold), which takes cheaper herbs. " .. MORE } },
    { 225, 235, { 225, 235, 14, MANA, train = true,
                  note = "Philosopher's Stone (80 gold, Alchemist Pestlezugg in Gadgetzan) is only needed for transmutes, so there's no trip for it here." } },
  },
  enchanting = {
    { 250, 275, { 250, 275, 30, STRENGTH, note = "Annora teaches it, so learn it when you train Artisan.",
                  alt = "Cheaper with Lesser Mana Oil, but its recipe is a trip to Silithus. " .. MORE } },
    { 275, 295, { 275, 295, 23, STAMINA, formulaName = "Formula: Enchant Shield - Greater Stamina (vendor in Undercity or Darnassus, bind on pickup)",
                  note = "Needs a shield in your bags to enchant.",
                  alt = "Illusion Dust cheaper than Dream Dust? Wizard Oil takes 3 each, but its recipe is a trip to Silithus. " .. MORE } },
  },
}
-- No trainer recipe gets you through these: say so, so the trip makes sense
local NEEDED = " No trainer recipe covers these skill points, so this one is worth the trip."
for prof, from in pairs({ engineering = { [286] = true }, leatherworking = { [235] = true, [265] = true }, tailoring = { [240] = true, [250] = true } }) do
  for _, s in ipairs(LS.PROFS[prof].route) do
    if from[s[1]] and s.formulaName then s.formulaName = s.formulaName:gsub("%.$", "") .. "." .. NEEDED end
  end
end

local own = {}                                                -- the route files' steps, by profession
for prof, list in pairs(SWAPS) do
  own[prof] = {}
  for i, s in ipairs(LS.PROFS[prof].route) do own[prof][i] = s end
  for _, w in ipairs(list) do
    w.old = {}
    for _, s in ipairs(own[prof]) do if s[1] >= w[1] and s[2] <= w[2] then w.old[#w.old + 1] = s end end
    w.new = {}
    for i = 3, #w do
      local n = w[i]
      local r = n[4]
      local s = { n[1], n[2], r[1], n[3], name = r.name, m = r.m, note = n.note, alt = n.alt and { 0, n.alt }, formulaName = n.formulaName }
      for _, o in ipairs(w.old) do
        if o[1] == (tonumber(n.train) or n[1]) then s.train = n.train and o.train or nil; s.once = n.once and o.once or nil end
      end
      LS.RECIPEID[prof] = LS.RECIPEID[prof] or {}
      LS.RECIPEID[prof][r.name:lower()] = r[1]
      if r.out then LS.OUTPUT[r[1]] = LS.OUTPUT[r[1]] or { r.out, 1 } end
      w.new[#w.new + 1] = s
    end
  end
end
LS.TRAINERSWAPS = SWAPS

local function Knows(prof, s)
  if prof == LS.prof then return LS.Knows(s) end
  return (LS.PDB(prof).known or {})[LS.StepKey(s)]
end
function LS.TrainerFirst(prof)
  local list, route = SWAPS[prof], (LS.PROFS[prof] or {}).route
  if not list then return false end
  local out = {}
  for _, s in ipairs(own[prof]) do
    local swap
    for _, w in ipairs(list) do if s[1] >= w[1] and s[2] <= w[2] then swap = w end end
    if not swap or LS.DB().vendorRecipes or Knows(prof, swap.old[1]) then out[#out + 1] = s
    elseif s == swap.old[1] then for _, n in ipairs(swap.new) do out[#out + 1] = n end end
  end
  local same = #out == #route
  for i, s in ipairs(out) do same = same and route[i] == s end
  if same then return false end
  for i = 1, math.max(#out, #route) do route[i] = out[i] end      -- the same table: everything that reads the route sees it
  return true
end

local GetState = LS.GetState
function LS.GetState()
  LS.Detect()
  LS.TrainerFirst(LS.prof)
  return GetState()
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() for prof in pairs(SWAPS) do LS.TrainerFirst(prof) end end)
