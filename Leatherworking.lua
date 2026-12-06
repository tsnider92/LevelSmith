-- Leatherworking 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever Leatherworking guide. Method's guide differs in places (it uses Light Armor Kit at 1-30,
-- shifts several ranges by 5-10 points, and ends with Runic Leather Headband 265-285 then Heavy Scorpid Helm 285-300).
-- Spell id 0 = the addon finds the recipe by name in your open Leatherworking window and remembers it.
-- Material counts are read live from the game once the recipe is found; "m" is only a fallback.
-- makes / makesName = what a craft produces, so the shopping list doesn't count items you craft yourself twice.
local _, LS = ...

for id, name in pairs({
  [4246] = "Fine Leather Belt",
  [2934] = "Ruined Leather Scraps", [2318] = "Light Leather", [2319] = "Medium Leather", [4234] = "Heavy Leather",
  [4304] = "Thick Leather", [8170] = "Rugged Leather", [783] = "Light Hide", [4231] = "Cured Light Hide",
  [4232] = "Medium Hide", [4233] = "Cured Medium Hide", [4235] = "Heavy Hide", [4236] = "Cured Heavy Hide",
  [4289] = "Salt", [2320] = "Coarse Thread", [2321] = "Fine Thread", [4291] = "Silken Thread",
  [14341] = "Rune Thread", [4340] = "Gray Dye", [2325] = "Black Dye", [7071] = "Iron Buckle", [14047] = "Runecloth",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 30, 0, 35, name = "Light Leather", makes = 2318, m = { {2934,3} },
    note = "Made from Ruined Leather Scraps. Buy Salt and Coarse Thread from the leatherworking supply vendor near your trainer. There is none near the Elwynn Forest or Tirisfal Glades trainers: use Tharynn Bouden in Goldshire or Abigail Shiel in Brill. There's no Leatherworking trainer in Durotar or Dun Morogh: learn it in a capital city." },
  { 30, 40, 0, 10, name = "Cured Light Hide", makes = 4231, m = { {783,1}, {4289,1} },
    alt = { 0, "Or 14 Light Armor Kit from 14 Light Leather." },
    note = "Keep the hides for the 70-80 step." },
  { 40, 70, 0, 30, name = "Embossed Leather Gloves", m = { {2318,3}, {2320,2} } },
  { 70, 80, 0, 10, name = "Embossed Leather Pants", m = { {4231,1}, {2318,6}, {2320,2} },
    train = "Journeyman Leatherworking (character level 10, 5 silver). Learn it BEFORE crafting past 75: you gain no skill points without it.",
    alt = { 0, "Or 14 Embossed Leather Gloves (42 Light Leather, 28 Coarse Thread). The pants sell for more to vendors." } },
  { 80, 95, 0, 20, name = "Cured Medium Hide", makes = 4233, m = { {4232,1}, {4289,1} },
    alt = { 0, "Or 19 Fine Leather Belt (114 Light Leather, 38 Coarse Thread)." },
    note = "Keep all 20 hides for the 105-125 step." },
  { 95, 105, 0, 22, name = "Fine Leather Belt", makesName = "Fine Leather Belt", m = { {2318,6}, {2320,2} },
    note = "Keep 20 of them for the 105-125 step." },
  { 105, 125, 0, 20, name = "Dark Leather Belt", m = { {4233,1}, {4246,1}, {2321,2}, {4340,1} },
    alt = { 0, "Or 16 Dark Leather Pants to 120 (192 Medium Leather, 16 Gray Dye, 16 Fine Thread), then 5 Hillman's Leather Gloves to 125." },
    note = "Each belt also uses a Fine Leather Belt." },
  { 125, 130, 0, 8, name = "Heavy Leather", makes = 4234, m = { {2319,5} },
    note = "Keep these for later." },
  { 130, 143, 0, 25, name = "Cured Heavy Hide", makes = 4236, m = { {4235,1}, {4289,3} },
    alt = { 0, "Or Hillman's Leather Gloves from 130 to 150: 21 crafts (294 Medium Leather, 84 Fine Thread)." },
    note = "Keep 15 for Barbaric Shoulders and 10 for Guardian Gloves." },
  { 143, 150, 0, 8, name = "Hillman's Leather Gloves", m = { {2319,14}, {2321,4} },
    train = "Expert Leatherworking from Una (Thunder Bluff) or Telonis (Darnassus): character level 20, 50 silver. Learn it BEFORE crafting past 150." },
  { 150, 165, 0, 15, name = "Barbaric Shoulders", m = { {4234,8}, {4236,1}, {2321,2} },
    alt = { 0, "No hides? Buy Pattern: Barbaric Leggings (Jandia at Freewind Post or Lardan at Astranaar) and make 15 from 150 Heavy Leather, 15 Moss Agate, 30 Fine Thread." } },
  { 165, 175, 0, 10, name = "Guardian Gloves", m = { {4234,4}, {4236,1}, {4291,1} },
    alt = { 0, "No hides? Start the 10 Barbaric Harness now (140 Heavy Leather, 20 Fine Thread, 10 Iron Buckle)." },
    note = "These stay orange until 185, so keep making them if you have more hides." },
  { 175, 185, 0, 10, name = "Barbaric Harness", m = { {4234,14}, {2321,2}, {7071,1} },
    alt = { 0, "No Iron Buckles (blacksmiths make them, buy on the auction house)? Make 10 Thick Armor Kit (50 Thick Leather, 10 Silken Thread)." } },
  { 185, 205, 0, 22, name = "Nightscape Headband", m = { {4304,5}, {4291,2} } },
  { 205, 235, 0, 36, name = "Nightscape Pants", m = { {4304,14}, {4291,4} },
    train = "Artisan Leatherworking from Hahrana Ironhide (Feralas) or Drakk Stonehand (Hinterlands): character level 35, skill 200, 5 gold. Learn it BEFORE crafting past 205. Expert trainers don't teach this recipe.",
    note = "Choose a specialization (Dragonscale, Elemental or Tribal) once you reach skill 225 and character level 40." },
  { 235, 265, 0, 36, name = "Wicked Leather Gauntlets", m = { {8170,8}, {2325,1}, {14341,1} },
    formulaName = "Pattern: Wicked Leather Gauntlets (Werg Thickblade in Tirisfal Glades for Horde, Leonard Porter in Western Plaguelands for Alliance)",
    alt = { 0, "Or Blue Suede Shoes if you own that pattern: same 288 Rugged Leather, with 36 Blue Dye and 36 Rune Thread. Saves about 13 gold." } },
  { 265, 300, 0, 49, name = "Runic Leather Headband", m = { {8170,14}, {14047,10}, {14341,1} },
    formulaName = "Pattern: Runic Leather Headband (Jase Farlane, Light's Hope Chapel, Eastern Plaguelands)",
    alt = { 0, "Cheaper if you own the pattern: 5 Runic Headband to 270, then 36 Tooled Leather Bracers (360 Rugged Leather, 36 Orange Dye, 36 Rune Thread). Needs 430 Rugged Leather in total." },
    note = "Turns yellow at 285 and green at 295." },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 35 },
}

