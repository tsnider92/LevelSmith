-- Alchemy 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever Alchemy guide, cross-checked with Wowhead's table, Icy Veins (1-225) and Method (trainers).
-- The guides disagree in two places and the data says how it handled each:
--   * the first recipe is "Elixir of Minor Force" (wow-professions, Wowhead) or "Minor Arcane Elixir" (Icy Veins, Method):
--     the step lists both names (tryNames) and the addon uses whichever your recipe book has.
--   * 195-225 can be Nature Protection Potion (cheap herbs, one recipe trip) or Elixir of Agility then Greater Mana Potion
--     (trainer recipes only, dearer herbs): the first is the route, the second is its alternative.
-- Spell id 0 = the addon finds the recipe by name in your open Alchemy window and remembers it.
-- Material counts are read live from the game once the recipe is found; "m" is only a fallback.
-- makes / makesN = what a craft produces (Fire Oil and Stonescale Oil make 2), so the shopping list doesn't count them twice.
-- also = a side recipe you craft during the same stretch.
local _, LS = ...

for id, name in pairs({
  [765] = "Silverleaf", [2447] = "Peacebloom", [3371] = "Empty Vial", [785] = "Mageroyal", [2449] = "Earthroot",
  [2450] = "Briarthorn", [3820] = "Stranglekelp", [6359] = "Firefin Snapper", [6371] = "Fire Oil",
  [3356] = "Kingsblood", [3372] = "Leaded Vial", [3357] = "Liferoot", [3575] = "Iron Bar", [9262] = "Black Vitriol",
  [8831] = "Purple Lotus", [4625] = "Firebloom", [8839] = "Blindweed", [3358] = "Khadgar's Whisker",
  [8925] = "Crystal Vial", [13422] = "Stonescale Eel", [13423] = "Stonescale Oil", [8838] = "Sungrass",
  [3821] = "Goldthorn",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 11, 0, 10, name = "Elixir of Minor Force", tryNames = { "Minor Arcane Elixir" }, m = { {765,1}, {3371,1} },
    note = "Empty Vials come from an alchemy or trade supplies vendor near your trainer. Guides call this first recipe Elixir of Minor Force or Minor Arcane Elixir: make whichever your book shows." },
  { 11, 56, 0, 45, name = "Elixir of Minor Defense", m = { {765,1}, {2447,1}, {3371,1} },
    alt = { 0, "Mageroyal cheaper than Silverleaf? From 25 you can make Minor Mana Potion instead (1 Mageroyal, 1 Peacebloom, 1 Empty Vial)." } },
  { 56, 66, 0, 10, name = "Minor Mana Potion", m = { {785,1}, {2447,1}, {3371,1} } },
  { 66, 90, 0, 27, name = "Elixir of Minor Fortitude", m = { {2449,2}, {2447,1}, {3371,1} },
    train = "Journeyman Alchemy (character level 10, 5 silver). Learn it BEFORE crafting past 75: you gain no skill points without it.",
    alt = { 0, "Fewer crafts with Rage Potion (24: 24 Sharp Claw, 24 Briarthorn, 24 Empty Vial). Its recipe is limited vendor stock (Hagrus in Orgrimmar, Ranik in Ratchet, Xandar Goodbeard in Loch Modan) or the auction house." } },
  { 90, 120, 0, 30, name = "Elixir of Wisdom", m = { {785,1}, {2450,2}, {3371,1} },
    note = "A skill-up on every craft from 90 to 120." },
  { 120, 130, 0, 10, name = "Lesser Mana Potion", m = { {785,1}, {3820,1}, {3371,1} } },
  { 130, 150, 0, 20, name = "Fire Oil", makes = 6371, makesN = 2, m = { {6359,2}, {3371,1} },
    note = "Keep every oil (a craft makes 2): Elixir of Fire Power uses 32 of them next. Lesser Mana Potion up to 145 also works, but this is cheaper." },
  { 150, 166, 0, 16, name = "Elixir of Fire Power", m = { {6371,2}, {3356,1}, {3372,1} },
    train = "Expert Alchemy (character level 20, 50 silver). Learn it BEFORE crafting past 150.",
    note = "Leaded Vials come from an alchemy supplies vendor in a capital city." },
  { 166, 195, 0, 35, name = "Mana Potion", m = { {3820,1}, {3356,1}, {3372,1} },
    note = "Expert trainers teach this recipe; Journeyman trainers do not." },
  { 195, 225, 0, 36, name = "Nature Protection Potion", m = { {3357,1}, {3820,1}, {3372,1} },
    formulaName = "Recipe: Nature Protection Potion, 20 gold (Alchemist Pestlezugg in Gadgetzan, Glyx Brewright in Booty Bay, Logannas in Feathermoon Stronghold or Bronk at Camp Mojache). Below character level 35 buy it from Glyx Brewright.",
    alt = { 0, "No recipe trip? Make Elixir of Agility from 185 to 205 (1 Goldthorn, 1 Stranglekelp, 1 Leaded Vial), then Greater Mana Potion to 225 (1 Goldthorn, 1 Khadgar's Whisker, 1 Leaded Vial). Both are trainer recipes." } },
  { 225, 235, 0, 21, name = "Nature Protection Potion", m = { {3357,1}, {3820,1}, {3372,1} },
    train = "Artisan Alchemy (level 35, skill 200, 5 gold). Learn it BEFORE crafting past 225. Shurome in Felwood trains from skill 200; the other Artisan trainers want 225.",
    formulaName = "Recipe: Philosopher's Stone, 80 gold (Alchemist Pestlezugg, Gadgetzan)",
    also = { { name = "Philosopher's Stone", crafts = 1, m = { {3575,4}, {9262,1}, {8831,4}, {4625,4} } } },
    note = "Keep the Philosopher's Stone: every transmute needs it. Pestlezugg also sells Transmute: Arcanite (5 gold), worth buying now: from 275 it turns Thorium and Arcane Crystal into Arcanite Bars, which usually sell for more than their materials (47-hour cooldown).",
    alt = { 0, "Instead of potions to 240: Transmute Iron to Gold or Mithril to Truesilver (recipes from Pestlezugg, 1 hour shared cooldown, about 14 hours of play). Make whichever sells for more." } },
  { 235, 250, 0, 15, name = "Elixir of Greater Intellect", m = { {8839,1}, {3358,1}, {8925,1} },
    note = "Artisan trainers only: Expert trainers do not teach it. Crystal Vials come from an alchemy supplies vendor." },
  { 250, 260, 0, 47, name = "Stonescale Oil", makes = 13423, makesN = 2, m = { {13422,1}, {3372,1} },
    note = "Keep all of it: a craft makes 2 and the Elixirs of Greater Defense at 265 use 88.",
    alt = { 0, "Skip it: make about 21 more Elixirs of Greater Intellect up to 265, then Superior Mana Potion from 265 to 300." } },
  { 260, 265, 0, 10, name = "Elixir of Greater Intellect", m = { {8839,1}, {3358,1}, {8925,1} } },
  { 265, 300, 0, 44, name = "Elixir of Greater Defense", tryNames = { "Elixir of Superior Defense" },
    m = { {13423,2}, {8838,1}, {8925,1} },
    formulaName = "Recipe: Elixir of Superior Defense (Kor'geld in Orgrimmar or Soolie Berryfizz in Ironforge); it teaches Elixir of Greater Defense",
    alt = { 0, "No Stonescale Oil? Make 55 Superior Mana Potion (110 Sungrass, 110 Blindweed, 55 Crystal Vial). Recipe: Superior Mana Potion from Algernon in Undercity or Ulthir in Darnassus." },
    note = "Turns yellow around 280, so make a few extra if you do not reach 300." },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 35 },
}

