-- Blacksmithing 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever Blacksmithing guide, cross-checked with Wowhead (table), Icy Veins (1-225) and Method.
-- Of the eight professions this is the one the guides agree on least above 210, and the 225-300 stretch leans on quest and
-- world-drop recipes. The rule used here: the route is the way that needs no world-drop plans (trainer recipes and the Derotain
-- Mudsipper quests in Tanaris); the cheaper plan-based ways are listed as the alternative on the same step.
-- Craft counts are the guide's own averages. The colour on the craft card is the ground truth: if a recipe is grey, skip ahead.
-- Spell id 0 = the addon finds the recipe by name in your open Blacksmithing window and remembers it.
-- Material counts are read live from the game once the recipe is found; "m" is only a fallback.
-- makes = what a craft produces (grinding stones are used by later steps). once = a tool you must have, counted once.
local _, LS = ...

for id, name in pairs({
  [2835] = "Rough Stone", [2836] = "Coarse Stone", [2838] = "Heavy Stone", [7912] = "Solid Stone", [12365] = "Dense Stone",
  [2840] = "Copper Bar", [2841] = "Bronze Bar", [2842] = "Silver Bar", [3575] = "Iron Bar", [3859] = "Steel Bar",
  [3860] = "Mithril Bar", [12359] = "Thorium Bar", [2605] = "Green Dye", [4234] = "Heavy Leather", [4304] = "Thick Leather",
  [8170] = "Rugged Leather", [3864] = "Citrine", [7909] = "Aquamarine", [7910] = "Star Ruby", [4338] = "Mageweave Cloth",
  [3478] = "Coarse Grinding Stone", [3486] = "Heavy Grinding Stone", [7966] = "Solid Grinding Stone",
  [5956] = "Blacksmith Hammer",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 25, 0, 30, name = "Rough Sharpening Stone", m = { {2835,1} }, once = { {5956,1} },
    note = "Keep a Blacksmith Hammer in your bags: you need it for every recipe. Buy one from a vendor near your trainer (in Dun Morogh use Thrawn Boltar in Kharanos, on Zephras Isle Aedi Thriceforged in Shen'dar Village)." },
  { 25, 75, 0, 84, name = "Rough Grinding Stone", m = { {2835,2} } },
  { 75, 84, 0, 60, name = "Coarse Grinding Stone", makes = 3478, m = { {2836,2} },
    train = "Journeyman Blacksmithing (character level 10, 5 silver). Learn it BEFORE crafting past 75: you gain no skill points without it.",
    note = "Make all 60: the next steps use them (10 at 95, 22 at 115, 28 at 126). Green by the end; not at 84 yet? Start Rough Bronze Leggings next." },
  { 84, 95, 0, 11, name = "Rough Bronze Leggings", m = { {2841,6} } },
  { 95, 100, 0, 5, name = "Patterned Bronze Bracers", m = { {2841,5}, {3478,2} } },
  { 100, 115, 0, 30, name = "Heavy Grinding Stone", makes = 3486, m = { {2838,3} },
    note = "Keep all 30: the Golden Scale Bracers at 185 use them." },
  { 115, 126, 0, 11, name = "Patterned Bronze Bracers", m = { {2841,5}, {3478,2} } },
  { 126, 140, 0, 14, name = "Silvered Bronze Gauntlets", m = { {2841,8}, {2842,1}, {3478,2} },
    alt = { 0, "Silver Bar too dear? Make 14 Bronze Warhammer instead (8 Bronze Bar, 1 Strong Flux, 1 Medium Leather each)." } },
  { 140, 175, 0, 40, name = "Green Iron Bracers", m = { {3575,6}, {2605,1} },
    train = "Expert Blacksmithing (character level 20, 50 silver). Learn it BEFORE crafting past 150: Journeyman trainers do not teach Green Iron Bracers.",
    note = "Green Dye comes from Tamar in Orgrimmar, Bombus Finespindle in Ironforge and tailoring or leatherworking supply vendors." },
  { 175, 180, 0, 8, name = "Solid Grinding Stone", makes = 7966, m = { {7912,4} },
    note = "Keep all 8: the Heavy Mithril Axes at 210 use them." },
  { 180, 185, 0, 25, name = "Solid Sharpening Stone", m = { {7912,1} },
    note = "Green already: make a few extra if you do not reach 185." },
  { 185, 195, 0, 15, name = "Golden Scale Bracers", m = { {3859,5}, {3486,2} },
    note = "Uses the Heavy Grinding Stones from 100-115. No Steel Bars? With Mining 165 smelt them from 1 Iron Bar and 1 Coal each (Coal from a blacksmithing supply vendor)." },
  { 195, 210, 0, 17, name = "Mithril Plate Pants", m = { {3860,12} },
    train = "Artisan Blacksmithing from Brikk Keencraft in Booty Bay (character level 35, skill 200, 5 gold). The next recipes are his, so go at 200. You gain no points past 225 without it.",
    note = "These sell for more than Heavy Mithril Gauntlets, which give the same skill-ups." },
  { 210, 215, 0, 6, name = "Heavy Mithril Axe", m = { {3860,12}, {3864,2}, {7966,1}, {4234,4} },
    alt = { 0, "Mithril Spurs (world-drop plans, buy them on the auction house) are by far the cheapest way to 245: 15 from 210 (60 Mithril Bar, 45 Solid Grinding Stone), Dense Sharpening Stone at 225, then 28 from 235 (112 Mithril Bar, 84 Solid Grinding Stone)." },
    note = "Optional specialization (Armorsmith or Weaponsmith, skill 200 and character level 40): keep 2 Heavy Mithril Axes for Weaponsmith, or 2 Mithril Coifs and 2 Heavy Mithril Boots for Armorsmith." },
  { 215, 225, 0, 10, name = "Mithril Coif", m = { {3860,10}, {4338,6} },
    note = "Only Brikk Keencraft teaches this one, not the Expert trainers." },
  { 225, 235, 0, 16, name = "Dense Sharpening Stone", m = { {12365,1} },
    note = "Brikk Keencraft teaches it. Skill points stop above 225 until you have Artisan, so do not go away from the keyboard." },
  { 235, 240, 0, 9, name = "Heavy Mithril Boots", m = { {3860,14}, {4304,4} },
    alt = { 0, "Usually much cheaper: buy Plans: Dazzling Mithril Rapier on the auction house (a world drop) and make about 17 from 235 to 250." } },
  { 240, 245, 0, 5, name = "Imperial Plate Belt", m = { {12359,22}, {8170,6}, {7909,1} },
    note = "Quest recipe: do A Blue Light Bargain first, then take the Imperial Plate Belt quest from Derotain Mudsipper in Tanaris (character level 50). It takes 20 Thorium Bars; bring 40 or more for the belt and bracer quests.",
    alt = { 0, "Plan-based: keep making Dazzling Mithril Rapier (see 235-240). Or 17 Thorium Bracers from 240 to 255 (204 Thorium Bar, 68 Blue Power Crystal), or Mithril Spurs as above." } },
  { 245, 275, 0, 35, name = "Imperial Plate Bracers", m = { {12359,20}, {7910,1} },
    note = "Quest recipe from Derotain Mudsipper (Tanaris), after A Blue Light Bargain. The quest takes 20 Thorium Bars.",
    alt = { 0, "Plan-based: Thorium Belt from 245 to 255 (16 crafts: 192 Thorium Bar, 64 Red Power Crystal), then 17 Imperial Plate Bracers to 270 (340 Thorium Bar, 17 Star Ruby)." } },
  { 275, 290, 0, 15, name = "Imperial Plate Boots", m = { {12359,34}, {7910,1}, {7909,1} },
    note = "Quest recipe from Derotain Mudsipper (the Imperial Plate Boots and Leggings quests take 100 Thorium Bars between them).",
    alt = { 0, "Usually much cheaper: buy Plans: Thorium Leggings on the auction house (a world drop) and make about 27 from 275 to 300. You then need neither the boots nor the leggings quest. Or Radiant Boots from 270 (22 crafts: 308 Thorium Bar, 88 Heart of Fire) then Radiant Leggings to 300 (10 crafts: 200 Thorium Bar, 40 Heart of Fire). Both plans are world drops." } },
  { 290, 300, 0, 10, name = "Imperial Plate Leggings", m = { {12359,44}, {7910,2} },
    note = "Make a few more if you do not reach 300.",
    alt = { 0, "Plan-based: Thorium Leggings (see 275-290) are usually much cheaper here too." } },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 35 },
}