-- map = uiMapID, x/y = percent. Coordinates from Warcraft Tavern's Forever trainer list (Method's Stormwind point
-- differs: 67.3, 49.7). Ranks follow the wow-professions guide.
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Simon Tanner", zone = "Stormwind City, Old Town", map = 1453, x = 71.9, y = 62.7, note = "Inside the Protective Hide shop." },
    { side = "alliance", name = "Fimble Finespindle", zone = "Ironforge, Great Forge", map = 1455, x = 39.8, y = 33.5, note = "Inside Finespindle's Leather Goods." },
    { side = "alliance", name = "Faldron", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 64.4, y = 21.6, note = "Upstairs." },
    { side = "horde", name = "Karolek", zone = "Orgrimmar, The Drag", map = 1454, x = 62.6, y = 44.8, note = "Inside the Kodohide Leatherworkers shop." },
    { side = "horde", name = "Tarn", zone = "Thunder Bluff, Middle Rise", map = 1456, x = 42.5, y = 43.0 },
    { side = "horde", name = "Arthur Moore", zone = "Undercity, Rogues' Quarter", map = 1458, x = 70.6, y = 58.5 },
  },
  Expert = {
    { side = "alliance", name = "Telonis", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 64.6, y = 21.5, note = "Upstairs." },
    { side = "horde", name = "Una", zone = "Thunder Bluff, Middle Rise", map = 1456, x = 41.7, y = 42.7 },
  },
  Artisan = {
    { side = "alliance", name = "Drakk Stonehand", zone = "The Hinterlands, Aerie Peak", map = 1425, x = 13.4, y = 43.4,
      note = "Inside the main building: go left from the entrance, follow the corridor to the end, then down the stairs." },
    { side = "horde", name = "Hahrana Ironhide", zone = "Feralas, Camp Mojache", map = 1444, x = 74.4, y = 43.1,
      note = "Main building, across from the inn." },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.leatherworking = { key = "leatherworking", name = "Leatherworking", id = 165, skillLine = 165, match = "Leather",
                            total = 300, route = route, training = training, trainers = trainers,
                            accent = { 0.86, 0.62, 0.34 }, icon = "Interface\\Icons\\Trade_LeatherWorking" }
