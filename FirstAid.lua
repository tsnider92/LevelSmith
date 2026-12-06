-- First Aid 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever First Aid guide, cross-checked with Wowhead, Method and Warcraft Tavern.
-- The route is the bandage route (cloth in, bandages out). Forever also lets you level First Aid with healing potions at the
-- low end; that is named as an alternative on the first step. Cloth counts are the guide's own averages.
-- First Aid ranks work differently from the others: Journeyman is a trainer, Expert is a book you buy (Expert First Aid - Under
-- Wraps), and Artisan is the Triage quest, whose doctor then teaches the last three bandages. The training card says so ("how").
-- Spell id 0 = the addon finds the recipe by name in your open First Aid window and remembers it.
local _, LS = ...

for id, name in pairs({
  [2589] = "Linen Cloth", [2592] = "Wool Cloth", [4306] = "Silk Cloth", [4338] = "Mageweave Cloth", [14047] = "Runecloth",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 40, 0, 43, name = "Linen Bandage", m = { {2589,1} },
    alt = { 0, "Herbs instead of cloth: Minor Healing Potion (1 Peacebloom, 1 Mild Spices, 1 Empty Vial) levels First Aid to 55, then Lesser Healing Potion (1 Briarthorn, 2 Mild Spices, 1 Empty Vial) to 110, then Healing Potion (1 Bruiseweed, 1 Hot Spices, 1 Leaded Vial) to 150." },
    note = "Any First Aid trainer teaches the Apprentice recipes." },
  { 40, 80, 0, 65, name = "Heavy Linen Bandage", m = { {2589,2} },
    train = "Journeyman First Aid from any First Aid trainer (skill 50). Learn it BEFORE crafting past 75: you gain no skill points without it." },
  { 80, 115, 0, 55, name = "Wool Bandage", m = { {2592,1} } },
  { 115, 150, 0, 54, name = "Heavy Wool Bandage", m = { {2592,2} },
    train = "Expert First Aid: buy the book Expert First Aid - Under Wraps (skill 125) from Deneb Walker in Stromgarde Keep, Arathi Highlands (Alliance) or Balai Lok'Wein in Brackenwall Village, Dustwallow Marsh (Horde). Read it BEFORE crafting past 150.",
    note = "Buy Manual: Heavy Silk Bandage and Manual: Mageweave Bandage from the same vendor now: you need them at 180 and 210." },
  { 150, 180, 0, 47, name = "Silk Bandage", m = { {4306,1} },
    note = "Learn Silk Bandage from your First Aid trainer before you leave town." },
  { 180, 210, 0, 47, name = "Heavy Silk Bandage", m = { {4306,2} },
    formulaName = "Manual: Heavy Silk Bandage (Deneb Walker for Alliance, Balai Lok'Wein for Horde). Read it first." },
  { 210, 225, 0, 19, name = "Mageweave Bandage", m = { {4338,1} },
    formulaName = "Manual: Mageweave Bandage (Deneb Walker for Alliance, Balai Lok'Wein for Horde). Read it first.",
    train = "Artisan First Aid: the Triage quest from Doctor Gustaf VanHowzen in Theramore (Alliance) or Doctor Gregory Victor in Hammerfall (Horde), character level 35, skill 225. Learn it BEFORE crafting past 225. Bring enough cloth to reach 260. Triage takes about 10 uninterrupted minutes: turn on health bars (Ctrl+V), use the Triage Bandages from your bar, and hand it in the moment 15 patients are saved." },
  { 225, 240, 0, 26, name = "Mageweave Bandage", m = { {4338,1} } },
  { 240, 260, 0, 30, name = "Heavy Mageweave Bandage", m = { {4338,2} },
    note = "The Triage doctor teaches this recipe: go back to him at 240." },
  { 260, 290, 0, 47, name = "Runecloth Bandage", m = { {14047,1} },
    note = "The Triage doctor teaches this recipe at 260.",
    alt = { 0, "From 275, Major Healing Potion instead (30 crafts: 30 Golden Sansam, 90 Soothing Spices, 30 Crystal Vial). Manual: Major Healing Potion from Pexmit in Mount Hyjal (8 gold) or the auction house." } },
  { 290, 300, 0, 12, name = "Heavy Runecloth Bandage", m = { {14047,2} },
    note = "The Triage doctor teaches this recipe at 290." },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 1 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 1,  how = "Buy and read Expert First Aid - Under Wraps" },
  { rank = "Artisan",    minSkill = 225, capSkill = 225, minLevel = 35, how = "Do the Triage quest" },
}

