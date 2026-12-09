-- Where to get materials. Two sources, always labeled apart:
--   * Learned: where YOU actually farmed each material in your game (zone, area, what dropped it, and where you stood), from loot
--     windows. Only the real farming source counts (mobs for cloth and leather, nodes for herbs and ore, fishing for fish), and
--     a spot is only recommended after several loots there: chests, strongboxes and one lucky drop never are.
--   * Usual spots: a built-in list of the classic-era places to farm each material. WoW Forever changes some content, so these
--     are labeled "usual spots" and may differ in places.
-- Shown on the craft card's material tooltips and in the shopping list; click a material to go to your best learned spot.
local _, LS = ...

local A, H = "alliance", "horde"
local function S(z, t, side) return { z = z, t = t, side = side } end

-- How each material is usually gotten, then spots (zone, what to farm there). Classic-era knowledge, labeled as such.
LS.FARM = {
  -- cloth: humanoid mobs
  [2589]  = { how = "Cloth from humanoid mobs, levels 5-15.",
              S("Westfall", "Defias at Moonbrook and the Jangolode Mine", A), S("Loch Modan", "Dark Iron and Stonesplinter troggs", A),
              S("Durotar / The Barrens", "Razormane quilboars", H), S("Silverpine Forest", "Dalaran mages at Ambermill", H) },
  [2592]  = { how = "Cloth from humanoid mobs, levels 15-25.",
              S("Hillsbrad Foothills", "Syndicate at Durnholde Keep"), S("Redridge Mountains", "Blackrock orcs at Render's Valley", A),
              S("Ashenvale", "Thistlefur furbolgs"), S("Stonetalon Mountains", "Venture Co. at Windshear Crag") },
  [4306]  = { how = "Cloth from humanoid mobs, levels 25-40.",
              S("Stranglethorn Vale", "Bloodscalp and Skullsplitter trolls"), S("Arathi Highlands", "Syndicate and Witherbark trolls"),
              S("Desolace", "Kolkar and Magram centaur camps"), S("Thousand Needles", "Galak centaurs") },
  [4338]  = { how = "Cloth from humanoid mobs, levels 35-50.",
              S("Tanaris", "Wastewander bandits and the pirates at Lost Rigger Cove"), S("The Hinterlands", "Vilebranch trolls at Jintha'Alor"),
              S("Feralas", "Gordunni ogres"), S("Badlands", "Dustbelcher ogres") },
  [14047] = { how = "Cloth from humanoid mobs, levels 50-60.",
              S("Eastern Plaguelands", "Scarlet Crusade at Tyr's Hand"), S("Winterspring", "Winterfall furbolgs"),
              S("Burning Steppes", "Blackrock orcs"), S("Silithus", "Twilight cultists") },
  -- leather and hides: skinning beasts
  [2934]  = { how = "Skinning low-level beasts, levels 1-15.", S("Elwynn / Westfall", "wolves and coyotes", A), S("Durotar / The Barrens", "boars, plainstriders and kodo", H) },
  [2318]  = { how = "Skinning beasts, levels 5-20.", S("Westfall", "coyotes and boars", A), S("Loch Modan", "bears and boars", A),
              S("The Barrens", "plainstriders, zhevra and kodo", H), S("Silverpine Forest", "wolves and bears", H) },
  [783]   = { how = "Skinning beasts, levels 10-20 (it comes less often than Light Leather).", S("Westfall / Loch Modan", "coyotes, bears", A), S("The Barrens", "kodo and zhevra", H) },
  [2319]  = { how = "Skinning beasts, levels 20-30.", S("Wetlands", "raptors and crocolisks"), S("Hillsbrad Foothills", "bears and mountain lions"),
              S("Ashenvale", "bears and wolves"), S("Stonetalon Mountains", "cats and owls") },
  [4232]  = { how = "Skinning beasts, levels 20-30 (it comes less often than Medium Leather).", S("Wetlands", "raptors and crocolisks"), S("Hillsbrad Foothills", "bears") },
  [4234]  = { how = "Skinning beasts, levels 30-40.", S("Arathi Highlands", "raptors and boars"), S("Stranglethorn Vale", "tigers, panthers and raptors"),
              S("Desolace", "kodo and scorpids"), S("Dustwallow Marsh", "raptors and crocolisks") },
  [4235]  = { how = "Skinning beasts, levels 30-40 (it comes less often than Heavy Leather).", S("Arathi Highlands", "raptors"), S("Stranglethorn Vale", "tigers and raptors") },
  [4304]  = { how = "Skinning beasts, levels 40-50.", S("The Hinterlands", "owlbeasts, wolves and silvermane stalkers"), S("Feralas", "yetis and hippogryphs"),
              S("Stranglethorn Vale (south)", "gorillas and basilisks"), S("Tanaris", "hyenas and basilisks") },
  [8170]  = { how = "Skinning beasts, levels 50-60.", S("Un'Goro Crater", "devilsaurs, raptors and gorillas"), S("Winterspring", "yetis and chimaeras"),
              S("Felwood", "Angerclaw bears and Felpaw wolves"), S("Eastern Plaguelands", "bats and plague hounds") },
  -- herbs: herbalism
  [2447]  = { how = "Herbalism, skill 1. Starting zones.", S("Elwynn Forest / Dun Morogh / Teldrassil", "all over", A), S("Durotar / Mulgore / Tirisfal Glades", "all over", H) },
  [765]   = { how = "Herbalism, skill 1. Starting zones.", S("Elwynn Forest / Teldrassil", "near trees", A), S("Durotar / Mulgore / Tirisfal Glades", "near trees", H) },
  [2449]  = { how = "Herbalism, skill 15. Near hills and rocks.", S("Westfall / Dun Morogh", "hillsides", A), S("Durotar / The Barrens", "hillsides", H) },
  [785]   = { how = "Herbalism, skill 50.", S("Westfall / Darkshore / Loch Modan", "all over", A), S("The Barrens / Silverpine Forest", "all over", H) },
  [2450]  = { how = "Herbalism, skill 70. Near cliffs and rocks.", S("Westfall / Darkshore / Redridge", "hillsides", A), S("The Barrens / Silverpine Forest", "hillsides", H) },
  [3820]  = { how = "Herbalism, skill 85. Under water along coasts and lakes.", S("Westfall coast"), S("Wetlands coast and lakes"), S("Darkshore coast") },
  [3356]  = { how = "Herbalism, skill 125.", S("Hillsbrad Foothills"), S("Ashenvale"), S("Wetlands"), S("Stonetalon Mountains") },
  [3357]  = { how = "Herbalism, skill 150. Along rivers and lakes.", S("Wetlands"), S("Hillsbrad Foothills"), S("Arathi Highlands"), S("Stranglethorn Vale") },
  [3358]  = { how = "Herbalism, skill 185.", S("Arathi Highlands"), S("Dustwallow Marsh"), S("Stranglethorn Vale"), S("Swamp of Sorrows") },
  [4625]  = { how = "Herbalism, skill 205. Dry, hot zones.", S("Searing Gorge"), S("Badlands"), S("Tanaris"), S("Blasted Lands") },
  [8831]  = { how = "Herbalism, skill 210. Often near ruins.", S("Feralas"), S("Tanaris"), S("The Hinterlands"), S("Azshara") },
  [8838]  = { how = "Herbalism, skill 230.", S("Feralas"), S("The Hinterlands"), S("Un'Goro Crater"), S("Felwood") },
  [8839]  = { how = "Herbalism, skill 235. Swamps.", S("Swamp of Sorrows"), S("Un'Goro Crater") },
  -- ore and stone: mining, then smelt the ore into bars
  [2835]  = { how = "Mining copper veins (mining skill 1).", S("Elwynn / Westfall / Loch Modan", "copper veins", A), S("Durotar / The Barrens / Silverpine", "copper veins", H) },
  [2840]  = { how = "Smelt Copper Ore at a forge (mining skill 1): copper veins.", S("Elwynn / Westfall / Loch Modan", "copper veins", A), S("Durotar / The Barrens / Silverpine", "copper veins", H) },
  [2836]  = { how = "Mining tin veins (mining skill 65).", S("Redridge Mountains"), S("Wetlands"), S("Hillsbrad Foothills"), S("Stonetalon Mountains") },
  [2841]  = { how = "Smelt 1 Copper Bar + 1 Tin Bar at a forge (mining skill 65): mine copper and tin veins.", S("Redridge Mountains"), S("Wetlands"), S("Hillsbrad Foothills"), S("Ashenvale") },
  [2842]  = { how = "Smelt Silver Ore at a forge (mining skill 75): silver veins are rare spawns among tin.", S("Redridge Mountains"), S("Hillsbrad Foothills"), S("Stonetalon Mountains"), S("Ashenvale") },
  [2838]  = { how = "Mining iron deposits (mining skill 125).", S("Arathi Highlands"), S("Desolace"), S("Stranglethorn Vale"), S("Thousand Needles") },
  [3575]  = { how = "Smelt Iron Ore at a forge (mining skill 125): iron deposits.", S("Arathi Highlands"), S("Desolace"), S("Stranglethorn Vale"), S("Alterac Mountains") },
  [3859]  = { how = "Smelt 1 Iron Bar + 1 Coal at a forge (mining skill 165).", S("Arathi Highlands", "iron"), S("Desolace", "iron") },
  [7912]  = { how = "Mining mithril deposits (mining skill 175).", S("Badlands"), S("Searing Gorge"), S("The Hinterlands"), S("Tanaris") },
  [3860]  = { how = "Smelt Mithril Ore at a forge (mining skill 175): mithril deposits.", S("Badlands"), S("Searing Gorge"), S("The Hinterlands"), S("Felwood") },
  [12365] = { how = "Mining small thorium veins (mining skill 245).", S("Un'Goro Crater"), S("Burning Steppes"), S("Winterspring"), S("Eastern Plaguelands") },
  [12359] = { how = "Smelt Thorium Ore at a forge (mining skill 250): mine small thorium veins (skill 245).", S("Un'Goro Crater"), S("Burning Steppes"), S("Winterspring"), S("Silithus") },
  -- gems: a bonus from mining
  [1206]  = { how = "A bonus while mining tin veins.", S("Redridge Mountains"), S("Wetlands"), S("Hillsbrad Foothills") },
  [1210]  = { how = "A bonus while mining copper and tin veins; humanoids around level 15-30 drop them too.", S("Wetlands"), S("Hillsbrad Foothills"), S("Ashenvale") },
  [3864]  = { how = "A bonus while mining iron and mithril.", S("Arathi Highlands"), S("Badlands"), S("Desolace") },
  [7909]  = { how = "A bonus while mining mithril and truesilver.", S("Badlands"), S("The Hinterlands"), S("Searing Gorge") },
  [7910]  = { how = "A bonus while mining mithril and truesilver.", S("Badlands"), S("Searing Gorge"), S("Felwood") },
  -- pearls: open clams from coastal mobs
  [5500]  = { how = "Open Thick-shelled Clams from murlocs and crabs, levels 20-35.", S("Wetlands coast"), S("Hillsbrad Foothills coast"), S("Darkshore coast") },
  [7971]  = { how = "Open Big-mouth Clams from murlocs, turtles and makrura, levels 35-50.", S("Stranglethorn Vale coast"), S("Desolace coast"), S("Tanaris coast") },
  [13926] = { how = "Open Big-mouth Clams from coastal mobs, levels 45-60.", S("Azshara coast"), S("Feralas coast"), S("Tanaris coast") },
  -- enchanting: disenchant green (and blue) items of the right item level, or buy them
  [10940] = { how = "Disenchant green items of item level 5-25 (from quests and mobs in 1-25 zones), or buy them." },
  [10938] = { how = "Disenchant green items of item level 5-10, or buy them." },
  [11082] = { how = "Disenchant green items of item level 21-25, or buy them." },
  [11083] = { how = "Disenchant green items of item level 26-35, or buy them." },
  [11135] = { how = "Disenchant green items of item level 31-35, or buy them." },
  [11137] = { how = "Disenchant green items of item level 36-45, or buy them." },
  [11174] = { how = "Disenchant green items of item level 36-40, or buy them." },
  [11176] = { how = "Disenchant green items of item level 46-55, or buy them." },
  [16203] = { how = "Disenchant green items of item level 51-60, or buy them." },
  [16204] = { how = "Disenchant green items of item level 56-60 and up, or buy them." },
  [14343] = { how = "Disenchant blue items of item level 46-50, or buy them." },
  [14344] = { how = "Disenchant blue items of item level 51 and up, or buy them." },
  -- cooking and alchemy fish
  [6289]  = { how = "Fishing in inland lakes and rivers of level 10-20 zones.", S("Loch Modan / Westfall", "lakes and rivers", A), S("The Barrens / Silverpine Forest", "lakes and rivers", H) },
  [6291]  = { how = "Fishing in starting-area waters (fishing skill 1+).", S("Elwynn / Westfall", "lakes and coast", A), S("Durotar coast / Tirisfal", "coast and lakes", H) },
  [6308]  = { how = "Fishing in inland waters of level 20-35 zones.", S("Wetlands"), S("Hillsbrad Foothills"), S("Ashenvale"), S("Stonetalon Mountains") },
  [4603]  = { how = "Fishing along coasts of level 35-50 zones.", S("Stranglethorn Vale coast"), S("Tanaris coast"), S("Desolace coast"), S("Feralas coast") },
  [13759] = { how = "Fishing in inland waters of level 45-60 zones, best at night.", S("Felwood"), S("Western Plaguelands"), S("Un'Goro Crater"), S("Feralas") },
  [6359]  = { how = "Fishing along coasts of level 25-45 zones, often from schools.", S("Stranglethorn Vale coast"), S("Desolace coast"), S("Feralas coast") },
  [13422] = { how = "Fishing Stonescale Eel schools along coasts of level 45-60 zones.", S("Azshara coast"), S("Feralas coast"), S("Tanaris coast") },
  [5504]  = { how = "Open Thick-shelled Clams from murlocs and crabs, levels 20-35.", S("Wetlands coast"), S("Hillsbrad Foothills coast"), S("Darkshore coast") },
  [7974]  = { how = "Open Big-mouth Clams from murlocs, turtles and makrura, levels 35-50.", S("Stranglethorn Vale coast"), S("Tanaris coast"), S("Desolace coast") },
  [12184] = { how = "Raptors, levels 35-55.", S("Dustwallow Marsh"), S("Stranglethorn Vale"), S("Un'Goro Crater") },
  [14227] = { how = "Drops from spiders, levels 50-60." },
  [12207] = { how = "Rocs and large birds, levels 40-55.", S("Tanaris", "rocs"), S("Thousand Needles", "rocs"), S("Felwood / Winterspring", "owls") },
  -- made by other professions or found deep in dungeons
  [6338]  = { how = "Made by Blacksmiths. Buy it at the auction house or ask a Blacksmith." },
  [11128] = { how = "Made by Blacksmiths. Buy it at the auction house or ask a Blacksmith." },
  [11144] = { how = "Made by Blacksmiths. Buy it at the auction house or ask a Blacksmith." },
  [16206] = { how = "Made by Blacksmiths. Buy it at the auction house or ask a Blacksmith." },
  [7071]  = { how = "Made by Blacksmiths. Buy it at the auction house or ask a Blacksmith." },
  [9262]  = { how = "Usually bought at the auction house." },
  [8932]  = { how = "Sold by food and cheese vendors." },
  [5956]  = { how = "Sold by blacksmithing supply vendors." },
}
LS.VENDOR_ITEMS[8932], LS.VENDOR_ITEMS[5956] = true, true

