-- Enchanting 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever guide (cross-checked with Icy Veins, which differs in places).
-- Step: { fromSkill, toSkill, recipeSpellID, approxCrafts, name=, m={{itemID, perCraft}}, alt={spellID,text}, train=, formula=itemID, note= }
-- Materials are read live from the game when the profession data is available;
-- "m" is only a fallback so the tracker still works with the profession window closed.
local _, LS = ...

LS.ITEM = {
  [6217] = "Copper Rod", [247786] = "Mote of Magic", [10940] = "Strange Dust",
  [10938] = "Lesser Magic Essence", [6338] = "Silver Rod", [1210] = "Shadowgem",
  [11128] = "Golden Rod", [5500] = "Iridescent Pearl", [11082] = "Greater Astral Essence",
  [11083] = "Soul Dust", [17034] = "Maple Seed", [3372] = "Leaded Vial",
  [11144] = "Truesilver Rod", [7971] = "Black Pearl", [11135] = "Greater Mystic Essence",
  [11137] = "Vision Dust", [17035] = "Stranglethorn Seed",
  [20752] = "Formula: Minor Mana Oil", [20753] = "Formula: Lesser Wizard Oil",
  [11176] = "Dream Dust", [16204] = "Illusion Dust", [8831] = "Purple Lotus", [8925] = "Crystal Vial",
  [4625] = "Firebloom", [16206] = "Arcanite Rod", [13926] = "Golden Pearl", [16203] = "Greater Eternal Essence",
  [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard", [11174] = "Lesser Nether Essence",
}

LS.route = {
  { 1, 2, 7421, 1, name = "Runed Copper Rod", m = { {6217,1}, {247786,1} },
    note = "Buy the Copper Rod and Mote of Magic from the Enchanting Supplies vendor in a capital city. In the starting zones only the Zephras Isle and Tirisfal Glades trainers sell Mote of Magic." },
  { 2, 21, 7418, 19, m = { {247786,1} },
    note = "Disenchant spare green gear first: it also gives skill points up to about 60. In WoW Forever, Disenchant is in the Enchanting box of your Professions window, not in the spellbook." },
  { 21, 70, 7420, 49, m = { {10940,1} },
    alt = { 7428, "Bracer - Minor Deflect uses Lesser Magic Essence. Buy whichever is cheaper." } },
  { 70, 85, 7420, 21, m = { {10940,1} },
    train = "Journeyman Enchanting (character level 10). Learn it BEFORE crafting past 75." },
  { 85, 100, 7457, 15, m = { {10940,2} } },
  { 100, 109, 7771, 9, m = { {10940,2} } },
  { 109, 110, 7795, 1, name = "Runed Silver Rod", m = { {6338,1}, {10940,3}, {10938,4}, {1210,1} },
    note = "Needs a Silver Rod from a Blacksmith or the auction house." },
  { 110, 130, 7771, 29, m = { {10940,2} },
    note = "Yellow the whole way, so a few crafts may give no point." },
  { 130, 150, 7863, 20, m = { {10940,4} },
    alt = { 13501, "Bracer - Lesser Stamina (1 Soul Dust each) if Soul Dust is cheaper than 80 Strange Dust." } },
  { 150, 151, 13628, 1, name = "Runed Golden Rod", m = { {11128,1}, {5500,1}, {11082,1}, {11083,1} },
    train = "Expert Enchanting (character level 20, skill 125). Learn it before crafting past 150.",
    note = "Also buy Formula: Minor Mana Oil and Formula: Lesser Wizard Oil from the Enchanting Supplies vendor now." },
  { 151, 165, 25125, 16, m = { {11083,1}, {17034,2}, {3372,1} }, formula = 20752 },
  { 165, 200, 13637, 44, m = { {11083,1} },
    alt = { 13661, "Switch to Bracer - Strength (Vision Dust) from 185 if Vision Dust is cheap." },
    note = "Boots - Lesser Agility is taught by Expert trainers only." },
  { 200, 201, 13702, 1, name = "Runed Truesilver Rod", m = { {11144,1}, {7971,1}, {11135,1}, {11137,1} } },
  { 201, 220, 25126, 25, m = { {11137,1}, {17035,2}, {3372,1} }, formula = 20753 },
  { 220, 225, 13746, 5, m = { {11137,1} } },

  -- 225-300 (Artisan). Source: wow-professions.com Forever guide. Spell id 0 = the addon finds the recipe by name
  -- in your open Enchanting window. Other guides differ here (see the notes on alternatives).
  { 225, 250, 0, 37, name = "Enchant Gloves - Agility", m = { {11137,1} },
    train = "Artisan Enchanting from Annora inside Uldaman (character level 35, skill 200). Learn it BEFORE crafting past 225.",
    note = "Yellow from 230. While there, also learn Greater Strength Bracer and Agility Boots." },
  { 250, 275, 0, 42, name = "Lesser Mana Oil", m = { {11176,1}, {8831,1}, {8925,1} },
    formulaName = "Formula: Lesser Mana Oil (Kania in Silithus)",
    alt = { 0, "No Purple Lotus? Make about 31 Greater Strength Bracer (31 Dream Dust + 62 Lesser Nether Essence) instead." },
    note = "Crystal Vial comes from Mishta or an Alchemy supply vendor. Green from 270, so the last points take a few tries each; that is still cheaper than 6 Dream Dust per Greater Stamina Shield." },
  { 275, 295, 0, 26, name = "Wizard Oil", m = { {16204,3}, {4625,2}, {8925,1} },
    formulaName = "Formula: Wizard Oil (Kania in Silithus)",
    alt = { 0, "Illusion Dust too expensive? Make about 23 Greater Stamina Shields instead (138 Dream Dust)." } },
  { 295, 299, 0, 8, name = "Enchant Shield - Greater Stamina", m = { {11176,6} },
    formulaName = "Formula: Enchant Shield - Greater Stamina (vendor in Undercity or Darnassus, bind on pickup)",
    note = "Needs a shield in your bags to enchant." },
  { 299, 300, 0, 1, name = "Runed Arcanite Rod", m = { {16206,1}, {13926,1}, {16204,10}, {16203,4}, {14343,4}, {14344,2} },
    formulaName = "Formula: Runed Arcanite Rod (Lorelae Wintersong, Moonglade)",
    note = "Needed for most level 300 recipes. If you don't need it yet, make one more Shield for the last point." },
}

-- Training gates (character level / skill needed to learn, and the skill cap of the rank before it).
LS.TRAINING = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 35 },
}

