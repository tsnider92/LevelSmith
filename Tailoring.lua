-- Tailoring 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever Tailoring guide (cross-checked against Method, which differs in places:
-- Method uses Heavy Linen Gloves at 45-55, Gray Woolen Shirt, Black Mageweave Gloves 190-215 and Runecloth Headband 250-280).
-- Spell id 0 = the addon finds the recipe by name in your open Tailoring window and remembers it.
-- Material counts are read live from the game once the recipe is found; "m" is only a fallback.
-- makes = the item a craft produces, so the shopping list doesn't count bolts you make yourself twice.
-- craftExtra = later steps may use more of this item than the skill-up crafts make, so the shopping list turns the
-- shortfall into the raw cloth to craft it (instead of listing bolts to buy).
local _, LS = ...

for id, name in pairs({
  [2589] = "Linen Cloth", [2996] = "Bolt of Linen Cloth", [2320] = "Coarse Thread",
  [2592] = "Wool Cloth", [2997] = "Bolt of Woolen Cloth", [2321] = "Fine Thread",
  [4306] = "Silk Cloth", [4305] = "Bolt of Silk Cloth", [6260] = "Blue Dye", [4234] = "Heavy Leather",
  [4338] = "Mageweave Cloth", [4339] = "Bolt of Mageweave", [2604] = "Red Dye", [4291] = "Silken Thread",
  [8343] = "Heavy Silken Thread", [14047] = "Runecloth", [14048] = "Bolt of Runecloth",
  [14341] = "Rune Thread", [8170] = "Rugged Leather", [14227] = "Ironweb Spider Silk",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 30, 0, 30, name = "Bolt of Linen Cloth", craftExtra = true, makes = 2996, m = { {2589,2} },
    note = "Keep every bolt, the next step uses them. Buy about 28 Coarse Thread from the tailoring supply vendor near your trainer." },
  { 30, 55, 0, 28, name = "Linen Belt", m = { {2996,1}, {2320,1} } },
  { 55, 80, 0, 37, name = "Bolt of Woolen Cloth", craftExtra = true, makes = 2997, m = { {2592,3} },
    train = "Journeyman Tailoring (character level 10, 5 silver). Learn it BEFORE crafting past 75: you gain no skill points without it.",
    note = "Keep the bolts. Buy about 82 Fine Thread and 10 Blue Dye for the steps ahead." },
  { 80, 95, 0, 22, name = "Woolen Cape", m = { {2997,1}, {2321,1} } },
  { 95, 100, 0, 5, name = "Double-stitched Woolen Shoulders", m = { {2997,3}, {2321,2} } },
  { 100, 120, 0, 55, name = "Bolt of Silk Cloth", craftExtra = true, makes = 4305, m = { {4306,4} },
    note = "Keep the bolts. About 200 are needed through skill 185, so making extras now is fine." },
  { 120, 125, 0, 5, name = "Azure Silk Hood", m = { {4305,2}, {6260,2}, {2321,1} } },
  { 125, 140, 0, 15, name = "Small Silk Pack", m = { {4305,3}, {4234,2}, {2321,3} } },
  { 140, 150, 0, 23, name = "Bolt of Mageweave", craftExtra = true, makes = 4339, m = { {4338,5} },
    train = "Expert Tailoring (character level 20, skill 125, 50 silver). Learn it BEFORE crafting past 150.",
    note = "Keep the bolts, about 59 are needed through skill 205. Buy about 74 Red Dye and 98 Silken Thread soon." },
  { 150, 171, 0, 21, name = "Crimson Silk Vest", m = { {4305,4}, {2604,2}, {2321,2} } },
  { 171, 185, 0, 16, name = "Crimson Silk Pantaloons", m = { {4305,4}, {2604,2}, {4291,2} } },
  { 185, 200, 0, 22, name = "Black Mageweave Leggings", m = { {4339,2}, {4291,3} },
    note = "Stays yellow the whole way, so make a few extra if you won't reach 200." },
  { 200, 205, 0, 5, name = "Black Mageweave Shoulders", m = { {4339,3}, {8343,2} },
    train = "Artisan Tailoring (character level 35, skill 200, 5 gold). Learn it BEFORE crafting past 225.",
    note = "Only Artisan trainers teach this recipe. Buy about 142 Rune Thread beforehand: Alliance can't buy it in Theramore." },
  { 205, 215, 0, 23, name = "Bolt of Runecloth", craftExtra = true, makes = 14048, m = { {14047,5} },
    note = "Keep the bolts, about 341 are needed through skill 280." },
  { 215, 225, 0, 10, name = "Runecloth Belt", m = { {14048,3}, {14341,1} },
    alt = { 0, "Want bags, or is Runecloth expensive? Make 17 Red Mageweave Bag instead (85 Bolt of Mageweave, 34 Red Dye, 34 Heavy Silken Thread). They stay yellow the whole way." },
    note = "A skill-up on every craft up to 225." },
  { 225, 240, 0, 24, name = "Runecloth Belt", m = { {14048,3}, {14341,1} },
    note = "Money-maker: at 230 learn Mooncloth from Qia in Everlook, Winterspring (bind on pickup). It's made at a Moonwell and has a 4-day cooldown, so start it early and keep it running." },
  { 240, 250, 0, 11, name = "Runecloth Gloves", m = { {14048,4}, {8170,4}, {14341,1} },
    formulaName = "Pattern: Runecloth Gloves (Qia in Everlook, Winterspring, bind on pickup)",
    alt = { 0, "Or 11 Brightcloth Cloak (44 Runecloth bolts, 22 Gold Bar, 11 Rune Thread) if you have that pattern." } },
  { 250, 280, 0, 39, name = "Runecloth Cuffs", m = { {14048,5}, {14227,1}, {14341,1} },
    formulaName = "Pattern: Runecloth Cuffs (quest Threading a Solution from Kal'tinzan, or Pexmit, both Mount Hyjal, bind on pickup)",
    alt = { 0, "No Cuffs pattern? Buy Pattern: Runecloth Shoulders: 19 Runecloth Gloves to 260, then 21 Runecloth Shoulders to 280. It costs more." },
    note = "Needs 1 Ironweb Spider Silk per craft." },
  { 280, 300, 0, 49, name = "Runecloth Shoulders", m = { {14048,7}, {8170,4}, {14227,2}, {14341,1} },
    formulaName = "Pattern: Runecloth Shoulders (world drop or auction house)",
    alt = { 0, "Or 58 Wizardweave Turban: 348 Runecloth bolts, 232 Dream Dust, 58 Star Ruby, 58 Rune Thread (rare pattern)." },
    note = "Needs 2 Ironweb Spider Silk per craft. The Cenarion Circle patterns from Mishta in Silithus (Friendly, then Honored) also reach 300, but they need a Loom, and only a 300 tailor can place one." },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 35 },
}

