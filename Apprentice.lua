-- Who teaches the first rank of each crafting profession (the profession files have the later ranks; GatherRoutes.lua has gathering's).
-- Apprentice and Journeyman trainers are different people in WoW Forever, except for Cooking and First Aid, whose trainers teach both.
-- Sources, checked 2026-12-23: names, places and /mappin coordinates from Icy Veins' WoW Forever leveling guides, names cross-checked
-- with Warcraft Tavern's trainer list. No character level is needed for this rank. map = uiMapID, x/y = percent.
local _, LS = ...

local function TR(side, name, zone, map, x, y) return { side = side, name = name, zone = zone, map = map, x = x, y = y } end
local A, H, B = "alliance", "horde", "both"

local APPRENTICE = {
  alchemy = {
    TR(A, "Tel'Athir", "Stormwind City, Mage Quarter", 1453, 55.5, 85.6),
    TR(A, "Vosur Brakthel", "Ironforge, Tinker Town", 1455, 66.3, 55.7),
    TR(A, "Milla Fairancora", "Darnassus, Craftsmen's Terrace", 1457, 55.4, 22.7),
    TR(A, "Alchemist Mallory", "Elwynn Forest, hills north of Stormwind", 1429, 39.8, 48.6),
    TR(A, "Cyndra Kindwhisper", "Teldrassil, Dolanaar", 1438, 57.6, 60.6),
    TR(A, "Ghak Healtouch", "Loch Modan, Thelsamar", 1432, 37.1, 49.4),
    TR(H, "Whuut", "Orgrimmar, The Drag", 1454, 55.8, 32.9),
    TR(H, "Doctor Martin Felben", "Undercity, The Apothecarium", 1458, 46.6, 74.1),
    TR(H, "Kray", "Thunder Bluff, Middle Rise", 1456, 47.0, 34.6),
    TR(H, "Carolai Anise", "Tirisfal Glades, Brill", 1420, 59.4, 52.2),
    TR(H, "Miao'zan", "Durotar, Sen'jin Village", 1411, 55.4, 74.0),
    TR(B, "Nyassa Swiftdraught", "Zephras Isle, Shen'dar Village", 2521, 43.8, 43.6),
    TR(B, "Valiena Swiftgale", "Zephras Isle, Valanaar", 2521, 59.2, 76.2),
  },
  blacksmithing = {
    TR(A, "Dane Lindgren", "Stormwind City, Dwarven District", 1453, 64.1, 37.0),
    TR(A, "Groum Stonebeard", "Ironforge, The Great Forge", 1455, 52.3, 41.9),
    TR(A, "Smith Argus", "Elwynn Forest, Goldshire", 1429, 41.7, 65.5),
    TR(A, "Tognus Flintfire", "Dun Morogh, Kharanos", 1426, 45.3, 51.9),
    TR(A, "Delfrum Flintbeard", "Darkshore, Auberdine", 1439, 38.2, 40.9),
    TR(H, "Ug'thok", "Orgrimmar, Valley of Honor", 1454, 80.8, 23.7),
    TR(H, "Basil Frye", "Undercity, War Quarter", 1458, 60.2, 29.1),
    TR(H, "Thrag Stonehoof", "Thunder Bluff, Lower Rise", 1456, 39.4, 56.7),
    TR(H, "Dwukk", "Durotar, Razor Hill", 1411, 52.0, 40.7),
    TR(H, "Guillaume Sorouy", "Silverpine Forest, The Sepulcher", 1421, 43.2, 41.1),
    TR(B, "Aedi Thriceforged", "Zephras Isle, Shen'dar Village", 2521, 44.8, 44.4),
  },
  enchanting = {
    TR(A, "Betty Quin", "Stormwind City, Mage Quarter", 1453, 43.2, 63.8),
    TR(A, "Thonys Pillarstone", "Ironforge, The Great Forge", 1455, 60.6, 44.2),
    TR(A, "Lalina Summermoon", "Darnassus, Craftsmen's Terrace", 1457, 59.6, 12.6),
    TR(A, "Alanna Raveneye", "Teldrassil, Oracle Glade", 1438, 36.8, 34.2),
    TR(H, "Jhag", "Orgrimmar, The Drag", 1454, 53.6, 38.2),
    TR(H, "Malcomb Wynn", "Undercity, The Apothecarium", 1458, 62.6, 60.4),
    TR(H, "Mot Dawnstrider", "Thunder Bluff", 1456, 45.0, 38.4),
    TR(H, "Vance Undergloom", "Tirisfal Glades, Brill", 1420, 61.6, 51.6),
    TR(H, "Pa'zula", "Durotar, Sen'jin Village", 1411, 56.4, 73.6),
    TR(B, "Nasalanna Windsinger", "Zephras Isle, Shen'dar Village", 2521, 43.2, 43.2),
    TR(B, "Eaysaa Brightgust", "Zephras Isle, Valanaar", 2521, 59.2, 76.2),
  },
  engineering = {
    TR(A, "Sprite Jumpsprocket", "Stormwind City, Dwarven District", 1453, 61.8, 30.8),
    TR(A, "Jemma Quikswitch", "Ironforge, Tinker Town", 1455, 67.8, 43.8),
    TR(A, "Bronk Guzzlegear", "Dun Morogh, Steelgrill's Depot", 1426, 50.2, 50.4),
    TR(A, "Jenna Lemkenilli", "Darkshore, Auberdine", 1439, 38.2, 41.0),
    TR(A, "Deek Fizzlebizz", "Loch Modan, Stonewrought Dam", 1432, 45.8, 13.6),
    TR(H, "Thund", "Orgrimmar, Valley of Honor", 1454, 75.8, 24.6),
    TR(H, "Graham Van Talen", "Undercity, Rogues' Quarter", 1458, 75.6, 73.2),
    TR(H, "Mukdrak", "Durotar, Razor Hill", 1411, 52.2, 40.8),
    TR(H, "Twizwick Sprocketgrind", "Mulgore, Venture Co. Mine", 1412, 61.8, 31.4),
    TR(B, "Tinkerwiz", "The Barrens, Ratchet", 1413, 62.6, 36.2),
    TR(B, "Strange Hermit", "Zephras Isle, Shadowgale Forest", 2521, 54.0, 39.0),
  },
  leatherworking = {
    TR(A, "Randal Worth", "Stormwind City, Old Town", 1453, 67.4, 49.4),
    TR(A, "Gretta Finespindle", "Ironforge, The Great Forge", 1455, 39.0, 32.4),
    TR(A, "Darianna", "Darnassus, Craftsmen's Terrace", 1457, 64.4, 21.2),
    TR(A, "Adele Fielder", "Elwynn Forest, Goldshire", 1429, 46.4, 62.2),
    TR(A, "Nadyia Maneweaver", "Teldrassil, outside Darnassus", 1438, 41.8, 49.4),
    TR(H, "Kamari", "Orgrimmar, The Drag", 1454, 63.0, 45.0),
    TR(H, "Dan Golthas", "Undercity, Rogues' Quarter", 1458, 70.4, 58.4),
    TR(H, "Mak", "Thunder Bluff, Middle Rise", 1456, 42.2, 43.2),
    TR(H, "Chaw Stronghide", "Mulgore, Bloodhoof Village", 1412, 45.0, 61.4),
    TR(H, "Shelene Rhobart", "Tirisfal Glades, east of Brill", 1420, 65.4, 60.0),
    TR(B, "Indari Sunseam", "Zephras Isle, Shen'dar Village", 2521, 44.6, 44.4),
  },
  tailoring = {
    TR(A, "Lawrence Schneider", "Stormwind City, Mage Quarter", 1453, 43.6, 73.8),
    TR(A, "Uthrar Threx", "Ironforge, The Great Forge", 1455, 43.6, 28.2),
    TR(A, "Trianna", "Darnassus, Craftsmen's Terrace", 1457, 63.6, 21.6),
    TR(A, "Eldrin", "Elwynn Forest, Eastvale Logging Camp", 1429, 79.2, 69.0),
    TR(A, "Grondal Moonbreeze", "Darkshore, Auberdine", 1439, 38.2, 40.6),
    TR(H, "Snang", "Orgrimmar, The Drag", 1454, 63.0, 49.6),
    TR(H, "Victor Ward", "Undercity, Magic Quarter", 1458, 70.2, 29.6),
    TR(H, "Vhan", "Thunder Bluff, Central Bluff", 1456, 44.0, 44.6),
    TR(H, "Bowen Brisboise", "Tirisfal Glades, Cold Hearth Manor", 1420, 52.6, 55.6),
    TR(H, "Kil'hala", "The Barrens, The Crossroads", 1413, 52.2, 31.6),
  },
}
for key, list in pairs(APPRENTICE) do LS.PROFS[key].trainers.Apprentice = list end
for _, key in ipairs({ "cooking", "firstaid" }) do LS.PROFS[key].trainers.Apprentice = LS.PROFS[key].trainers.Journeyman end