-- What kind of material each one is: decides the quick tips, and which loot counts as a real farming spot.
local KIND = {
  cloth = { 2589, 2592, 4306, 4338, 14047 },
  skin  = { 2934, 2318, 783, 2319, 4232, 4234, 4235, 4304, 8170 },
  herb  = { 2447, 765, 2449, 785, 2450, 3820, 3356, 3357, 3358, 4625, 8831, 8838, 8839 },
  stone = { 2835, 2836, 2838, 7912, 12365 },
  bar   = { 2840, 2841, 2842, 3575, 3859, 3860, 12359 },
  gem   = { 1206, 1210, 3864, 7909, 7910 },
  clam  = { 5500, 7971, 13926, 5504, 7974 },
  de    = { 10940, 10938, 11082, 11083, 11135, 11137, 11174, 11176, 16203, 16204, 14343, 14344 },
  fish  = { 6289, 6291, 6308, 4603, 13759, 6359, 13422 },
  drop  = { 12184, 12207, 14227 },
  craft = { 6338, 11128, 11144, 16206, 7071 },
  buy   = { 9262, 8932, 5956 },
}
for kind, ids in pairs(KIND) do for _, id in ipairs(ids) do if LS.FARM[id] then LS.FARM[id].kind = kind end end end

-- The fastest way to get each kind, in a line or two.
LS.FARM_TIPS = {
  cloth = "Fastest: a camp of humanoids at your level where they stand close together, or a dungeon of that level. Check the auction house first: cloth is often cheap. Chests and strongboxes sometimes hold cloth, but they're random: not worth farming.",
  skin  = "Needs Skinning: skin every beast you kill (beasts above level 20 need about 5 skill per level). No Skinning? Buy it at the auction house or ask a skinner.",
  herb  = "Needs Herbalism at that skill. Turn on Find Herbs to see them on the minimap and ride a loop around the zone. Or buy at the auction house.",
  stone = "Needs Mining. Turn on Find Minerals and ride a loop around the zone; every vein of that ore also gives this stone. Or buy at the auction house.",
  bar   = "Needs Mining: turn on Find Minerals, mine the ore and smelt it at any forge. Or buy the bars at the auction house.",
  gem   = "A random bonus while mining, so it can't be farmed directly. Usually quicker to buy at the auction house.",
  clam  = "Open (right-click) the clams those mobs drop. Or buy at the auction house.",
  de    = "Disenchant green items of that item level; cheap greens from the auction house work too. Often quickest to buy the material itself.",
  fish  = "Needs Fishing. Fish in schools (the swirling pools) for faster catches. Or buy at the auction house.",
  drop  = "Not every one drops it, so kill a few in a row. Or buy at the auction house: often quicker.",
  craft = "Made by another profession: buy it at the auction house or ask in Trade chat.",
}

