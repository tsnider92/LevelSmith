-- Who sells crafting materials, and where the auction houses are (desktop edition only).
-- Vendors: facts from MetaBot.GG (https://metabot.gg/en/wow-forever/vendors/trade-goods and each vendor's own page, December 2026), which
-- lists what players have seen for sale in WoW Forever. Only goods named there and always in stock are here. Auction houses: positions two
-- published lists agree on (wow.gg and wowfah.com, December 2026). What you see at a vendor yourself is added in Errand.lua.
--   LS.VENDORS   { name, zone, map, x, y, side, the goods }     side: "alliance", "horde" or "both"
--   LS.AUCTIONS  { name, zone, map, x, y, side }                neutral = the goblins' house: a market of its own, with a higher cut
local _, LS = ...

local ID = {
  coarse = 2320, fine = 2321, silken = 4291, heavysilken = 8343, rune = 14341,
  bleach = 2324, black = 2325, red = 2604, green = 2605, gray = 4340, yellow = 4341, purple = 4342, blue = 6260, orange = 6261, pink = 10290,
  salt = 4289, empty = 3371, leaded = 3372, crystal = 8925, imbued = 18256,
  weakflux = 2880, strongflux = 3466, coal = 3857, wooden = 4399, heavy = 4400, ink = 10647, parchment = 10648, hammer = 5956,
  mild = 2678, hot = 2692, soothing = 3713, water = 159, simple = 4470, star = 11291, rod = 6217, mote = 247786, decay = 2928, pain = 2930, weed = 5173, agony = 8923, deter = 8924, maple = 17034, strangle = 17035,
}
-- goods several vendors have in common
local COOK = "mild hot soothing water simple star"
local CLOTH = "coarse fine silken heavysilken rune bleach black red green gray yellow purple blue orange pink"
local HIDE = "coarse fine silken heavysilken rune salt black red green gray yellow purple blue orange pink"
local VIALS = "empty leaded crystal imbued"
local ENCHANT = "rod simple star mote"
local START = "rod weakflux blue red salt bleach empty coarse mild"
local ROAD = "leaded rod fine weakflux salt hot bleach empty coarse mild"
local TOWN = "heavy strongflux coal silken leaded wooden soothing fine weakflux salt hot bleach empty coarse mild"
local CITY = TOWN .. " purple heavysilken black yellow gray green blue red"
local BREW = "decay pain weed agony deter empty leaded crystal"
local SEEDS = "maple strangle"

local A, H, B = "alliance", "horde", "both"
LS.VENDORS = {
  { "Edna Mullby", "Stormwind City", 1453, 64.7, 71.3, A, CITY .. " crystal" },
  { "Erika Tate", "Stormwind City", 1453, 78.5, 52.9, A, COOK },
  { "Alexandra Bolero", "Stormwind City", 1453, 53.1, 81.8, A, CLOTH },
  { "Jessara Cordell", "Stormwind City", 1453, 52.8, 74.3, A, ENCHANT },
  { "Billibub Cogspinner", "Stormwind City", 1453, 62.4, 29.9, A, "ink heavy strongflux parchment wooden weakflux hammer" },
  { "Kyra Boucher", "Stormwind City", 1453, 63.1, 74.9, A, SEEDS },
  -- poison vendors: foreverdb.net and endgametools.com, December 2026
  { "Sloan McCoy", "Stormwind City", 1453, 78.8, 70.6, A, BREW },
  { "Kyrai", "Darnassus", 1457, 32.9, 19.6, A, BREW },
  { "Malissa", "Duskwood", 1431, 79.4, 44.5, A, BREW },
  { "Jaysin Lanyda", "Hillsbrad Foothills", 1424, 50.9, 59.1, A, BREW },
  { "Gerald Crawley", "Redridge Mountains", 1433, 19.9, 41.3, A, BREW },
  { "Rekkul", "Orgrimmar", 1454, 42.2, 49.6, H, BREW },
  { "Patrice Dwyer", "Silverpine Forest", 1421, 43.0, 41.8, H, BREW },
  { "Ezekiel Graves", "Undercity", 1458, 75.5, 51.6, H, BREW },
  { "Burbik Gearspanner", "Ironforge", 1455, 46.4, 26.9, A, TOWN },
  { "Fillius Fizzlespinner", "Ironforge", 1455, 38.1, 73.7, A, TOWN .. " rod" },
  { "Emrul Riknussun", "Ironforge", 1455, 59.9, 37.4, A, COOK },
  { "Poranna Snowbraid", "Ironforge", 1455, 42.9, 28.3, A, CLOTH },
  { "Soolie Berryfizz", "Ironforge", 1455, 66.2, 54.5, A, VIALS },
  { "Gwina Stonebranch", "Ironforge", 1455, 55.1, 59.5, A, "crystal leaded empty" },
  { "Tilli Thistlefuzz", "Ironforge", 1455, 61.0, 44.0, A, ENCHANT },
  { "Thurgrum Deepforge", "Ironforge", 1455, 51.7, 42.8, A, "strongflux coal weakflux" },
  { "Fyldan", "Darnassus", 1457, 48.5, 21.6, A, COOK },
  { "Saenorion", "Darnassus", 1457, 63.7, 22.3, A, HIDE },
  { "Ulthir", "Darnassus", 1457, 55.8, 24.5, A, VIALS },
  { "Tharynn Bouden", "Elwynn Forest", 1429, 41.8, 67.2, A, START .. " hammer" },
  { "Golorn Frostbeard", "Dun Morogh", 1426, 46.8, 53.7, A, START },
  { "Narret Shadowgrove", "Teldrassil", 1438, 55.3, 57.2, A, START },
  { "Gina MacGregor", "Westfall", 1436, 57.6, 54.1, A, START .. " fine green hot" },
  { "Drac Roughcut", "Loch Modan", 1432, 35.6, 49.2, A, START .. " fine green hot hammer" },
  { "Gorbold Steelhand", "Darkshore", 1439, 38.1, 41.2, A, CITY .. " rod" },
  { "Amy Davenport", "Redridge Mountains", 1433, 24.0, 47.3, A, ROAD },
  { "Gunder Thornbush", "Duskwood", 1431, 73.8, 45.1, A, TOWN .. " rod" },
  { "Dalria", "Ashenvale", 1440, 35.1, 52.1, A,
    "crystal purple heavysilken heavy strongflux black coal silken yellow gray leaded wooden soothing rod fine weakflux red salt hot empty coarse mild" },
  { "Micha Yance", "Hillsbrad Foothills", 1424, 48.9, 55.0, A, TOWN .. " simple star water" },
  { "Felika", "Orgrimmar", 1454, 60.6, 48.9, H, CITY .. " rod" },
  { "Xen'to", "Orgrimmar", 1454, 57.6, 52.9, H, COOK },
  { "Kor'geld", "Orgrimmar", 1454, 56.1, 34.1, H, VIALS },
  { "Borya", "Orgrimmar", 1454, 63.1, 51.4, H, CLOTH },
  { "Kithas", "Orgrimmar", 1454, 53.9, 38.0, H, ENCHANT },
  { "Horthus", "Orgrimmar", 1454, 45.4, 56.5, H, "strangle" },
  { "Felicia Doan", "Undercity", 1458, 64.1, 50.6, H, TOWN .. " rod green blue red" },
  { "Ronald Burch", "Undercity", 1458, 62.3, 43.1, H, COOK },
  { "Algernon", "Undercity", 1458, 51.7, 74.7, H, VIALS },
  { "Millie Gregorian", "Undercity", 1458, 70.6, 30.1, H, CLOTH },
  { "Thaddeus Webb", "Undercity", 1458, 62.4, 61.0, H, ENCHANT },
  { "Thomas Mordan", "Undercity", 1458, 69.7, 39.0, H, SEEDS },
  { "Shadi Mistrunner", "Thunder Bluff", 1456, 40.6, 64.0, H, CITY .. " rod" },
  { "Mahu", "Thunder Bluff", 1456, 43.8, 45.1, H, CLOTH .. " salt" },
  { "Nida Winterhoof", "Thunder Bluff", 1456, 49.6, 39.6, H, "imbued crystal leaded" },
  { "Flakk", "Durotar", 1411, 53.0, 42.0, H, START },
  { "Wunna Darkmane", "Mulgore", 1412, 45.6, 61.7, H, START },
  { "Abigail Shiel", "Tirisfal Glades", 1420, 61.0, 52.4, H, START },
  { "Tari'qa", "The Barrens", 1413, 51.7, 30.0, H, START .. " fine green hot" },
  { "Andrew Hilbert", "Silverpine Forest", 1421, 43.2, 40.7, H, ROAD },
  { "Christoph Jeffcoat", "Hillsbrad Foothills", 1424, 62.3, 19.0, H, TOWN .. " rod" },
  { "Nerrist", "Stranglethorn Vale", 1434, 32.7, 29.2, H, TOWN .. " crystal purple heavysilken black yellow gray rod red" },
  { "Banalash", "Swamp of Sorrows", 1435, 44.8, 56.6, H, TOWN .. " crystal purple heavysilken black yellow gray red" },
  { "Ranik", "The Barrens", 1413, 61.9, 38.7, B, ROAD },
  { "Xizk Goodstitch", "Stranglethorn Vale", 1434, 28.7, 76.9, B, CLOTH },
  { "Vizzklick", "Tanaris", 1446, 51.0, 27.4, B, CLOTH },
  { "Lunnix Sprocketslip", "Winterspring", 1452, 61.8, 38.6, B, "strongflux coal weakflux" },
}
for i, v in ipairs(LS.VENDORS) do
  local goods = {}
  for word in v[7]:gmatch("%a+") do goods[assert(ID[word], word)] = true end
  LS.VENDORS[i] = { name = v[1], zone = v[2], map = v[3], x = v[4], y = v[5], side = v[6], goods = goods }
end

LS.AUCTIONS = {
  { name = "Auctioneer", zone = "Stormwind City", map = 1453, x = 61.1, y = 70.6, side = A },
  { name = "Auctioneer Lympkin", zone = "Ironforge", map = 1455, x = 25.7, y = 75.5, side = A },
  { name = "Auctioneer Golothas", zone = "Darnassus", map = 1457, x = 56.5, y = 54.1, side = A },
  { name = "Auctioneer Wabang", zone = "Orgrimmar", map = 1454, x = 55.5, y = 64.9, side = H },
  { name = "Auctioneer Stampi", zone = "Thunder Bluff", map = 1456, x = 40.6, y = 52.4, side = H },
  { name = "Auctioneer Leeka", zone = "Undercity", map = 1458, x = 67.8, y = 52.5, side = H },
  { name = "Auctioneer Graves", zone = "Booty Bay, Stranglethorn Vale", map = 1434, x = 28.5, y = 75.9, side = B, neutral = true },
  { name = "Auctioneer Beardo", zone = "Gadgetzan, Tanaris", map = 1446, x = 51.9, y = 29.6, side = B, neutral = true },
  { name = "Auctioneer Grizzlin", zone = "Everlook, Winterspring", map = 1452, x = 61.4, y = 37.2, side = B, neutral = true },
}
for _, a in ipairs(LS.AUCTIONS) do a.auction = true end