-- map = uiMapID, x/y = percent. Journeyman: any First Aid trainer teaches it. Coordinates from Method's and Warcraft Tavern's
-- Forever guides (they agree to within a point or two).
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Shaina Fuller", zone = "Stormwind City, Cathedral Square", map = 1453, x = 53.0, y = 44.8 },
    { side = "alliance", name = "Nissa Firestone", zone = "Ironforge, The Great Forge", map = 1455, x = 55.0, y = 58.4 },
    { side = "alliance", name = "Dannelor", zone = "Darnassus, Craftsmen's Terrace", map = 1457, x = 51.7, y = 12.2 },
    { side = "alliance", name = "Michelle Belle", zone = "Elwynn Forest, Goldshire", map = 1429, x = 43.4, y = 65.6 },
    { side = "alliance", name = "Thamner Pol", zone = "Dun Morogh, Kharanos", map = 1426, x = 47.2, y = 52.6 },
    { side = "alliance", name = "Byancie", zone = "Teldrassil, Dolanaar", map = 1438, x = 55.3, y = 56.9 },
    { side = "horde", name = "Arnok", zone = "Orgrimmar, Valley of Spirits", map = 1454, x = 34.1, y = 84.4 },
    { side = "horde", name = "Mary Edras", zone = "Undercity, Rogues' Quarter", map = 1458, x = 73.3, y = 55.3 },
    { side = "horde", name = "Pand Stonebinder", zone = "Thunder Bluff, Spirit Rise", map = 1456, x = 29.5, y = 21.4 },
    { side = "horde", name = "Rawrk", zone = "Durotar, Razor Hill", map = 1411, x = 54.1, y = 42.0 },
    { side = "horde", name = "Nurse Neela", zone = "Tirisfal Glades, Brill", map = 1420, x = 61.8, y = 52.8 },
    { side = "horde", name = "Vira Younghoof", zone = "Mulgore, Bloodhoof Village", map = 1412, x = 46.1, y = 64.4 },
    { side = "both", name = "Naleeia Tattermend", zone = "Zephras Isle, Shen'dar Village", map = 2521, x = 43.0, y = 46.2 },
  },
  Expert = {
    { side = "alliance", name = "Deneb Walker", zone = "Arathi Highlands, Stromgarde Keep", map = 1417, x = 27.0, y = 58.8,
      note = "He sells the Expert book and the Heavy Silk and Mageweave Bandage manuals (he is a vendor, not a trainer)." },
    { side = "horde", name = "Balai Lok'Wein", zone = "Dustwallow Marsh, Brackenwall Village", map = 1445, x = 36.4, y = 30.4,
      note = "He sells the Expert book and the Heavy Silk and Mageweave Bandage manuals (he is a vendor, not a trainer)." },
  },
  Artisan = {
    { side = "alliance", name = "Doctor Gustaf VanHowzen", zone = "Dustwallow Marsh, Theramore Isle", map = 1445, x = 67.7, y = 48.9,
      note = "Quest Triage: treat 15 wounded patients with the Triage Bandage before 6 die. He also teaches the last three bandages." },
    { side = "horde", name = "Doctor Gregory Victor", zone = "Arathi Highlands, Hammerfall", map = 1417, x = 73.4, y = 36.8,
      note = "Quest Triage: treat 15 wounded patients with the Triage Bandage before 6 die. He also teaches the last three bandages." },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.firstaid = { key = "firstaid", name = "First Aid", id = 129, skillLine = 129, match = "First Aid",
                      total = 300, route = route, training = training, trainers = trainers,
                      accent = { 0.93, 0.50, 0.58 }, icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" }