-- Extra pointers for single materials.
local FAST = {
  [2589]  = "Dungeons: The Deadmines, Ragefire Chasm, Wailing Caverns.",
  [2592]  = "Dungeons: Shadowfang Keep, The Stockade, Blackfathom Deeps.",
  [4306]  = "Dungeons: Scarlet Monastery, Razorfen Kraul, Gnomeregan.",
  [4338]  = "Dungeons: Zul'Farrak, Uldaman, Maraudon.",
  [14047] = "Dungeons: Blackrock Depths, Dire Maul, Stratholme, Scholomance.",
  [3859]  = "Coal is sold by blacksmithing and mining supply vendors.",
  [2841]  = "Tin and copper veins often share zones, so mine both on one loop.",
}
for id, t in pairs(FAST) do if LS.FARM[id] then LS.FARM[id].fast = t end end

-- Which loot counts as a farming spot for each kind: mobs, gathering nodes or fishing. Chests, strongboxes, opened items
-- (clams, disenchanting) and anything else random are never offered as a place to farm.
local LEARN = {
  cloth = { mob = true }, skin = { mob = true }, drop = { mob = true },
  herb = { node = true }, stone = { node = true }, gem = { node = true, mob = true },
  fish = { fish = true },
}
LS.FARM_LEARN = LEARN
-- A spot is only recommended after this many separate loots there (one lucky drop is not a farming spot).
LS.FARM_MIN_LOOTS = 3

