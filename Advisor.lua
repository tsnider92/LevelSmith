-- The advisor: plain answers instead of numbers to compare.
--   * Next point: a recipe that gives a guaranteed point (orange) using materials you already have; else the orange one that is
--     cheapest to buy for; else a yellow one you can make entirely from your own bags. Green is never suggested: it rarely gives
--     a point, so those materials are better sold or kept.
--   * Sell instead: materials in your bags that only your green and grey recipes still use, and that none of your routes need
--     later, with what they fetch.
--   * Upgrades: gear you can craft that beats what you wear (scored by your class's main stats), and, for enchanters, enchants
--     for slots that have none.
-- Everything comes from the game (your recipes, bags, gear, prices); nothing is guessed.
local _, LS = ...

local function Safe(f, ...) if type(f) ~= "function" then return nil end local ok, a = pcall(f, ...) if ok then return a end end
local TS = C_TradeSkillUI

-- Prices: what a material would fetch (auction), else what a vendor pays for it.
local function SellValue(id)
  local p = LS.AuctionPrice and LS.AuctionPrice(id)
  if p then return p, "auction" end
  local v = LS.SellPrice and LS.SellPrice(id)
  if v then return v, "vendor" end
end

-- One craft's materials: what they're worth (what you give up by using them) and what you'd pay for the ones you lack.
local function Costs(o)
  local worth, buy = 0, 0
  for _, m in ipairs(o.mats or {}) do
    local lack = math.max(0, m.per - (m.have or 0))
    if m.price then
      if worth then worth = worth + m.price * m.per end
      if buy then buy = buy + m.price * lack end
    else
      worth = nil
      if lack > 0 then buy = nil end
    end
  end
  return worth, buy
end

local function Plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-- The next point -------------------------------------------------------------------------------------------------------
-- Returns { best = choice, others = {choices}, guideRid = ... } or nil when the window isn't open.
-- A choice: { o = option, kind = "sure" | "likely", free = bool, buy = copper, why = text, tag = short text }
function LS.NextPoint(guideRid)
  local list = LS.CraftOptions and LS.CraftOptions()
  if not list then return nil end
  if guideRid == nil then
    local st = LS.state
    guideRid = st and st.step and (st.step.guideSpell or st.step.spell)
  end
  local choices = {}
  for _, o in ipairs(list) do
    if o.diff == "optimal" or o.diff == "medium" then
      local worth, buy = Costs(o)
      local free = (o.can or 0) >= 1
      local c = { o = o, kind = (o.diff == "optimal") and "sure" or "likely", free = free, worth = worth, buy = buy,
                  guide = (o.id == guideRid) }
      if c.kind == "sure" then
        if free then
          c.tag = "Guaranteed · you have materials for " .. o.can
          c.why = "A guaranteed point every craft, and you already have the materials for " .. Plural(o.can, "craft", "crafts") .. "."
        elseif buy then
          c.tag = "Guaranteed · " .. LS.T.Money(buy) .. " a craft to buy"
          c.why = "A guaranteed point every craft. The materials you lack cost about " .. LS.T.Money(buy) .. " a craft."
        else
          c.tag = "Guaranteed · materials have no price yet"
          c.why = "A guaranteed point every craft. Some of its materials have no price yet."
        end
      else
        if free then
          c.tag = "Likely · free with your materials (" .. o.can .. ")"
          c.why = "Yellow: a point most crafts, and it only uses materials you already have, so it costs you no gold."
        else
          c.tag = "Likely · needs materials you don't have"
          c.why = nil                                     -- yellow is only worth it with your own materials
        end
      end
      choices[#choices + 1] = c
    end
  end
  -- rank: guaranteed with your own materials (cheapest materials to give up first, the guide's own recipe on a tie), then
  -- guaranteed to buy (cheapest first), then yellow from your own materials. Yellow you'd have to buy for is never "best".
  local function rank(c)
    if c.kind == "sure" and c.free then return 1 end
    if c.kind == "sure" then return 2 end                    -- to buy for (priced ones first, see below)
    if c.kind == "likely" and c.free then return 3 end
    return 5
  end
  table.sort(choices, function(a, b)
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    if a.guide ~= b.guide then return a.guide end
    local ka = (ra == 2) and a.buy or a.worth
    local kb = (rb == 2) and b.buy or b.worth
    if (ka ~= nil) ~= (kb ~= nil) then return ka ~= nil end
    if ka and kb and ka ~= kb then return ka < kb end
    if (a.o.can or 0) ~= (b.o.can or 0) then return (a.o.can or 0) > (b.o.can or 0) end
    return a.o.name < b.o.name
  end)
  local best = choices[1]
  if best and rank(best) >= 4 then best = nil end
  if best and best.kind == "sure" and not best.free and not best.buy then
    best.why = "A guaranteed point every craft. Some of its materials have no price yet, so buy them where you find them cheapest."
  end
  local others = {}
  for i = (best and 2 or 1), #choices do
    local c = choices[i]
    if rank(c) <= 4 and #others < 5 then others[#others + 1] = c end
  end
  return { best = best, others = others, guideRid = guideRid, all = choices }
end

-- Materials worth selling ---------------------------------------------------------------------------------------------
-- Items you hold that your known recipes only use in green or grey ones, that no orange or yellow recipe uses, and that none
-- of your professions' routes still need from your current skill. Vendor-bought reagents (thread, dye) are left alone.
local function ProfSkill(k, P)
  if k == LS.prof and LS.state and LS.state.skill then return LS.state.skill end
  local p = TS and P.skillLine and Safe(TS.GetProfessionInfoBySkillLineID, P.skillLine)
  if type(p) == "table" and p.skillLevel and p.skillLevel > 0 then return p.skillLevel end
  local db = LS.DB().p
  return db and db[k] and db[k].skill
end
local function RouteNeeds()
  local need = {}
  for k, P in pairs(LS.PROFS or {}) do
    local skill = ProfSkill(k, P)
    if skill then
      for _, s in ipairs(P.route or {}) do
        if skill < s[2] then
          for _, m in ipairs(s.m or {}) do need[m[1]] = true end
          for _, a in ipairs(s.also or {}) do for _, m in ipairs(a.m or {}) do need[m[1]] = true end end
          for _, o in ipairs(s.once or {}) do need[o[1]] = true end
        end
      end
    end
  end
  return need
end

function LS.SellAdvice(max)
  if not (TS and Enum and Enum.TradeskillRelativeDifficulty) then return {} end
  if not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then return {} end
  local D = Enum.TradeskillRelativeDifficulty
  local useful, lowOnly = {}, {}
  for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    if type(ri) == "table" and ri.learned ~= false then
      local d = ri.relativeDifficulty
      local high = (d == D.Optimal or d == D.Medium)
      local sch = Safe(TS.GetRecipeSchematic, rid, false)
      for _, slot in ipairs(type(sch) == "table" and sch.reagentSlotSchematics or {}) do
        local r = slot.reagents and slot.reagents[1]
        if r and r.itemID then
          if high then useful[r.itemID] = true else lowOnly[r.itemID] = true end
        end
      end
    end
  end
  local need = RouteNeeds()
  local out = {}
  for id in pairs(lowOnly) do
    if not useful[id] and not need[id] and not (LS.IsVendorItem and LS.IsVendorItem(id)) then
      local have = LS.Have(id)
      if have and have > 0 then
        local each, src = SellValue(id)
        out[#out + 1] = { id = id, name = LS.ItemName(id), have = have, each = each, value = each and each * have, src = src }
      end
    end
  end
  table.sort(out, function(a, b)
    if (a.value ~= nil) ~= (b.value ~= nil) then return a.value ~= nil end
    if a.value and b.value and a.value ~= b.value then return a.value > b.value end
    return a.name < b.name
  end)
  for i = #out, (max or 4) + 1, -1 do out[i] = nil end
  return out
end

-- Upgrades --------------------------------------------------------------------------------------------------------------
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_SHIELD = { 17 },
}
local SLOTNAME = { [1] = "head", [2] = "neck", [3] = "shoulders", [5] = "chest", [6] = "waist", [7] = "legs", [8] = "feet",
  [9] = "wrists", [10] = "hands", [11] = "finger", [12] = "finger", [13] = "trinket", [14] = "trinket", [15] = "back", [16] = "weapon", [17] = "off hand" }

-- How much each stat matters to your spec (the talent tree with the most points; class defaults below level 10). Main stats
-- count 1, useful ones less; armor counts a little for everyone and more for tanks. An item's overall value is the weighted sum.
-- Talent trees in the game's order (1, 2, 3) for each class.
local SPECS = {
  WARRIOR = { { "Arms",         { STR = 1, AGI = 0.6, STA = 0.5 } },
              { "Fury",         { STR = 1, AGI = 0.6, STA = 0.5 } },
              { "Protection",   { STA = 1, STR = 0.6, AGI = 0.5, ARMOR = 0.04 } } },
  PALADIN = { { "Holy",         { INT = 1, SPI = 0.5, STA = 0.4 } },
              { "Protection",   { STA = 1, STR = 0.6, INT = 0.3, ARMOR = 0.03 } },
              { "Retribution",  { STR = 1, AGI = 0.4, STA = 0.5, INT = 0.3 } } },
  HUNTER  = { { "Beast Mastery", { AGI = 1, INT = 0.3, STA = 0.5 } },
              { "Marksmanship", { AGI = 1, INT = 0.3, STA = 0.5 } },
              { "Survival",     { AGI = 1, STA = 0.6, INT = 0.3 } } },
  ROGUE   = { { "Assassination", { AGI = 1, STR = 0.5, STA = 0.4 } },
              { "Combat",       { AGI = 1, STR = 0.5, STA = 0.4 } },
              { "Subtlety",     { AGI = 1, STR = 0.5, STA = 0.4 } } },
  PRIEST  = { { "Discipline",   { INT = 1, SPI = 1, STA = 0.4 } },
              { "Holy",         { INT = 1, SPI = 1, STA = 0.4 } },
              { "Shadow",       { INT = 1, SPI = 0.6, STA = 0.6 } } },
  SHAMAN  = { { "Elemental",    { INT = 1, SPI = 0.3, STA = 0.5 } },
              { "Enhancement",  { STR = 1, AGI = 0.7, STA = 0.5, INT = 0.3 } },
              { "Restoration",  { INT = 1, SPI = 0.4, STA = 0.4 } } },
  MAGE    = { { "Arcane",       { INT = 1, SPI = 0.5, STA = 0.5 } },
              { "Fire",         { INT = 1, SPI = 0.5, STA = 0.5 } },
              { "Frost",        { INT = 1, SPI = 0.5, STA = 0.5 } } },
  WARLOCK = { { "Affliction",   { INT = 0.9, STA = 1, SPI = 0.3 } },
              { "Demonology",   { STA = 1, INT = 0.9, SPI = 0.3 } },
              { "Destruction",  { INT = 1, STA = 0.8, SPI = 0.3 } } },
  DRUID   = { { "Balance",      { INT = 1, SPI = 0.6, STA = 0.4 } },
              { "Feral",        { AGI = 1, STR = 0.9, STA = 0.8, ARMOR = 0.02 } },
              { "Restoration",  { INT = 1, SPI = 1, STA = 0.4 } } },
}
local CLASSDEFAULT = {   -- before talents (and if the game won't say): what levels each class best
  WARRIOR = 1, PALADIN = 3, HUNTER = 1, ROGUE = 2, PRIEST = 3, SHAMAN = 2, MAGE = 3, WARLOCK = 1, DRUID = 2,
}
local CLASSWORD = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local STATKEY = { ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR" }
local STATWORD = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit", ARMOR = "Armor" }

local function ClassKey()
  if not UnitClass then return "WARRIOR" end
  local _, c = UnitClass("player")                  -- (not "UnitClass and UnitClass(...)": that keeps only the first value)
  return c or "WARRIOR"
end

-- Points spent in a talent tree, from either shape of GetTalentTabInfo: (name, icon, points, ...) on classic clients,
-- (id, name, description, icon, points, ...) on newer ones.
local function TreePoints(i)
  if not GetTalentTabInfo then return 0 end
  local t = { pcall(GetTalentTabInfo, i) }
  if not t[1] then return 0 end
  local pts = (type(t[2]) == "number" and type(t[3]) == "string") and t[6] or t[4]
  return type(pts) == "number" and pts or 0
end

-- Your spec: a name you set (/ls spec), else the tree with the most points, else your class's leveling default.
-- Returns the tree index, its name and whether it came from your talents.
function LS.Spec()
  local c = ClassKey()
  local trees = SPECS[c] or SPECS.WARRIOR
  local want = LS.DB().spec
  if type(want) == "string" then
    for i, t in ipairs(trees) do if t[1]:lower() == want:lower() then return i, t[1], "set" end end
  end
  local best, bp = nil, 0
  local n = GetNumTalentTabs and select(2, pcall(GetNumTalentTabs)) or 0
  for i = 1, math.min(type(n) == "number" and n or 0, 3) do
    local p = TreePoints(i)
    if p > bp then best, bp = i, p end
  end
  if best then return best, trees[best][1], "talents" end
  local d = CLASSDEFAULT[c] or 1
  return d, trees[d][1], "default"
end
function LS.SpecName()
  local _, name = LS.Spec()
  return name .. " " .. (CLASSWORD[ClassKey()] or "")
end
function LS.SpecTrees() return SPECS[ClassKey()] or SPECS.WARRIOR end

local function Weights()
  local i = LS.Spec()
  local trees = SPECS[ClassKey()] or SPECS.WARRIOR
  return (trees[i] or trees[1])[2]
end
function LS.MainStat()
  local best, bw
  for k, w in pairs(Weights()) do if k ~= "STA" and k ~= "ARMOR" and (not bw or w > bw) then best, bw = k, w end end
  if not best then best = "STA" end
  return STATWORD[best], best
end

local function Stats(item)
  local f = (C_Item and C_Item.GetItemStats) or GetItemStats
  local t = Safe(f, item)
  local out = {}
  for k, v in pairs(type(t) == "table" and t or {}) do local s = STATKEY[k]; if s then out[s] = (out[s] or 0) + v end end
  return out
end
local function Score(st)
  local w, s = Weights(), 0
  for k, v in pairs(st) do s = s + (k == "ARMOR" and v * (w.ARMOR or 0.01) or v * (w[k] or 0.1)) end
  return s
end

-- Can this class wear this armor type at this level? (classID 4 = armor; subclass 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield)
local function CanWear(classID, sub, level)
  if classID ~= 4 then return false end
  local c = ClassKey()
  if sub == 0 or sub == 1 then return true end                                    -- misc (rings, necks, trinkets) and cloth
  if sub == 2 then return not (c == "MAGE" or c == "PRIEST" or c == "WARLOCK") end
  if sub == 3 then return c == "WARRIOR" or c == "PALADIN" or ((c == "HUNTER" or c == "SHAMAN") and level >= 40) end
  if sub == 4 then return (c == "WARRIOR" or c == "PALADIN") and level >= 40 end
  if sub == 6 then return c == "WARRIOR" or c == "PALADIN" or c == "SHAMAN" end
  return false
end

local function StatDiff(new, old)
  local parts = {}
  local w = Weights()
  local keys = {}
  for k in pairs(new) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return (w[a] or 0) > (w[b] or 0) end)
  for _, k in ipairs(keys) do
    local d = (new[k] or 0) - (old[k] or 0)
    if d > 0 and k ~= "ARMOR" and #parts < 3 then parts[#parts + 1] = "+" .. d .. " " .. STATWORD[k] end
  end
  return table.concat(parts, ", ")
end

-- Gear you can craft that beats what you wear. Returns up to max { id, name, icon, slot, big, text, rid, can }.
function LS.GearUpgrades(max)
  if not (TS and ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen)) then return {} end
  local level = (UnitLevel and UnitLevel("player")) or 1
  local found = {}
  for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    local sch = type(ri) == "table" and ri.learned ~= false and Safe(TS.GetRecipeSchematic, rid, false)
    local out = type(sch) == "table" and sch.outputItemID
    if out then
      local name, link, _, _, minLevel, _, _, _, equipLoc, icon, _, classID, sub = (GetItemInfo or function() end)(out)
      local slots = name and SLOTS[equipLoc or ""]
      if slots and (minLevel or 0) <= level and CanWear(classID, sub, level) then
        local new = Stats(link or ("item:" .. out))
        local ns = Score(new)
        -- compare with the weaker of the item's slots
        local worst, wslot, wstats
        for _, sl in ipairs(slots) do
          local cur = GetInventoryItemLink and GetInventoryItemLink("player", sl)
          local cs = cur and Stats(cur) or {}
          local sc = cur and Score(cs) or 0
          if not worst or sc < worst then worst, wslot, wstats = sc, sl, cs end
        end
        local emptySlot = not (GetInventoryItemLink and GetInventoryItemLink("player", wslot))
        if ns > 0 and (emptySlot or ns >= worst + math.max(2, worst * 0.2)) then
          local prev = found[wslot]
          if not prev or ns - worst > prev.gain then
            local big = worst == 0 or ns >= worst * 1.5 + 2
            local can = Safe(TS.GetCraftableCount, rid) or ri.numAvailable or 0
            local diff = StatDiff(new, wstats or {})
            found[wslot] = { id = out, rid = rid, name = name, icon = icon, slot = SLOTNAME[wslot] or "gear", big = big, gain = ns - worst,
              can = can, text = (big and "Big upgrade" or "Upgrade") .. " for your " .. (SLOTNAME[wslot] or "gear")
                .. (worst == 0 and " (nothing there now)" or "") .. (diff ~= "" and (": " .. diff .. " over what you wear") or "") .. "." }
          end
        end
      end
    end
  end
  local list = {}
  for _, u in pairs(found) do list[#list + 1] = u end
  table.sort(list, function(a, b) if a.big ~= b.big then return a.big end return a.gain > b.gain end)
  for i = #list, (max or 3) + 1, -1 do list[i] = nil end
  return list
end

-- Enchants for slots that have none (when the open profession is Enchanting).
local ENCHSLOT = { Bracer = 9, Chest = 5, Cloak = 15, Boots = 8, Gloves = 10, Shield = 17, ["2H Weapon"] = 16, Weapon = 16 }
local TIER = { Minor = 1, Lesser = 2, Greater = 4, Superior = 5, Major = 6 }
local EFFECT = { Strength = "STR", Agility = "AGI", Stamina = "STA", Intellect = "INT", Spirit = "SPI", Health = "STA", Mana = "INT" }
local function EnchantValue(effect)
  local tier, rest = effect:match("^(%a+) (.+)$")
  local t = TIER[tier or ""]
  if not t then rest, t = effect, 3 end
  local w = Weights()
  if rest == "Stats" then return t * 1.5 end
  local k = EFFECT[rest]
  if not k then return nil end
  local v = (w[k] or 0.1) * t
  if rest == "Health" or rest == "Mana" then v = v * 0.8 end
  return v, k
end
local function Unenchanted(slot)
  local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
  if not link then return false end
  local ench = link:match("item:%d+:(%d*)")
  return ench == nil or ench == "" or ench == "0", link
end

function LS.EnchantUpgrades(max)
  if LS.prof ~= "enchanting" or not (TS and ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen)) then return {} end
  local best = {}
  for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    local nm = type(ri) == "table" and ri.learned ~= false and ri.name
    local where, effect = nm and nm:match("^Enchant (.-) %- (.+)$")
    local slot = where and ENCHSLOT[where]
    if slot then
      local v, k = EnchantValue(effect)
      local bare, link = Unenchanted(slot)
      local fits = bare
      if fits and where == "2H Weapon" then
        local loc = select(9, (GetItemInfo or function() end)(link))
        fits = loc == "INVTYPE_2HWEAPON"
      end
      if fits and v and v >= 0.5 and (not best[slot] or v > best[slot].v) then
        local can = Safe(TS.GetCraftableCount, rid) or ri.numAvailable or 0
        best[slot] = { v = v, rid = rid, name = nm, icon = ri.icon, can = can, slot = SLOTNAME[slot],
          text = "Your " .. SLOTNAME[slot] .. " have no enchant" .. ((k and k == select(2, LS.MainStat())) and (": " .. (STATWORD[k] or "") .. " is your main stat") or "") .. "." }
      end
    end
  end
  local list = {}
  for _, b in pairs(best) do list[#list + 1] = b end
  table.sort(list, function(a, b) return a.v > b.v end)
  for i = #list, (max or 3) + 1, -1 do list[i] = nil end
  return list
end

-- Everything for the window and the card, worked out at most every 10 seconds per skill level and bag state.
local cache = {}
function LS.Advice(force, skill, guideRid)
  local now = GetTime and GetTime() or 0
  skill = skill or (LS.state and LS.state.skill)
  local key = tostring(LS.prof) .. ":" .. tostring(skill) .. ":" .. tostring(guideRid)
  if not force and cache.key == key and now - (cache.at or 0) < 10 then return cache.val end
  local np = LS.NextPoint(guideRid)
  local val = np and { next = np, sell = LS.SellAdvice(4), gear = LS.GearUpgrades(3), enchants = LS.EnchantUpgrades(3) } or nil
  cache.key, cache.at, cache.val = key, now, val
  return val
end
function LS.AdviceReset() cache.key = nil end

-- The craft card following the advice ("Let the craft card follow this advice"). The guide's recipe stays when it's already a
-- good choice: guaranteed, and either free or nothing guaranteed is free. Otherwise the advisor's pick takes the card.
-- With the window closed, the last pick for this step stands.
function LS.SmartPick(idx, guideRid, guideName, skill)
  local pd = LS.PDB()
  local adv = LS.Advice(false, skill, guideRid)
  if not adv then
    local a = pd.smart
    if a and a.step == idx then return a.rid, a.why end
    return nil
  end
  local np = adv.next
  local best, g = np.best, nil
  for _, c in ipairs(np.all) do if c.o.id == guideRid then g = c end end
  local rid, why
  if not (g and g.kind == "sure" and (g.free or not (best and best.kind == "sure" and best.free))) and best and best.o.id ~= guideRid then
    rid = best.o.id
    why = "LevelSmith's pick: " .. best.why .. " The guide says " .. tostring(guideName) .. "; turn this off in What next."
  end
  pd.smart = rid and { step = idx, rid = rid, why = why } or nil
  return rid, why
end

-- A respec or new talent point changes what counts as an upgrade.
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_EQUIPMENT_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() LS.AdviceReset() end)
end