-- map = uiMapID, x/y = percent. Sources: wow-professions (who teaches which rank) and Method (coordinates).
-- If an NPC doesn't offer the rank, try the other trainer in the same city.
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Sellandus", zone = "Stormwind City, Mage Quarter", map = 1453, x = 42.0, y = 76.2 },
    { side = "alliance", name = "Jormund Stonebrow", zone = "Ironforge", map = 1455, x = 43.6, y = 28.2 },
    { side = "alliance", name = "Me'lynn", zone = "Darnassus", map = 1457, x = 62.6, y = 22.6 },
    { side = "horde", name = "Magar", zone = "Orgrimmar, The Drag", map = 1454, x = 63.4, y = 50.0 },
    { side = "horde", name = "Rhiannon Davis", zone = "Undercity, Magic Quarter", map = 1458, x = 70.7, y = 29.6 },
    { side = "horde", name = "Tepa", zone = "Thunder Bluff, Central Bluff", map = 1456, x = 44.2, y = 45.1 },
  },
  Expert = {
    { side = "alliance", name = "Georgio Bolero", zone = "Stormwind City, Mage Quarter", map = 1453, x = 43.2, y = 73.6 },
    { side = "horde", name = "Josef Gregorian", zone = "Undercity, Magic Quarter", map = 1458, x = 70.6, y = 30.6 },
  },
  Artisan = {
    { side = "alliance", name = "Timothy Worthington", zone = "Dustwallow Marsh, Theramore Isle", map = 1445, x = 66.2, y = 51.6 },
    { side = "horde", name = "Daryl Stack", zone = "Hillsbrad Foothills, Tarren Mill", map = 1424, x = 63.6, y = 20.8 },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.tailoring = { key = "tailoring", name = "Tailoring", id = 197, skillLine = 197, match = "Tailor",
                       total = 300, route = route, training = training, trainers = trainers,
                       accent = { 0.40, 0.70, 1.00 }, icon = "Interface\\Icons\\Trade_Tailoring" }