-- map = uiMapID, x/y = percent. Coordinates are the /mappin and /way points in the Icy Veins and Method Forever guides.
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Lilyssia Nightbreeze", zone = "Stormwind City", map = 1453, x = 55.7, y = 86.1 },
    { side = "alliance", name = "Tally Berryfizz", zone = "Ironforge", map = 1455, x = 67.2, y = 54.2 },
    { side = "alliance", name = "Sylvanna Forestmoon", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 56.4, y = 24.2 },
    { side = "horde", name = "Yelmak", zone = "Orgrimmar", map = 1454, x = 56.8, y = 33.0 },
    { side = "horde", name = "Doctor Marsh", zone = "Undercity, The Apothecarium", map = 1458, x = 50.9, y = 74.6 },
    { side = "horde", name = "Bena Winterhoof", zone = "Thunder Bluff", map = 1456, x = 46.6, y = 33.2 },
    { side = "both", name = "Jaxin Chong", zone = "Stranglethorn Vale, Booty Bay", map = 1434, x = 28.0, y = 78.0,
      note = "Neutral trainer in Booty Bay." },
  },
  Expert = {
    { side = "alliance", name = "Ainethil", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 54.9, y = 24.0 },
    { side = "alliance", name = "Linzy Blackbolt", zone = "Alterac Mountains, Dalaran", map = 1416, x = 18.6, y = 62.4,
      note = "Patricia Egan, also in Dalaran, teaches the same ranks." },
    { side = "horde", name = "Doctor Herbert Halsey", zone = "Undercity, The Apothecarium", map = 1458, x = 47.8, y = 73.3 },
    { side = "both", name = "Master Mycologist Shurome", zone = "Felwood, Emerald Sanctuary", map = 1448, x = 51.4, y = 82.0,
      note = "A long trip, but he teaches both factions." },
  },
  Artisan = {
    { side = "alliance", name = "Kylanna Windwhisper", zone = "Feralas, Feathermoon Stronghold", map = 1444, x = 32.6, y = 43.8 },
    { side = "horde", name = "Rogvar", zone = "Swamp of Sorrows, Stonard", map = 1435, x = 48.5, y = 55.8 },
    { side = "both", name = "Master Mycologist Shurome", zone = "Felwood, Emerald Sanctuary", map = 1448, x = 51.4, y = 82.0,
      note = "Trains from skill 200; other Artisan trainers may make you wait until 225." },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.alchemy = { key = "alchemy", name = "Alchemy", id = 171, skillLine = 171, match = "Alchemy",
                     total = 300, route = route, training = training, trainers = trainers,
                     accent = { 0.38, 0.80, 0.52 }, icon = "Interface\\Icons\\Trade_Alchemy" }