-- map = uiMapID, x/y = percent. Coordinates from Icy Veins' and Method's Forever guides (they agree to within a point or two).
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Therum Deepforge", zone = "Stormwind City, Dwarven District", map = 1453, x = 63.7, y = 37.0 },
    { side = "alliance", name = "Rotgath Stonebeard", zone = "Ironforge, The Great Forge", map = 1455, x = 52.2, y = 42.6 },
    { side = "alliance", name = "Clarise Gnarltree", zone = "Duskwood, Darkshire", map = 1431, x = 74.0, y = 48.4 },
    { side = "horde", name = "Snarl", zone = "Orgrimmar, Valley of Honor", map = 1454, x = 79.7, y = 23.4 },
    { side = "horde", name = "James Van Brunt", zone = "Undercity, War Quarter", map = 1458, x = 61.4, y = 30.4 },
    { side = "horde", name = "Karn Stonehoof", zone = "Thunder Bluff, Lower Rise", map = 1456, x = 39.5, y = 55.4 },
    { side = "horde", name = "Traugh", zone = "The Barrens, The Crossroads", map = 1413, x = 51.2, y = 28.8 },
    { side = "horde", name = "Angus Hammerhand", zone = "Tirisfal Glades, Bandarion Keep", map = 1420, x = 21.2, y = 46.0 },
    { side = "both", name = "Daeann Steelwind", zone = "Zephras Isle, Valanaar", map = 2521, x = 65.4, y = 80.2 },
  },
  Expert = {
    { side = "alliance", name = "Bengus Deepforge", zone = "Ironforge, The Great Forge", map = 1455, x = 52.5, y = 41.2 },
    { side = "alliance", name = "Alard Schmied", zone = "Alterac Mountains, Dalaran", map = 1416, x = 19.7, y = 63.4 },
    { side = "horde", name = "Saru Steelfury", zone = "Orgrimmar, Valley of Honor", map = 1454, x = 82.3, y = 23.3 },
  },
  Artisan = {
    { side = "both", name = "Brikk Keencraft", zone = "Stranglethorn Vale, Booty Bay", map = 1434, x = 29.0, y = 75.6,
      note = "Neutral: the only Artisan Blacksmithing trainer for both factions." },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.blacksmithing = { key = "blacksmithing", name = "Blacksmithing", id = 164, skillLine = 164, match = "Blacksmith",
                           total = 300, route = route, training = training, trainers = trainers,
                           accent = { 0.92, 0.45, 0.32 }, icon = "Interface\\Icons\\Trade_BlackSmithing" }
