-- Blacksmithing from 235 to 245 on desktop (DS LevelSmith doesn't load this file and keeps Blacksmithing.lua's own steps).
-- Big Black Mace replaces Heavy Mithril Boots and Imperial Plate Belt. A vendor pays 1g 72s for each mace, so on 2026-12-31 it came out
-- 10 to 40 gold cheaper in all 16 US and EU auction houses, and the belt's quest falls away. It uses about 3% more materials.
-- Brikk Keencraft teaches it (rankedboost.com's Forever trainer data; talentsforever.com and warcraft.wiki.gg also say a trainer does).
-- Crafts: a falling chance from yellow (230) to grey (255), and a few to spare.
local _, LS = ...

LS.ITEM[7971], LS.ITEM[1210] = LS.ITEM[7971] or "Black Pearl", LS.ITEM[1210] or "Shadowgem"

local route = LS.PROFS.blacksmithing.route
for i, s in ipairs(route) do
  if s[1] == 235 then
    route[i] = { 235, 245, 10001, 18, name = "Big Black Mace", m = { {3860,16}, {1210,4}, {4304,2}, {7966,1}, {7971,1} },
      also = { { name = "Solid Grinding Stone", spell = 9920, crafts = 18, makes = 7966, m = { {7912,4} } } },
      note = "Brikk Keencraft teaches it. Make the 18 Solid Grinding Stones first, and sell the maces to a vendor: they pay well.",
      alt = s.alt }
    table.remove(route, i + 1)                                                -- Imperial Plate Belt, 240 to 245
    break
  end
end

LS.RECIPEID.blacksmithing["big black mace"] = 10001
LS.OUTPUT[10001] = { 7945, 1 }
LS.ALTS.blacksmithing["235-240"], LS.ALTS.blacksmithing["240-245"] = nil, nil    -- RouteChoices.lua compares the rapier from 235
