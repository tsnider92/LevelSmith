-- Enchanting's route on desktop (DS LevelSmith doesn't load this file and keeps Route.lua's own steps).
-- Measured on 2026-12-31 against 22 days of prices in all 16 US and EU auction houses: about 14% fewer materials and a third of the gold for
-- the same number of crafts, cheaper in every one of them, and no trip for a recipe. What makes the difference:
--   * wands from 21 to 130: trainer recipes that a vendor buys back, crafted in one go
--   * Bracer - Lesser Stamina from 130 takes 1 Soul Dust where Boots - Minor Stamina takes 4 Strange Dust, and lasts past the first oil
--   * Cloak - Greater Defense gives a sure point from 205 to 225, so the second oil isn't needed either
--   * from 273 Bracer - Greater Stamina takes half the Dream Dust of Shield - Greater Stamina. Its formula, Lesser Mana Oil's and Boots -
--     Greater Stamina's are on the auction houses, so nobody has to go to Silithus
--   * the last point no longer asks for a Runed Arcanite Rod, whose materials cost around 100 gold
-- Materials and colours: the game's own data (tools/gamedata.json, checked by tests/test_choices.py). Crafts: a sure point until yellow, then
-- a falling chance that reaches nothing at grey, and a few to spare.
local _, LS = ...

for id, name in pairs({ [4470] = "Simple Wood", [11178] = "Large Radiant Shard", [8153] = "Wildvine" }) do LS.ITEM[id] = LS.ITEM[id] or name end

local route = LS.PROFS.enchanting.route
local old = {}
for _, s in ipairs(route) do old[s[1]] = s end
local journeyman, expert, artisan = old[70].train, old[150].train, old[225].train
local golden = {}
for k, v in pairs(old[150]) do golden[k] = v end
golden.note = nil                                                             -- it asked for the formulas of the two oils

local LESSER, GREATER = { {4470,1}, {10938,1} }, { {4470,1}, {10938,2} }
local new = {
  old[1], old[2],
  { 21, 70, 14293, 49, name = "Lesser Magic Wand", m = LESSER,
    note = "Your trainer teaches it. Craft them all in one go, and sell them to a vendor when your bags are full.",
    alt = { 7420, "Chest - Inferior Stamina uses Strange Dust. Buy whichever is cheaper." } },
  { 70, 78, 14293, 9, name = "Lesser Magic Wand", m = LESSER, train = journeyman },
  { 78, 109, 14807, 31, name = "Greater Magic Wand", m = GREATER, note = "A skill-up on every craft.",
    alt = { 7426, "Chest - Minor Absorption uses Lesser Magic Essence. Buy whichever is cheaper." } },
  old[109],
  { 110, 130, 14807, 29, name = "Greater Magic Wand", m = GREATER, note = "Yellow the whole way, so a few crafts may give no point." },
  { 130, 150, 13501, 20, name = "Enchant Bracer - Lesser Stamina", m = { {11083,1} }, enchant = true, note = "A skill-up on every craft." },
  golden,
  { 151, 160, 13501, 10, name = "Enchant Bracer - Lesser Stamina", m = { {11083,1} }, enchant = true },
  { 160, 186, 13637, 28, name = "Enchant Boots - Lesser Agility", m = { {11083,1} }, enchant = true,
    note = "Boots - Lesser Agility is taught by Expert trainers only." },
  { 186, 200, 13661, 14, name = "Enchant Bracer - Strength", m = { {11137,1} }, enchant = true, note = "A skill-up on every craft." },
  old[200],
  { 201, 205, 13661, 5, name = "Enchant Bracer - Strength", m = { {11137,1} }, enchant = true },
  { 205, 225, 13746, 20, name = "Enchant Cloak - Greater Defense", m = { {11137,1} }, enchant = true, note = "A skill-up on every craft." },
  { 225, 250, 13815, 34, name = "Enchant Gloves - Agility", m = { {11137,1} }, enchant = true, train = artisan, note = "Yellow from 230." },
  { 250, 273, 25127, 32, name = "Lesser Mana Oil", m = { {11176,1}, {8831,1}, {8925,1} },
    formulaName = "Formula: Lesser Mana Oil (auction house, or Kania in Silithus)",
    alt = { 13945, "No Purple Lotus or no formula for sale? Start Bracer - Greater Stamina here: it only takes Dream Dust." },
    note = "Crystal Vial comes from Mishta or an Alchemy supply vendor." },
  { 273, 285, 13945, 20, name = "Enchant Bracer - Greater Stamina", m = { {11176,3} }, enchant = true,
    formulaName = "Formula: Enchant Bracer - Greater Stamina (auction house)",
    alt = { 25128, "Illusion Dust cheaper than Dream Dust? Wizard Oil takes 3 each, and its formula is on the auction house too." } },
  { 285, 300, 20020, 24, name = "Enchant Boots - Greater Stamina", m = { {11176,6} }, enchant = true,
    formulaName = "Formula: Enchant Boots - Greater Stamina (auction house)",
    alt = { 20017, "Shield - Greater Stamina takes the same materials and a few crafts less. Its formula is sold by Mythrin'dir in Darnassus and Daniel Bartlett in Undercity." },
    note = "Runed Arcanite Rod can wait until a recipe needs it: its materials cost far more than these last points." },
}
for i = 1, math.max(#new, #route) do route[i] = new[i] end                    -- the same table: everything that reads the route sees it

for _, s in ipairs(new) do
  if s.name and s[3] > 0 then LS.RECIPEID.enchanting[s.name:lower()] = s[3] end
end
LS.OUTPUT[14293], LS.OUTPUT[14807] = { 11287, 1 }, { 11288, 1 }
LS.ALTS.enchanting = nil                                                      -- RouteChoices.lua compares this route's alternatives
