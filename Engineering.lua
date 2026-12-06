-- Engineering 1-300 route for WoW Forever.
-- Source: wow-professions.com Forever Engineering guide (spell ids come from its Wowhead links), cross-checked with
-- Wowhead's table, Icy Veins (1-225) and Gfinity. Trainer coordinates are Icy Veins' /mappin points.
-- Engineering is a chain: powders, bolts and tubes made early feed the bombs and sheep later, so the steps say what to keep.
-- makes = what a craft produces, so the shopping list counts each intermediate once. also = a side recipe you craft in the
-- same stretch (the card shows it as an "Also" line and the shopping list counts it).
-- Material counts are read live from the game; "m" is only a fallback. Spell id 0 = found by name in your open window.
local _, LS = ...

for id, name in pairs({
  [2835] = "Rough Stone", [2836] = "Coarse Stone", [2838] = "Heavy Stone", [7912] = "Solid Stone", [12365] = "Dense Stone",
  [2840] = "Copper Bar", [2841] = "Bronze Bar", [2842] = "Silver Bar", [3575] = "Iron Bar", [3859] = "Steel Bar",
  [3860] = "Mithril Bar", [12359] = "Thorium Bar", [2589] = "Linen Cloth", [2592] = "Wool Cloth", [4306] = "Silk Cloth",
  [4338] = "Mageweave Cloth", [14047] = "Runecloth", [2319] = "Medium Leather", [2880] = "Weak Flux", [1206] = "Moss Agate",
  [4357] = "Rough Blasting Powder", [4359] = "Handful of Copper Bolts", [4364] = "Coarse Blasting Powder",
  [4371] = "Bronze Tube", [4375] = "Whirring Bronze Gizmo", [4377] = "Heavy Blasting Powder", [4382] = "Bronze Framework",
  [10505] = "Solid Blasting Powder", [10560] = "Unstable Trigger", [10561] = "Mithril Casing",
}) do LS.ITEM[id] = name end

local route = {
  { 1, 35, 3918, 56, name = "Rough Blasting Powder", makes = 4357, m = { {2835,1} },
    note = "Keep all of it: the Rough Copper Bombs at 56 use 56. Gnomes don't get the old +15 Engineering bonus in WoW Forever." },
  { 35, 55, 3922, 28, name = "Handful of Copper Bolts", makes = 4359, m = { {2840,1} },
    note = "Keep all 28: the bombs use them." },
  { 55, 56, 7430, 1, name = "Arclight Spanner", m = { {2840,6} },
    note = "Keep it, and a Blacksmith Hammer from a vendor, in your bags: later recipes need both as tools." },
  { 56, 75, 3923, 28, name = "Rough Copper Bomb", m = { {2840,1}, {4359,1}, {4357,2}, {2589,1} },
    train = "Journeyman Engineering (character level 10, 5 silver). Go now and learn Coarse Blasting Powder too: you gain no skill points past 75 without it.",
    note = "Do not leave these running while you are away from the keyboard." },
  { 75, 95, 3929, 40, name = "Coarse Blasting Powder", makes = 4364, m = { {2836,1} },
    note = "Keep 33 for the Coarse Dynamite at 95. Stop short of 95? Start the dynamite early." },
  { 95, 100, 3931, 11, name = "Coarse Dynamite", m = { {4364,3}, {2589,1} },
    note = "Yellow, and green from 97. Not at 100 yet? Go on to Silver Contact." },
  { 100, 105, 3973, 5, name = "Silver Contact", m = { {2842,1} },
    alt = { 3934, "Silver Bar too dear? Make 5 Flying Tiger Goggles instead (6 Light Leather and 2 Tigerseye each)." } },
  { 105, 125, 3938, 25, name = "Bronze Tube", makes = 4371, m = { {2841,2}, {2880,1} },
    note = "Keep 10 for the Standard Scopes at 125. Weak Flux comes from an engineering supplies vendor near your trainer. A few points short of 125? Skip the last tubes and start scopes." },
  { 125, 135, 3978, 10, name = "Standard Scope", m = { {4371,1}, {1206,1} },
    also = { { name = "Heavy Blasting Powder", spell = 3945, crafts = 33, makes = 4377, m = { {2838,1} } } },
    note = "Make the 33 Heavy Blasting Powder here too, in any order: it's yellow now and green from 135. Keep all of it: 30 go to the Explosive Sheep at 160 and 3 to the Iron Grenades at 193.",
    alt = { 0, "No Moss Agate, or it is dear? Make the powder first: it gives points until 145." } },
  { 135, 150, 3942, 23, name = "Whirring Bronze Gizmo", makes = 4375, m = { {2841,2}, {2592,1} },
    note = "Yellow the whole way here. Keep 15 for the Explosive Sheep at 160; the rest are spare." },
  { 150, 160, 3953, 15, name = "Bronze Framework", makes = 4382, m = { {2841,2}, {2319,1}, {2592,1} },
    train = "Expert Engineering (character level 20, 50 silver). Learn it BEFORE crafting past 150.",
    note = "Keep all 15 for the sheep. They will probably carry you past 160." },
  { 160, 175, 3955, 15, name = "Explosive Sheep", m = { {4377,2}, {4375,1}, {4382,1}, {2592,2} },
    note = "Plan to be a Goblin Engineer at 200? Keep 5 of the sheep." },
  { 175, 193, 12585, 61, name = "Solid Blasting Powder", makes = 10505, m = { {7912,2} },
    note = "Keep all of it: the Unstable Triggers at 200 and the Hi-Explosive Bombs at 238 use 61. Expert trainers teach this recipe; Journeyman trainers do not." },
  { 193, 195, 12590, 1, name = "Gyromatic Micro-Adjustor", m = { {3859,4} },
    also = { { name = "Iron Grenade", spell = 3962, crafts = 3, m = { {3575,1}, {4377,1}, {4306,1} } } },
    note = "Make the Micro-Adjustor first and keep it: some recipes need it as a tool. Already at 195? Skip the grenades." },
  { 195, 200, 12589, 6, name = "Mithril Tube", m = { {3860,3} },
    note = "At 200 and character level 30 you can pick Gnomish or Goblin Engineering. Gnomish: keep all 6 tubes. Goblin: keep 5 Explosive Sheep." },
  { 200, 215, 12591, 21, name = "Unstable Trigger", makes = 10560, m = { {3860,1}, {4338,1}, {10505,1} },
    train = "Artisan Engineering (character level 35, skill 200, 5 gold). Learn it at 200 and BEFORE crafting past 225: Artisan trainers are in Gadgetzan and Mount Hyjal.",
    note = "Keep 20 for the Hi-Explosive Bombs at 238." },
  { 215, 238, 12599, 40, name = "Mithril Casing", makes = 10561, m = { {3860,3} },
    note = "Skill points stop above 225 until you have Artisan Engineering, so do not go away from the keyboard. Keep all 40." },
  { 238, 250, 12619, 17, name = "Hi-Explosive Bomb", m = { {10561,2}, {10560,1}, {10505,2} },
    note = "Artisan trainers only: Expert trainers do not teach this recipe." },
  { 250, 260, 19788, 44, name = "Dense Blasting Powder", m = { {12365,2} },
    note = "Keep the powder if you plan to make Thorium Grenades later." },
  { 260, 286, 19791, 28, name = "Thorium Widget", m = { {12359,3}, {14047,1} },
    formulaName = "Schematic: Thorium Widget (Sovik in Orgrimmar or Gearcutter Cogspinner in Ironforge). Buy it before 260.",
    alt = { 19790, "PvP realms: Thorium Grenade replaces 10 widgets (schematic from the same vendors; each takes 1 Thorium Widget, 3 Thorium Bar, 3 Dense Blasting Powder, 3 Runecloth)." } },
  { 286, 300, 19795, 15, name = "Thorium Tube", m = { {12359,6} },
    formulaName = "Schematic: Thorium Tube (Xizzer Fizzbolt in Winterspring or Kor'gar in Riverglades). It binds when picked up.",
    alt = { 19800, "Thorium Shells instead: 14 crafts of 2 Thorium Bar and 1 Dense Blasting Powder each. The schematic is a world drop only." },
    note = "Yellow from 295. Make a few more if you do not reach 300." },
}

