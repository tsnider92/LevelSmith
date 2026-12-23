-- Cooking 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever Cooking guide (spell ids and recipe ids come from its Wowhead links), cross-checked with
-- Wowhead, Method and Warcraft Tavern. The route is the fish route: every recipe is 1 fish for 1 craft, and Raw fish is cheap
-- or can be fished. The meat route Icy Veins uses (boar, coyote, ribs, raptor eggs, wolf meat) is named as the alternative.
-- Cooking ranks work differently from the others: Journeyman is a trainer, Expert is a book you buy (the Expert Cookbook),
-- and Artisan is a quest (Clamlette Surprise). The training card says so ("how").
-- Material counts are read live from the game; "m" is only a fallback. once = quest hand-ins, counted once in the shopping list.
local _, LS = ...

for id, name in pairs({
  [6291] = "Raw Brilliant Smallfish", [6303] = "Raw Slitherskin Mackerel", [6289] = "Raw Longjaw Mud Snapper",
  [6361] = "Raw Rainbow Fin Albacore", [6308] = "Raw Bristle Whisker Catfish", [5504] = "Tangy Clam Meat",
  [2692] = "Hot Spices", [12184] = "Raptor Flesh", [8365] = "Raw Mithril Head Trout", [12207] = "Giant Egg",
  [7974] = "Zesty Clam Meat", [8932] = "Alterac Swiss", [4603] = "Raw Spotted Yellowtail", [13758] = "Raw Redgill",
  [13759] = "Raw Nightfin Snapper", [159] = "Refreshing Spring Water", [13893] = "Large Raw Mightfish",
  [3713] = "Soothing Spices", [2678] = "Mild Spices",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 50, 7751, 52, name = "Brilliant Smallfish", m = { {6291,1} },
    formulaName = "Recipe: Brilliant Smallfish (Catherine Leland in Stormwind, Sewa Mistrunner in Thunder Bluff, Lizbeth Cromwell in Undercity or another cooking recipe vendor)",
    alt = { 7752, "Or Slitherskin Mackerel (recipe from Zansoa in Durotar, Martine Tramblay in Tirisfal Glades, Tansy Puddlefizz in Ironforge, Nessa Shadowsong in Teldrassil, Kriggon Talsone in Westfall). Or Roasted Boar Meat, which you know from the start (1 Chunk of Boar Meat each)." },
    note = "Use whichever fish is cheaper: the recipes level the same. In WoW Forever the campfire is an item: Cooking teaches Basic Campfire Kit, made from Simple Wood with Flint and Tinder in your bags (trade supplies vendors sell both). Place a kit to cook. Since the December 9 hotfix the Journeyman Campfire Kit needs only Cooking 90 (it was 140)." },
  { 50, 100, 7753, 53, name = "Longjaw Mud Snapper", m = { {6289,1} },
    train = "Journeyman Cooking (skill 50) from any cooking trainer. Learn it BEFORE crafting past 75: you gain no skill points without it.",
    formulaName = "Recipe: Longjaw Mud Snapper (Tharynn Bouden in Goldshire, Tansy Puddlefizz in Ironforge, Naal Mistrunner in Thunder Bluff, Lizbeth Cromwell in Undercity and others)",
    alt = { 7827, "Or Rainbow Fin Albacore (Raw Rainbow Fin Albacore; recipe from Shankys in Orgrimmar, Heldan Galesong in Darkshore, Kriggon Talsone in Westfall and others). Meat route: Coyote Steak to 90, Dry Pork Ribs after." } },
  { 100, 150, 7755, 53, name = "Bristle Whisker Catfish", m = { {6308,1} },
    train = "Expert Cooking: buy the Expert Cookbook at skill 125 from Shandrina in Ashenvale (Alliance) or Wulan in Desolace (Horde), or on the auction house. Read it BEFORE crafting past 150.",
    formulaName = "Recipe: Bristle Whisker Catfish (Catherine Leland in Stormwind, Lindea Rabonne in Southshore, Naal Mistrunner in Thunder Bluff, Ronald Burch in Undercity, Kilxx in Ratchet)" },
  { 150, 175, 6500, 28, name = "Goblin Deviled Clams", m = { {5504,1}, {2692,1} },
    note = "Your cooking trainer teaches it. Tangy Clam Meat drops from clams; Hot Spices come from a cooking supplies vendor near the trainer, not the auction house.",
    alt = { 0, "Meat route: Curiously Tasty Omelet (1 Raptor Egg, 1 Hot Spices) from 130 to 175. Recipe from Kendor Kabonka in Stormwind or Keena in Hammerfall." } },
  { 175, 225, 15855, 55, name = "Roast Raptor", m = { {12184,1}, {2692,1} },
    formulaName = "Recipe: Roast Raptor (Keena in Hammerfall or Hammon Karwn in Refuge Pointe, Arathi Highlands; Ogg'marr or Helenia Olden in Dustwallow Marsh; Nerrist in Stranglethorn Vale). It binds when picked up.",
    alt = { 20916, "Or Mithril Headed Trout (1 Raw Mithril Head Trout; recipe from Kelsey Yance in Booty Bay and many fish vendors). Roast Raptor is usually the cheaper of the two." },
    note = "Turns yellow around 215." },
  { 225, 285, 18241, 72, name = "Filet of Redgill", m = { {13758,1} },
    once = { {12207,12}, {7974,10}, {8932,20} },
    train = "Artisan Cooking: the quest Clamlette Surprise from Dirge Quikcleave in the Gadgetzan inn, Tanaris (character level 35, skill 225). Hand in 12 Giant Egg, 10 Zesty Clam Meat and 20 Alterac Swiss. Do it BEFORE crafting past 225.",
    formulaName = "Recipe: Filet of Redgill (Kelsey Yance in Booty Bay). It lasts to 300, so it is the only recipe left to buy.",
    alt = { 18238, "Or Spotted Yellowtail (1 Raw Spotted Yellowtail; recipe from Gikkix in Steamwheedle Port, Tanaris, near the Artisan quest). Or Tender Wolf Steak (1 Tender Wolf Meat, 1 Soothing Spices; recipe from Dirge Quikcleave)." },
    note = "Buy the Giant Eggs and Zesty Clam Meat on the auction house. Alterac Swiss: Ben Trias in Stormwind, Dwane Wertle in Dustwallow Marsh or Innkeeper Abeqwa at Freewind Post." },
  { 285, 300, 18241, 69, name = "Filet of Redgill", m = { {13758,1} },
    note = "Green by now, so many crafts give no point, but the fish is cheap and there is no recipe to buy.",
    alt = { 18243, "Fewer crafts: 18 Nightfin Soup (18 Raw Nightfin Snapper, 18 Refreshing Spring Water; recipe from Gikkix in Steamwheedle Port, Tanaris). Or Mightfish Steak (1 Large Raw Mightfish, 1 Hot Spices, 1 Soothing Spices) from 275; recipe from Vivianna (Alliance) or Sheendra Tallgrass (Horde)." } },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 1 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 1,  how = "Buy and read the Expert Cookbook" },
  { rank = "Artisan",    minSkill = 225, capSkill = 225, minLevel = 35, how = "Do the quest Clamlette Surprise" },
}

