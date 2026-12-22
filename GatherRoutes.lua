-- Mining, Herbalism, Skinning and Fishing, 1-300, for WoW Forever. These are gathered in the world, not crafted, so their steps say
-- what to gather and where instead of what to make (Gather.lua turns them into the card).
-- Sources, checked 2026-12-22: the WoW Forever guides by wow-professions.com, Icy Veins, Method and Warcraft Tavern; ore, herb and
-- smelting skill levels from Warcraft Wiki's Forever mining and herbalism pages. Where a guide disagrees, the step or trainer says so.
-- Step: { fromSkill, toSkill, name=, targets={{itemID, skill, yellowAt, greenAt, greyAt, name=}}, zones={...}, note=, train= }
--   zones: Z(zone, text, side, opts). text = beast levels or what's there. A zone is listed when at least two of the guides name it
--   for that skill; one = true marks a zone only one of them names, and the panel says so.
--   loot = items your own proven spots are looked up by (default: the targets).
local _, LS = ...

local A, H = "alliance", "horde"
local function Z(zone, text, side, opts)
  local z = opts or {}
  z.zone, z.text, z.side = zone, text, side
  return z
end
-- the same people teach every rank, except the starting-area trainers, who only teach the first
local function Ranks(full, junior)
  local first = {}
  for _, t in ipairs(junior or {}) do first[#first + 1] = t end
  for _, t in ipairs(full) do first[#first + 1] = t end
  return { Apprentice = first, Journeyman = full, Expert = full, Artisan = full }
end
local function TR(side, name, zone, map, x, y) return { side = side, name = name, zone = zone, map = map, x = x, y = y } end

for id, name in pairs({
  [2770] = "Copper Ore", [2771] = "Tin Ore", [2775] = "Silver Ore", [2772] = "Iron Ore", [2776] = "Gold Ore", [3858] = "Mithril Ore",
  [7911] = "Truesilver Ore", [10620] = "Thorium Ore",
  [2447] = "Peacebloom", [765] = "Silverleaf", [2449] = "Earthroot", [785] = "Mageroyal", [2450] = "Briarthorn", [3820] = "Stranglekelp",
  [2453] = "Bruiseweed", [3355] = "Wild Steelbloom", [3356] = "Kingsblood", [3357] = "Liferoot", [3818] = "Fadeleaf", [3821] = "Goldthorn",
  [3358] = "Khadgar's Whisker", [8838] = "Sungrass", [8845] = "Ghost Mushroom", [8846] = "Gromsblood", [13464] = "Golden Sansam",
  [13463] = "Dreamfoil", [13465] = "Mountain Silversage", [13466] = "Plaguebloom",
  [6529] = "Shiny Bauble", [6530] = "Nightcrawlers", [6532] = "Bright Baubles",
  [2901] = "Mining Pick", [7005] = "Skinning Knife", [6256] = "Fishing Pole",
}) do LS.ITEM[id] = LS.ITEM[id] or name end

LS.PROFS = LS.PROFS or {}
local RANKS = {
  { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 1 },
  { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 1 },
  { rank = "Artisan",    minSkill = 200, capSkill = 225, minLevel = 1 },
}

-- Mining ------------------------------------------------------------------------------------------------------------------
local COPPER, TIN, SILVER = { 2770, 1, 25, 50, 100, name = "Copper Vein" }, { 2771, 65, 90, 115, 165, name = "Tin Vein" }, { 2775, 75, 100, 125, 175, name = "Silver Vein" }
local IRON, GOLD = { 2772, 125, 150, 175, 225, name = "Iron Deposit" }, { 2776, 155, name = "Gold Vein" }
local MITHRIL, TRUESILVER = { 3858, 175, 200, 225, 275, name = "Mithril Deposit" }, { 7911, 230, 255, 280, 330, name = "Truesilver Deposit" }
local THORIUM, RICH = { 10620, 245, 270, 295, 345, name = "Small Thorium Vein" }, { 10620, 275, 300, 325, 375, name = "Rich Thorium Vein" }

LS.PROFS.mining = {
  key = "mining", name = "Mining", id = 186, skillLine = 186, match = "Mining", total = 300, gather = "mine", tool = 2901, track = 2580, trackName = "Find Minerals",
  accent = { 0.80, 0.62, 0.42 }, icon = "Interface\\Icons\\Trade_Mining", training = RANKS,
  -- what smelting gives points for: { name, learn, yellow, green, grey }
  smelt = { { "Copper Bar", 1, 25, 47, 70 }, { "Tin Bar", 65, 65, 65, 75 }, { "Bronze Bar", 65, 65, 90, 115 }, { "Silver Bar", 75, 100, 112, 125 },
            { "Iron Bar", 125, 130, 135, 140 }, { "Gold Bar", 155, 170, 177, 185 } },
  route = {
    { 1, 65, name = "Copper Vein", targets = { COPPER },
      zones = { Z("Elwynn Forest", nil, A), Z("Dun Morogh", nil, A), Z("Durotar", nil, H), Z("Mulgore", nil, H), Z("Tirisfal Glades", nil, H), Z("Zephras Isle") },
      train = "Journeyman Mining from any Mining trainer outside the starting areas (skill 50). Learn it before you leave: you gain nothing past 75 without it.",
      note = "Smelt the ore at a forge as you go: it gives points too, until 70." },
    { 65, 125, name = "Tin Vein", targets = { TIN, SILVER },
      zones = { Z("Wetlands", nil, A), Z("Redridge Mountains", nil, A), Z("Hillsbrad Foothills", nil, H), Z("The Barrens", nil, H), Z("Ashenvale") },
      note = "Silver veins are rarer and appear in the same zones as tin. Mine every one you see from skill 75." },
    { 125, 175, name = "Iron Deposit", targets = { IRON, GOLD },
      zones = { Z("Thousand Needles"), Z("Riverglades"), Z("Arathi Highlands"), Z("Desolace") },
      train = "Expert Mining from any Mining trainer outside the starting areas (skill 125). You gain nothing past 150 without it.",
      note = "Low level? Thousand Needles is the easiest of these. Riverglades suits a higher level or a mount." },
    { 175, 245, name = "Mithril Deposit", targets = { MITHRIL, TRUESILVER },
      zones = { Z("The Hinterlands"), Z("Tanaris"), Z("Badlands") },
      train = "Artisan Mining from any Mining trainer outside the starting areas (skill 200). You gain nothing past 225 without it. Pikkle in Gadgetzan, Tanaris, teaches it.",
      note = "In Tanaris, stay out of the caves until you're near level 60." },
    { 245, 275, name = "Small Thorium Vein", targets = { THORIUM, MITHRIL, TRUESILVER },
      zones = { Z("Un'Goro Crater"), Z("Felwood"), Z("Burning Steppes") } },
    { 275, 300, name = "Rich Thorium Vein", targets = { RICH, THORIUM, TRUESILVER },
      zones = { Z("Un'Goro Crater"), Z("Eastern Plaguelands"), Z("Winterspring"), Z("Burning Steppes") } },
  },
  trainers = Ranks({
    TR(A, "Gelman Stonehand", "Stormwind City, Dwarven District", 1453, 59.1, 37.7),
    TR(A, "Geofram Bouldertoe", "Ironforge, The Great Forge", 1455, 50.3, 28.0),
    TR(A, "Yarr Hammerstone", "Dun Morogh, Steelgrill's Depot", 1426, 50.0, 50.4),
    TR(A, "Dank Drizzlecut", "Dun Morogh, Gol'Bolar Quarry", 1426, 69.1, 55.5),
    TR(A, "Brock Stoneseeker", "Loch Modan, Thelsamar", 1432, 37.2, 46.9),
    TR(A, "Kurdram Stonehammer", "Darkshore, Auberdine", 1439, 38.2, 41.0),
    TR(A, "Matt Johnson", "Duskwood, Darkshire", 1431, 74.0, 49.6),
    TR(H, "Makaru", "Orgrimmar, Valley of Honor", 1454, 73.0, 27.0),
    TR(H, "Brom Killian", "Undercity, The War Quarter", 1458, 55.9, 36.0),
    TR(H, "Brek Stonehoof", "Thunder Bluff, Middle Rise", 1456, 34.5, 57.5),
    TR(H, "Krunn", "Durotar, Razor Hill", 1411, 51.8, 40.7),
    TR(H, "Johan Focht", "Silverpine Forest, The Sepulcher", 1421, 43.3, 40.6),
    TR("both", "Messana Crestwind", "Zephras Isle, Shen'dar Village", 2521, 44.7, 44.5),
    TR("both", "Halavuul Cragwind", "Zephras Isle, Valanaar", 2521, 65.4, 80.4),
    TR("both", "Grungle", "Riverglades, Powderfuse Port", 2548, 77.7, 51.9),
    TR("both", "Pikkle", "Tanaris, Gadgetzan", 1446, 51.0, 28.0),
  }, {
    TR(A, "Kelsey Fargo", "Elwynn Forest, Northshire", 1429, 47.1, 32.3),
    TR(A, "Sally Swiftwrench", "Dun Morogh, Coldridge Valley", 1426, 28.7, 67.8),
    TR(A, "Fanorran Stilloak", "Teldrassil, Shadowglen", 1438, 58.2, 41.3),
    TR(H, "Norzsh", "Durotar, Valley of Trials", 1411, 40.5, 68.0),
    TR(H, "Vartha Rockmane", "Mulgore, Red Cloud Mesa", 1412, 44.2, 78.2),
    TR(H, "Walter Mason", "Tirisfal Glades, Deathknell", 1420, 32.3, 65.7),
  }),
}

-- Herbalism ---------------------------------------------------------------------------------------------------------------
local HERB = {
  peace = { 2447, 1, 25, 65, 100 }, silver = { 765, 1, 25, 65, 100 }, earth = { 2449, 15, 40, 80, 115 }, mage = { 785, 50, 75, 115, 150 },
  briar = { 2450, 70, 95, 135, 170 }, kelp = { 3820, 85, 110, 150, 185 }, bruise = { 2453, 100, 125, 165, 200 }, steel = { 3355, 115, 140, 180, 215 },
  king = { 3356, 125, 150, 190, 225 }, life = { 3357, 150, 175, 215, 250 }, fade = { 3818, 160, 185, 225, 260 }, gold = { 3821, 170, 195, 235, 270 },
  khadgar = { 3358, 185, 210, 250, 285 }, fire = { 4625, 205, 230, 270, 305 }, lotus = { 8831, 210, 235, 275, 310 }, sun = { 8838, 230, 255, 295, 330 },
  ghost = { 8845, 245, 270, 310, 345 }, groms = { 8846, 250, 275, 315, 350 }, sansam = { 13464, 260, 285, 325, 360 }, dream = { 13463, 270, 290, 340, 370 },
  sage = { 13465, 280, 305, 345, 380 }, plague = { 13466, 285, 310, 350, 385 },
}
LS.PROFS.herbalism = {
  key = "herbalism", name = "Herbalism", id = 182, skillLine = 182, match = "Herbalism", total = 300, gather = "pick", track = 2383, trackName = "Find Herbs",
  accent = { 0.45, 0.78, 0.42 }, icon = "Interface\\Icons\\Trade_Herbalism", training = RANKS,
  route = {
    { 1, 70, name = "Peacebloom, Silverleaf and Earthroot", targets = { HERB.peace, HERB.silver, HERB.earth, HERB.mage },
      zones = { Z("Elwynn Forest", nil, A), Z("Dun Morogh", nil, A), Z("Teldrassil", nil, A), Z("Durotar", nil, H), Z("Mulgore", nil, H), Z("Tirisfal Glades", nil, H), Z("Zephras Isle") },
      train = "Journeyman Herbalism from any Herbalism trainer outside the starting areas (skill 50). Learn it before you leave: you gain nothing past 75 without it.",
      note = "Silverleaf grows by trees, Peacebloom in the open, Earthroot on hills." },
    { 70, 115, name = "Briarthorn and Mageroyal", targets = { HERB.briar, HERB.mage, HERB.kelp, HERB.bruise },
      zones = { Z("Loch Modan", nil, A), Z("Darkshore", nil, A), Z("Silverpine Forest", nil, H), Z("The Barrens", nil, H) },
      note = "Stranglekelp grows under water, along coasts." },
    { 115, 170, name = "Wild Steelbloom and Kingsblood", targets = { HERB.steel, HERB.king, HERB.life, HERB.bruise },
      zones = { Z("Hillsbrad Foothills"), Z("Stonetalon Mountains"), Z("Wetlands", nil, A) },
      train = "Expert Herbalism from any Herbalism trainer outside the starting areas (skill 125). You gain nothing past 150 without it.",
      note = "Steelbloom grows on hillsides and cliffs, Liferoot by water." },
    { 170, 205, name = "Goldthorn and Khadgar's Whisker", targets = { HERB.gold, HERB.khadgar, HERB.fade, HERB.life },
      zones = { Z("Stranglethorn Vale"), Z("Arathi Highlands") },
      train = "Artisan Herbalism from any Herbalism trainer outside the starting areas (skill 200). Learn it before you leave for Tanaris or Searing Gorge: neither has a trainer." },
    { 205, 230, name = "Firebloom and Purple Lotus", targets = { HERB.fire, HERB.lotus },
      zones = { Z("Tanaris"), Z("Searing Gorge") }, note = "Purple Lotus grows near ruins, Firebloom on open sand and ash." },
    { 230, 270, name = "Sungrass and Golden Sansam", targets = { HERB.sun, HERB.sansam, HERB.lotus, HERB.ghost },
      zones = { Z("The Hinterlands"), Z("Feralas") }, note = "Ghost Mushroom only grows in caves in the Hinterlands." },
    { 270, 300, name = "Dreamfoil and Mountain Silversage", targets = { HERB.dream, HERB.sage, HERB.plague, HERB.sansam, HERB.groms },
      zones = { Z("Felwood"), Z("Eastern Plaguelands", nil, nil, { one = true }) } },
  },
  trainers = Ranks({
    TR(A, "Tannysa", "Stormwind City, Mage Quarter", 1453, 54.5, 83.9),
    TR(A, "Reyna Stonebranch", "Ironforge, The Great Forge", 1455, 55.6, 58.0),
    TR(A, "Firodren Mooncaller", "Darnassus, Temple Gardens", 1457, 47.9, 68.6),
    TR(A, "Herbalist Pomeroy", "Elwynn Forest, outside Stormwind", 1429, 39.9, 48.3),
    TR(A, "Malorne Bladeleaf", "Teldrassil, Dolanaar", 1438, 57.7, 60.6),
    TR(A, "Kali Healtouch", "Loch Modan, Thelsamar", 1432, 36.6, 48.4),
    TR(A, "Alma Jainrose", "Redridge Mountains, Lakeshire", 1433, 16.8, 46.8),
    TR(A, "Cylania Rootstalker", "Ashenvale, Silverwind Refuge", 1440, 50.6, 67.0),
    TR(A, "Brant Jasperbloom", "Dustwallow Marsh, Theramore Isle", 1445, 64.1, 47.5),
    TR(H, "Jandi", "Orgrimmar, The Drag", 1454, 55.6, 40.0),
    TR(H, "Martha Alliestar", "Undercity, The Apothecarium", 1458, 54.8, 50.1),
    TR(H, "Komin Winterhoof", "Thunder Bluff, Middle Rise", 1456, 49.7, 39.6),
    TR(H, "Mishiki", "Durotar, Sen'jin Village", 1411, 55.4, 75.1),
    TR(H, "Faruza", "Tirisfal Glades, Brill", 1420, 59.9, 52.1),
    TR(H, "Aranae Venomblood", "Hillsbrad Foothills, Tarren Mill", 1424, 61.8, 19.7),
    TR(H, "Angrun", "Stranglethorn Vale, Grom'gol Base Camp", 1434, 32.2, 27.6),
    TR(H, "Ruw", "Feralas, Camp Mojache", 1444, 76.0, 43.4),
    TR("both", "Halassa Fernbreeze", "Zephras Isle, Shen'dar Village", 2521, 43.1, 43.5),
    TR("both", "Syriel Nightrain", "Zephras Isle, Valanaar", 2521, 57.9, 75.5),
    TR("both", "Flora Silverwind", "Stranglethorn Vale, Booty Bay", 1434, 27.6, 77.8),
  }, {
    TR(A, "Nancy Songflower", "Elwynn Forest, Northshire", 1429, 52.4, 43.8),
    TR(A, "Emrys Flintbeard", "Dun Morogh, Coldridge Valley", 1426, 28.8, 66.7),
    TR(A, "Eleyna Duskbreeze", "Teldrassil, Shadowglen", 1438, 59.8, 41.3),
    TR(H, "Zor'la", "Durotar, Valley of Trials", 1411, 42.7, 67.4),
    TR(H, "Garan Sunstrider", "Mulgore, Red Cloud Mesa", 1412, 44.2, 77.8),
    TR(H, "Florence Nightshade", "Tirisfal Glades, Deathknell", 1420, 32.4, 65.2),
  }),
}

-- Skinning ----------------------------------------------------------------------------------------------------------------
-- What you can skin depends on the beast's level (LS.SkinLevel in Gather.lua), so these steps list beasts instead of nodes.
LS.PROFS.skinning = {
  key = "skinning", name = "Skinning", id = 393, skillLine = 393, match = "Skinning", total = 300, gather = "skin", tool = 7005,
  accent = { 0.82, 0.55, 0.38 }, icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", training = RANKS,
  route = {
    { 1, 75, name = "Starting-zone beasts", loot = { 2934, 2318 },
      zones = { Z("Elwynn Forest", "wolves, boars", A), Z("Dun Morogh", "wolves, boars, bears", A), Z("Teldrassil", "boars, nightsabers", A),
                Z("Durotar", "boars, scorpids", H), Z("Mulgore", "plainstriders, wolves", H), Z("Tirisfal Glades", "darkhounds, bats", H), Z("Zephras Isle") },
      train = "Journeyman Skinning from any Skinning trainer outside the starting areas (skill 50). Learn it before you leave: you gain nothing past 75 without it.",
      note = "Any beast up to level 10 can be skinned at skill 1." },
    { 75, 125, name = "Beasts of level 16 to 22", loot = { 2318, 783, 2319 },
      zones = { Z("Loch Modan", "boars, bears, 16-17", A), Z("Darkshore", "bears, moonstalkers", A), Z("The Barrens", "raptors, zhevra, 16-18", H) },
      note = "The Barrens: the raptor camp west of Northwatch Hold." },
    { 125, 150, name = "Beasts of level 22 to 27", loot = { 2319, 4232 },
      zones = { Z("Wetlands", "raptors, 25-27"), Z("Hillsbrad Foothills", "bears, lions, 22-24"), Z("The Barrens", "raptors, zhevra", H) },
      train = "Expert Skinning from any Skinning trainer outside the starting areas (skill 125). You gain nothing past 150 without it.",
      note = "Wetlands: the raptors at Whelgar's Excavation Site." },
    { 150, 185, name = "Beasts of level 28 to 36", loot = { 2319, 4232, 4234 },
      zones = { Z("Thousand Needles", "wyverns, basilisks, 28-34"), Z("Arathi Highlands", "raptors, striders, 30-36"), Z("Duskwood", "worgen, 26-29", A) },
      note = "Thousand Needles: Highperch wyverns in the west, or the Shimmering Flats basilisks and tortoises." },
    { 185, 225, name = "Beasts of level 37 to 45", loot = { 4234, 4235, 4304 },
      zones = { Z("Stranglethorn Vale", "raptors, panthers, 37-41"), Z("Dustwallow Marsh", "raptors, crocolisks, 37-39"), Z("Badlands", "coyotes, 37-40") },
      train = "Artisan Skinning from any Skinning trainer outside the starting areas (skill 200). You gain nothing past 225 without it." },
    { 225, 250, name = "Beasts of level 43 to 48", loot = { 4304 },
      zones = { Z("Feralas", "yetis, hippogryphs, 43-47"), Z("Tanaris", "hyenas, 45-48") },
      note = "Feralas: the yeti cave at Feral Scar Vale, then the hippogryphs south of it." },
    { 250, 275, name = "Beasts of level 48 to 52", loot = { 4304, 8170 },
      zones = { Z("Un'Goro Crater", "raptors, 48-51"), Z("Felwood", "bears, wolves, 50-52") } },
    { 275, 300, name = "Beasts of level 52 to 60", loot = { 8170 },
      zones = { Z("Un'Goro Crater", "dinosaurs, 52-55"), Z("Winterspring", "frostsabers, 55-58"), Z("Western Plaguelands", "wolves, bears, 55-56") } },
  },
  trainers = Ranks({
    TR(A, "Maris Granger", "Stormwind City, Old Town", 1453, 72.3, 62.3),
    TR(A, "Balthus Stoneflayer", "Ironforge, The Great Forge", 1455, 39.6, 32.8),
    TR(A, "Eladriel", "Darnassus, Craftsmen's Terrace", 1457, 64.2, 21.7),
    TR(A, "Helene Peltskinner", "Elwynn Forest, Goldshire", 1429, 46.3, 62.2),
    TR(A, "Radnaal Maneweaver", "Teldrassil, outside Darnassus", 1438, 42.1, 50.0),
    TR(A, "Jayla", "Ashenvale, Silverwind Refuge", 1440, 50.1, 67.2),
    TR(A, "Wilma Ranthal", "Redridge Mountains, Shalewind Canyon", 1433, 83.6, 71.1),
    TR(H, "Thuwd", "Orgrimmar, The Drag", 1454, 63.1, 45.3),
    TR(H, "Killian Hagey", "Undercity, Rogues' Quarter", 1458, 71.0, 59.5),
    TR(H, "Mooranta", "Thunder Bluff, Middle Rise", 1456, 44.7, 43.3),
    TR(H, "Yonn Deepcut", "Mulgore, Bloodhoof Village", 1412, 45.0, 61.4),
    TR(H, "Rand Rhobart", "Tirisfal Glades, camp near Undercity", 1420, 65.6, 60.1),
    TR(H, "Dranh", "The Barrens, Camp Taurajo", 1413, 45.1, 59.0),
    TR(H, "Malux", "Desolace, Shadowprey Village", 1443, 23.2, 69.8),
    TR(H, "Kulleg Stonehorn", "Feralas, Camp Mojache", 1444, 74.4, 43.0),
    TR("both", "Mendalass Tattermend", "Zephras Isle, Shen'dar Village", 2521, 43.2, 43.4),
    TR("both", "Ishlee Breezewhisper", "Zephras Isle, Valanaar", 2521, 59.6, 75.9),
  }, {
    TR(A, "Riley Peltskinner", "Elwynn Forest, Northshire", 1429, 47.0, 39.8),
    TR(A, "Brighid Stormflayer", "Dun Morogh, Coldridge Valley", 1426, 29.2, 67.7),
    TR(A, "Terunne Bearshaper", "Teldrassil, Shadowglen", 1438, 59.4, 38.7),
    TR(H, "Kagil", "Durotar, Valley of Trials", 1411, 40.8, 68.0),
    TR(H, "Nawka Wildsong", "Mulgore, Red Cloud Mesa", 1412, 44.8, 76.8),
    TR(H, "Margaret Weaver", "Tirisfal Glades, Deathknell", 1420, 32.6, 65.7),
  }),
}

-- Fishing -----------------------------------------------------------------------------------------------------------------
-- sure = the skill (with lure and pole) from which no fish gets away in the step's waters.
local FISHERS = {
  TR(A, "Arnold Leland", "Stormwind City, Trade District", 1453, 55.1, 69.6),
  TR(A, "Grimnur Stonebrand", "Ironforge, The Forlorn Cavern", 1455, 48.5, 6.2),
  TR(A, "Astaia", "Darnassus, Temple Gardens", 1457, 47.5, 56.5),
  TR(A, "Lee Brown", "Elwynn Forest, Crystal Lake", 1429, 47.6, 62.3),
  TR(A, "Paxton Ganter", "Dun Morogh, Iceflow Lake", 1426, 35.6, 40.4),
  TR(A, "Androl Oakhand", "Teldrassil, Rut'theran Village", 1438, 55.8, 93.5),
  TR(A, "Warg Deepwater", "Loch Modan, The Loch", 1432, 40.5, 39.4),
  TR(H, "Lumak", "Orgrimmar, Valley of Honor", 1454, 69.7, 29.3),
  TR(H, "Armand Cromwell", "Undercity, The Magic Quarter", 1458, 81.0, 29.5),
  TR(H, "Kah Mistrunner", "Thunder Bluff, Middle Rise", 1456, 56.4, 47.6),
  TR(H, "Lau'Tiki", "Durotar, Sen'jin coast", 1411, 53.2, 81.5),
  TR(H, "Uthan Stillwater", "Mulgore, Stonebull Lake", 1412, 44.2, 63.9),
  TR(H, "Clyde Kellen", "Tirisfal Glades, Brightwater Lake", 1420, 67.1, 51.0),
  TR("both", "Fenn Fairweather", "Zephras Isle, Shen'dar Village", 2521, 45.0, 48.4),
  TR("both", "Baelann Swiftcurrent", "Zephras Isle, Valanaar", 2521, 63.2, 75.7),
  TR("both", "Myizz Luckycatch", "Stranglethorn Vale, Booty Bay", 1434, 27.5, 77.2),
}
local fisherJ = {}
for _, t in ipairs(FISHERS) do
  local c = {}
  for k, v in pairs(t) do c[k] = v end
  c.note = "Most guides say level 10 is needed; one says any level. Ask if you're lower."
  fisherJ[#fisherJ + 1] = c
end
LS.PROFS.fishing = {
  key = "fishing", name = "Fishing", id = 356, skillLine = 356, match = "Fishing", total = 300, gather = "fish", tool = 6256,
  accent = { 0.35, 0.66, 0.90 }, icon = "Interface\\Icons\\Trade_Fishing",
  -- { itemID, bonus, base skill needed }; each lasts 10 minutes
  lures = { { 6529, 25, 1 }, { 6530, 50, 50 }, { 6532, 75, 100 } },
  training = {
    { rank = "Journeyman", minSkill = 50,  capSkill = 75,  minLevel = 10 },
    { rank = "Expert",     minSkill = 125, capSkill = 150, minLevel = 20, how = "Buy and read Expert Fishing - The Bass and You" },
    { rank = "Artisan",    minSkill = 225, capSkill = 225, minLevel = 35, how = "Do the quest Nat Pagle, Angler Extreme" },
  },
  route = {
    { 1, 75, name = "Starting-zone waters", sure = 25, loot = { 6291 },
      zones = { Z("Elwynn Forest", "Crystal Lake", A), Z("Dun Morogh", "Iceflow Lake", A), Z("Teldrassil", nil, A),
                Z("Durotar", "Sen'jin coast", H), Z("Mulgore", "Stonebull Lake", H), Z("Tirisfal Glades", "Brightwater Lake", H), Z("Zephras Isle") },
      train = "Journeyman Fishing from any Fishing trainer (skill 50). You gain nothing past 75 without it.",
      note = "Fish in a starting zone, not in a city: city fish get away more at low skill." },
    { 75, 150, name = "Cities and low-level zones", sure = 75, loot = { 6291, 6289 },
      zones = { Z("Stormwind City", "canals", A), Z("Loch Modan", nil, A), Z("Darkshore", nil, A), Z("Orgrimmar", nil, H), Z("The Barrens", nil, H), Z("Silverpine Forest", nil, H) },
      train = "Expert Fishing (skill 125) is a book, Expert Fishing - The Bass and You, from Old Man Heming in Booty Bay, or the auction house. You gain nothing past 150 without it.",
      note = "No fish gets away here, so you need no lure." },
    { 150, 225, name = "Dustwallow Marsh and zones like it", sure = 225, loot = { 6308, 6359, 4603 },
      zones = { Z("Dustwallow Marsh"), Z("Stranglethorn Vale"), Z("Desolace"), Z("Swamp of Sorrows") },
      train = "Artisan Fishing is Nat Pagle's quest (skill 225, level 35), on the island southwest of Theramore in Dustwallow Marsh.",
      note = "Dustwallow Marsh puts you next to Nat Pagle for the Artisan quest at 225." },
    { 225, 300, name = "Feralas, Tanaris and zones like them", sure = 300, loot = { 4603, 6359, 13422, 13759 },
      zones = { Z("Feralas"), Z("Tanaris"), Z("The Hinterlands"), Z("Un'Goro Crater") },
      note = "Keep a Bright Bauble on your pole until your skill is close to 300." },
  },
  trainers = {
    Apprentice = FISHERS, Journeyman = fisherJ,
    Expert = { { side = "both", name = "Old Man Heming", zone = "Stranglethorn Vale, Booty Bay", map = 1434, x = 27.4, y = 77.0,
      note = "He sells the book (he is a vendor). It's on the auction house too. Most guides say level 20 is needed; one says any level." } },
    Artisan = { { side = "both", name = "Nat Pagle", zone = "Dustwallow Marsh, island southwest of Theramore", map = 1445, x = 58.6, y = 60.0,
      note = "Catch one of each and bring them back: Feralas Ahi (Verdantis River, Feralas), Sar'theris Striker (Sar'theris Strand, Desolace), Savage Coast Blue Sailfin (Savage Coast, Stranglethorn Vale) and Misty Reed Mahi Mahi (Misty Reed Strand, Swamp of Sorrows). Bring Bright Baubles for Feralas." } },
  },
}