-- Trainer locations. map = uiMapID, x/y = percent. Sources: Icy Veins, Method, Wowhead, Warcraft Tavern (Forever guides, Sep-Nov 2026).
-- Trainer names differ between sources in a few cities; the coordinates are what the waypoint uses.
LS.TRAINERS = {
  Journeyman = {
    { side = "alliance", name = "Lucan Cordell", zone = "Stormwind City, Mage Quarter", map = 1453, x = 43.0, y = 64.4, note = "Inside Cordell's Enchanting." },
    { side = "alliance", name = "Thonys Pillarstone (Gimble Thistlefuzz)", zone = "Ironforge, Great Forge", map = 1455, x = 60.6, y = 44.2, note = "Upstairs in the Enchanting shop by the gryphon master." },
    { side = "alliance", name = "Lalina Summermoon (Taladan)", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 59.6, y = 12.6 },
    { side = "horde", name = "Godan", zone = "Orgrimmar, The Drag", map = 1454, x = 53.6, y = 38.3, note = "Inside Godan's Runeworks." },
    { side = "horde", name = "Teg Dawnstrider", zone = "Thunder Bluff, central bluff", map = 1456, x = 45.0, y = 38.4 },
    { side = "horde", name = "Lavinia Crowe", zone = "Undercity, Apothecarium", map = 1458, x = 62.6, y = 61.4 },
  },
  Expert = {
    { side = "alliance", name = "Kitta Firewind", zone = "Elwynn Forest, Tower of Azora", map = 1429, x = 64.8, y = 70.6, note = "Top floor of the tower." },
    { side = "alliance", name = "Vanessa Sellers", zone = "Alterac Mountains, Dalaran", map = 1416, x = 16.6, y = 62.6, note = "New in Forever." },
    { side = "horde", name = "Hgarth", zone = "Stonetalon Mountains, Sun Rock Retreat", map = 1442, x = 49.2, y = 57.2, note = "On the cliff above the village. The path starts northeast of the largest tent." },
  },
  Artisan = {
    { side = "both", name = "Annora", zone = "Badlands, Uldaman rear entrance", map = 1418, x = 65.3, y = 42.6, note = "She is inside the Uldaman dungeon, south of Temple Hall. Bring a group.",
      warn = "Annora is inside the Uldaman dungeon. The waypoint points at the rear entrance in the Badlands." },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.enchanting = { key = "enchanting", name = "Enchanting", id = 333, skillLine = 333, match = "Enchant",
                        total = 300, route = LS.route, training = LS.TRAINING, trainers = LS.TRAINERS,
                        accent = { 0.64, 0.45, 1.00 }, icon = "Interface\\Icons\\Trade_Engraving" }