-- Every material any route uses: only these are worth remembering from loot.
local wanted
local function Wanted()
  if wanted then return wanted end
  wanted = {}
  for _, P in pairs(LS.PROFS or {}) do
    for _, s in ipairs(P.route or {}) do
      for _, m in ipairs(s.m or {}) do wanted[m[1]] = true end
      for _, a in ipairs(s.also or {}) do for _, m in ipairs(a.m or {}) do wanted[m[1]] = true end end
      for _, o in ipairs(s.once or {}) do wanted[o[1]] = true end
    end
  end
  for id in pairs(LS.FARM) do wanted[id] = true end
  for id in pairs(wanted) do
    local f = LS.FARM[id]
    if not (f and f.kind and LEARN[f.kind]) then wanted[id] = nil end   -- only materials with a real farming source
  end
  return wanted
end

local function Side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Horde" and H or (f == "Alliance" and A or nil)
end

-- Learning from loot -------------------------------------------------------------------------------------------------
local function ItemIDFromLink(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil end
local function NpcFromGUID(guid)
  if type(guid) ~= "string" then return nil end
  local kind = guid:match("^(%a+)%-")
  return kind
end

local seenLoot = {}
function LS.LearnLoot()
  local n = GetNumLootItems and LS.Safe(GetNumLootItems)
  if type(n) ~= "number" or n <= 0 then return 0 end
  local want = Wanted()
  local map = C_Map and C_Map.GetBestMapForUnit and LS.Safe(C_Map.GetBestMapForUnit, "player")
  if type(map) ~= "number" then return 0 end
  local x, y
  local pos = C_Map.GetPlayerMapPosition and LS.Safe(C_Map.GetPlayerMapPosition, map, "player")
  if pos and pos.GetXY then x, y = pos:GetXY() end
  local zone = (GetZoneText and GetZoneText()) or "?"
  local sub = GetSubZoneText and GetSubZoneText() or ""
  local fishing = IsFishingLoot and IsFishingLoot()
  local db = LS.DB()
  db.farm2 = db.farm2 or {}
  db.farm = nil                                     -- 1.2-1.3 data counted chests and strongboxes too: start clean
  local learned = 0
  for slot = 1, math.min(n, 30) do
    local id = ItemIDFromLink(GetLootSlotLink and LS.Safe(GetLootSlotLink, slot))
    if id and want[id] then
      local qty = 1
      if GetLootSlotInfo then local t = { pcall(GetLootSlotInfo, slot) }; if t[1] and type(t[4]) == "number" then qty = t[4] end end
      local guid = GetLootSourceInfo and LS.Safe(GetLootSourceInfo, slot)
      local key = tostring(guid) .. ":" .. id
      local gk = NpcFromGUID(guid)
      local srcKind = fishing and "fish" or (gk == "GameObject" and "node") or ((gk == "Creature" or gk == "Vehicle") and "mob") or nil
      local allow = LEARN[LS.FARM[id].kind]
      if not seenLoot[key] and srcKind and allow and allow[srcKind] then
        seenLoot[key] = true
        local what
        if srcKind == "fish" then what = "fishing"
        elseif srcKind == "node" then what = "nodes"
        else what = (UnitGUID and UnitGUID("target") == guid and UnitName and UnitName("target")) or "mobs" end
        local per = db.farm2[id] or {}
        db.farm2[id] = per
        local e = per[map] or { zone = zone, n = 0, src = {} }
        per[map] = e
        if sub ~= "" then e.sub = sub end
        e.zone = zone
        if x and y and x > 0 and y > 0 then          -- running average of where it was looted
          local w = e.pts or 0
          e.x = ((e.x or x) * w + x) / (w + 1); e.y = ((e.y or y) * w + y) / (w + 1); e.pts = math.min(w + 1, 50)
        end
        e.n = e.n + qty
        e.k = (e.k or 0) + 1                        -- separate loots (kills, nodes, casts)
        if what then e.src[what] = (e.src[what] or 0) + qty end
        learned = learned + 1
        -- keep five zones per material: drop the weakest, but never the zone you're farming right now (a new spot has to be
        -- able to build up)
        local list = {}
        for m, v in pairs(per) do if m ~= map then list[#list + 1] = { m = m, n = v.n } end end
        if #list > 4 then
          table.sort(list, function(a, b) return a.n > b.n end)
          for i = 5, #list do per[list[i].m] = nil end
        end
      end
    end
  end
  return learned
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "LOOT_CLOSED" then seenLoot = {} return end
  pcall(LS.LearnLoot)
end)