local training = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 35 },
}

-- map = uiMapID, x/y = percent. Coordinates from Icy Veins' Forever Engineering guide; names agree with Gfinity's list.
local trainers = {
  Journeyman = {
    { side = "alliance", name = "Lilliam Sparkspindle", zone = "Stormwind City, Dwarven District", map = 1453, x = 62.2, y = 30.4 },
    { side = "alliance", name = "Trixie Quikswitch", zone = "Ironforge, Tinker Town", map = 1455, x = 67.8, y = 43.2 },
    { side = "alliance", name = "Finbus Geargrind", zone = "Duskwood, Darkshire", map = 1431, x = 77.4, y = 48.4 },
    { side = "horde", name = "Nogg", zone = "Orgrimmar, Valley of Honor", map = 1454, x = 75.8, y = 25.2 },
    { side = "horde", name = "Franklin Lloyd", zone = "Undercity, Rogues' Quarter", map = 1458, x = 76.0, y = 73.4 },
  },
  Expert = {
    { side = "alliance", name = "Springspindle Fizzlegear", zone = "Ironforge, Tinker Town", map = 1455, x = 68.4, y = 44.0,
      note = "Inside Springspindle's Gadgets." },
    { side = "horde", name = "Roxxik", zone = "Orgrimmar, Valley of Honor", map = 1454, x = 76.0, y = 25.0 },
  },
  Artisan = {
    { side = "both", name = "Buzzek Bracketswing", zone = "Tanaris, Gadgetzan", map = 1446, x = 52.2, y = 27.6,
      note = "Outside the inn, near the mailbox." },
    { side = "both", name = "Kaylaena Springwhisper", zone = "Mount Hyjal", map = 2482, x = 60.2, y = 61.4 },
  },
}

LS.PROFS = LS.PROFS or {}
LS.PROFS.engineering = { key = "engineering", name = "Engineering", id = 202, skillLine = 202, match = "Engineer",
                         total = 300, route = route, training = training, trainers = trainers,
                         accent = { 0.28, 0.76, 0.86 }, icon = "Interface\\Icons\\Trade_Engineering" }