-- map = uiMapID, x/y = percent. Journeyman: any cooking trainer teaches it (capitals first, then starting zones).
-- Coordinates are the points in Method's and Warcraft Tavern's Forever guides (they agree to within a point).
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Stephen Ryback", zone = "Stormwind City, Old Town", map = 1453, x = 78.2, y = 53.1 },
    { side = "alliance", name = "Daryl Riknussun", zone = "Ironforge, The Great Forge", map = 1455, x = 60.4, y = 38.0 },
    { side = "alliance", name = "Alegorn", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 49.0, y = 21.2 },
    { side = "alliance", name = "Tomas", zone = "Elwynn Forest, Goldshire", map = 1429, x = 44.3, y = 66.0 },
    { side = "alliance", name = "Gremlock Pilsnor", zone = "Dun Morogh, Kharanos", map = 1426, x = 47.6, y = 52.4 },
    { side = "alliance", name = "Zarrin", zone = "Teldrassil, Dolanaar", map = 1438, x = 57.1, y = 61.2 },
    { side = "horde", name = "Zamja", zone = "Orgrimmar, The Drag", map = 1454, x = 57.4, y = 53.8 },
    { side = "horde", name = "Eunice Burch", zone = "Undercity, Trade Quarter", map = 1458, x = 62.6, y = 44.7 },
    { side = "horde", name = "Aska Mistrunner", zone = "Thunder Bluff, Middle Rise", map = 1456, x = 51.0, y = 52.8 },
    { side = "horde", name = "Cook Torka", zone = "Durotar, Razor Hill", map = 1411, x = 51.1, y = 42.5 },
    { side = "horde", name = "Pyall Silentstride", zone = "Mulgore, Bloodhoof Village", map = 1412, x = 45.0, y = 61.6 },
    { side = "horde", name = "William Pickman", zone = "Tirisfal Glades, Brill", map = 1420, x = 61.8, y = 51.6 },
    { side = "both", name = "Zerril Softbreeze", zone = "Zephras Isle, Shen'dar Village", map = 2521, x = 43.8, y = 43.8 },
  },
  Expert = {
    { side = "alliance", name = "Shandrina", zone = "Ashenvale, Mystral Lake", map = 1440, x = 49.5, y = 67.1,
      note = "She sells the Expert Cookbook (she is a vendor, not a trainer). Reading the book teaches Expert Cooking." },
    { side = "horde", name = "Wulan", zone = "Desolace, Shadowprey Village", map = 1443, x = 26.2, y = 69.7,
      note = "He sells the Expert Cookbook (he is a vendor, not a trainer). Reading the book teaches Expert Cooking." },
  },
  Artisan = {
    { side = "both", name = "Dirge Quikcleave", zone = "Tanaris, Gadgetzan inn", map = 1446, x = 52.6, y = 28.1,
      note = "Quest Clamlette Surprise: 12 Giant Egg, 10 Zesty Clam Meat, 20 Alterac Swiss. Both factions." },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.cooking = { key = "cooking", name = "Cooking", id = 185, skillLine = 185, match = "Cooking",
                     total = 300, route = route, training = training, trainers = trainers,
                     accent = { 0.96, 0.76, 0.30 }, icon = "Interface\\Icons\\INV_Misc_Food_15" }