-- Reading it back ----------------------------------------------------------------------------------------------------
-- Learned spots for an item, best first: { map, zone, sub, n, x, y, src = "Defias Pillager" }.
function LS.LearnedSpots(id, all)
  local per = LS.DB().farm2
  per = per and per[id]
  local out = {}
  for map, e in pairs(per or {}) do
    if all or (e.k or 0) >= LS.FARM_MIN_LOOTS then
    local best, bn
    for w, c in pairs(e.src or {}) do if not bn or c > bn then best, bn = w, c end end
    out[#out + 1] = { map = map, zone = e.zone, sub = e.sub, n = e.n, k = e.k or 0, x = e.x, y = e.y, src = best }
    end
  end
  table.sort(out, function(a, b) return a.n > b.n end)
  return out
end

-- Tooltip lines: { text, r, g, b }. How to get it and the fastest way first, then your own proven spots, then the usual spots
-- for your faction (labeled as classic-era).
function LS.FarmLines(id, max)
  max = max or 3
  local lines = {}
  local f = LS.FARM[id]
  if f then
    lines[#lines + 1] = { f.how, 0.92, 0.94, 0.96 }
    local tip = f.kind and LS.FARM_TIPS[f.kind]
    if tip then lines[#lines + 1] = { tip, 0.8, 0.82, 0.9 } end
    if f.fast then lines[#lines + 1] = { f.fast, 0.8, 0.82, 0.9 } end
  end
  if not f and LS.VENDOR_ITEMS and LS.VENDOR_ITEMS[id] then
    lines[#lines + 1] = { "Sold by trade supply vendors, usually cheaper than the auction house.", 0.8, 0.82, 0.9 }
  end
  local learned = LS.LearnedSpots(id)
  if #learned > 0 then
    lines[#lines + 1] = { "Your best spots (from your own loot):", 0.38, 0.84, 0.52 }
    for i = 1, math.min(max, #learned) do
      local s = learned[i]
      local src = s.src and (s.src == "nodes" and "from nodes" or s.src == "fishing" and "fishing" or s.src == "mobs" and "from mobs"
        or ("from " .. s.src)) or nil
      lines[#lines + 1] = { "  " .. s.zone .. ((s.sub and s.sub ~= "" and s.sub ~= s.zone) and (" (" .. s.sub .. ")") or "") .. ": "
        .. s.n .. " in " .. s.k .. " loots" .. (src and (", " .. src) or ""), 0.85, 0.87, 0.92 }
    end
    if learned[1].x then lines[#lines + 1] = { "  Click to go to your best spot.", 0.6, 0.62, 0.7 } end
  end
  if f then
    local side, shown = Side(), 0
    for _, s in ipairs(f) do
      if (not s.side or not side or s.side == side) and shown < max + 1 then
        if shown == 0 then lines[#lines + 1] = { "Usual spots (classic-era, may differ on WoW Forever):", 0.6, 0.62, 0.7 } end
        lines[#lines + 1] = { "  " .. s.z .. (s.t and (": " .. s.t) or ""), 0.8, 0.82, 0.9 }
        shown = shown + 1
      end
    end
  end
  return lines
end

function LS.AddFarmTip(tip, id)
  if not (tip and id) then return end
  local lines = LS.FarmLines(id)
  if #lines == 0 then return end
  tip:AddLine(" ")
  for _, l in ipairs(lines) do tip:AddLine(l[1], l[2], l[3], l[4], true) end
end

-- Go to where you looted the most of it.
function LS.GoFarm(id)
  local s = LS.LearnedSpots(id)[1]
  if not (s and s.x and s.y) then
    if LS.FARM[id] then LS.Say("no proven spot for " .. LS.ItemName(id) .. " yet (it takes " .. LS.FARM_MIN_LOOTS .. " loots in one zone). Hover it for the fastest way and the usual spots.") end
    return false
  end
  LS.NavTo({ name = LS.ItemName(id), zone = s.zone .. ((s.sub and s.sub ~= "") and (", " .. s.sub) or ""), map = s.map,
             x = s.x * 100, y = s.y * 100, title = "Farm " .. LS.ItemName(id) .. " (LevelSmith)" })
  return true
end

-- Farming recommendations ---------------------------------------------------------------------------------------------
-- Which materials on your shopping list you can farm yourself (your level; your Skinning, Herbalism, Mining or Fishing), how,
-- where, and what that saves at auction prices. What next lists them (FARM INSTEAD OF BUYING), the craft card names the best
-- one for its step, and the shopping list marks them "farm".
for _, f in pairs(LS.FARM) do                                     -- levels and skill, from each material's own line
  local a, b = f.how:match("levels (%d+)%-(%d+)")
  f.lo, f.hi = tonumber(a), tonumber(b)
  f.skill = tonumber(f.how:match("[Ss]kill (%d+)"))
end
local FARMABLE = { cloth = true, skin = true, herb = true, stone = true, bar = true, fish = true, drop = true, clam = true }
local GATHER = { skin = { 393, "Skinning" }, herb = { 182, "Herbalism" }, stone = { 186, "Mining" }, bar = { 186, "Mining" },
                 fish = { 356, "Fishing" } }
-- Skinning needed for beasts of a level: 1 up to level 10, then 10 per level to 20, then 5 per level.
local function SkinSkill(lvl) lvl = lvl or 1; if lvl <= 10 then return 1 elseif lvl <= 20 then return (lvl - 10) * 10 end return lvl * 5 end

-- Your skill in a gathering profession, or nil if you don't have it (checked at most every 5 seconds).
local gather, gatherAt = {}, {}
function LS.GatherSkill(name, line)
  local now = (GetTime and GetTime()) or 0
  if gatherAt[name] and now - gatherAt[name] < 5 then return gather[name] end
  local v
  local TS = C_TradeSkillUI
  if TS and TS.GetProfessionInfoBySkillLineID then
    local ok, p = pcall(TS.GetProfessionInfoBySkillLineID, line)
    if ok and type(p) == "table" and (p.skillLevel or 0) > 0 then v = p.skillLevel end
  end
  if not v and GetNumSkillLines and GetSkillLineInfo then                    -- the classic skills list
    for i = 1, GetNumSkillLines() or 0 do
      local n, header, _, rank = GetSkillLineInfo(i)
      if n == name and not header then v = rank break end
    end
  end
  gather[name], gatherAt[name] = v, now
  return v
end

-- Can you farm it? true, or false and why not.
local function CanFarm(f)
  local lvl = (UnitLevel and UnitLevel("player")) or 1
  local g = GATHER[f.kind]
  if g then
    local want = (f.kind == "skin") and SkinSkill(f.lo) or (f.skill or 1)
    local have = LS.GatherSkill(g[2], g[1])
    if not have then return false, "needs " .. g[2] .. (want > 1 and (" " .. want) or "") end
    if have < want then return false, "needs " .. g[2] .. " " .. want .. " (you have " .. have .. ")" end
  end
  if f.lo and (f.kind == "cloth" or f.kind == "skin" or f.kind == "drop" or f.kind == "clam") and lvl < f.lo then
    return false, "those mobs are level " .. f.lo .. " and up (you're " .. lvl .. ")"
  end
  return true
end

local function Label(f)
  local lv = f.lo and (", levels " .. f.lo .. "-" .. f.hi) or ""
  if f.kind == "cloth" then return "humanoids" .. lv end
  if f.kind == "skin" then return "skin beasts" .. lv end
  if f.kind == "herb" then return "Herbalism " .. (f.skill or 1) end
  if f.kind == "stone" then return "Mining " .. (f.skill or 1) end
  if f.kind == "bar" then return "mine and smelt, Mining " .. (f.skill or 1) end
  if f.kind == "fish" then return "fishing" end
  if f.kind == "clam" then return "clams from coastal mobs" .. lv end
  return ((f.how:match("^([^,%.]+)") or "mobs"):lower()) .. lv
end

local function Where(f, learned)
  if learned then
    return learned.zone .. ((learned.sub and learned.sub ~= "" and learned.sub ~= learned.zone) and (" (" .. learned.sub .. ")") or "")
  end
  local side, out = Side(), {}
  for _, s in ipairs(f) do
    if (not s.side or not side or s.side == side) and #out < 2 then out[#out + 1] = s.z end
  end
  return table.concat(out, " or ")
end

-- The farmable materials of a shopping list (default: the current one), ones you can farm first, then by what they'd cost.
-- Each: { id, name, missing, value, ok, why, label, where, learned (your best spot, if any) }.
function LS.FarmPlan(max, list)
  if not list and LS.ShopList then                                  -- what you need up to your next training
    local skill = (LS.ReadSkill and LS.ReadSkill()) or 1
    list = LS.ShopList(nil, nil, LS.NextBracket and LS.NextBracket(skill) or nil)
  end
  list = list or {}
  local out = {}
  for _, e in ipairs(list) do
    local f = LS.FARM[e.id]
    if f and FARMABLE[f.kind or ""] and not e.vendor and (e.missing or 0) > 0 then
      local ok, why = CanFarm(f)
      local spot = LS.LearnedSpots(e.id)[1]
      out[#out + 1] = { id = e.id, name = e.name, missing = e.missing, value = e.cost, ok = ok, why = why, kind = f.kind,
                        label = Label(f), where = Where(f, spot), learned = (spot and spot.x) and spot or nil }
    end
  end
  table.sort(out, function(a, b)
    if a.ok ~= b.ok then return a.ok end
    if (a.value ~= nil) ~= (b.value ~= nil) then return a.value ~= nil end
    if a.value and b.value and a.value ~= b.value then return a.value > b.value end
    if a.missing ~= b.missing then return a.missing > b.missing end
    return a.id < b.id
  end)
  if max then for i = #out, max + 1, -1 do out[i] = nil end end
  return out
end
