-- Desktop's own version of Advisor.lua, which DS LevelSmith keeps as it is. A fix that belongs in both goes in both files;
-- tests/desktop/test_client.py notices when the shared one changes and this one doesn't.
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
local TS = LS.TS or C_TradeSkillUI                                 -- Client.lua: the game's answers, kept for a moment
-- WoW Forever has only C_Item's version: the old global GetItemInfo is gone, and with it every gear tip.
local facts = {}                                                   -- by item id: they never change, and every refresh judges hundreds
local function ItemInfo(item)
  local f = C_Item and C_Item.GetItemInfo or GetItemInfo
  if not (f and item) then return nil end
  if type(item) ~= "number" then return f(item) end
  local t = facts[item]
  if not t then
    t = { f(item) }
    if not t[1] then return nil end                                -- not loaded yet
    facts[item] = t
  end
  return unpack(t, 1, 14)
end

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
    local green = o.diff == "easy" and (o.can or 0) >= 1                     -- green only when your bags already cover it
    if o.diff == "optimal" or o.diff == "medium" or green then
      local worth, buy = Costs(o)
      if (o.can or 0) < 1 and buy == 0 and o.mats and #o.mats > 0 then        -- your bags cover a craft: count how many
        local n
        for _, m in ipairs(o.mats) do
          if (m.per or 0) > 0 then local k = math.floor((m.have or 0) / m.per); n = n and math.min(n, k) or k end
        end
        if n and n >= 1 then o.can = n end
      end
      local free = (o.can or 0) >= 1
      local c = { o = o, kind = (o.diff == "optimal") and "sure" or (green and "low") or "likely", free = free, worth = worth, buy = buy,
                  guide = (o.id == guideRid) }
      if c.kind == "sure" then
        if free then
          c.tag = "Guaranteed · you can make " .. o.can .. " now"
          c.why = "A guaranteed point every craft, and you already have the materials for " .. Plural(o.can, "craft", "crafts") .. "."
        elseif buy then
          c.tag = "Guaranteed · about " .. LS.T.Money(buy) .. " a craft to buy"
          c.why = "A guaranteed point every craft. The materials you lack cost about " .. LS.T.Money(buy) .. " a craft."
        else
          c.tag = "Guaranteed · materials have no price yet"
          c.why = "A guaranteed point every craft. Some of its materials have no price yet."
        end
      elseif c.kind == "likely" then
        if free then
          c.tag = "Yellow · usually a point · you can make " .. o.can .. " now"
          c.why = "Yellow: a point most crafts, and it only uses materials you already have, so it costs you no gold."
        elseif buy then
          c.tag = "Yellow · usually a point · about " .. LS.T.Money(buy) .. " a craft to buy"
          c.why = "Yellow: a point most crafts, but you'd buy materials for it (about " .. LS.T.Money(buy) .. " a craft). An orange recipe gives a point every time for your gold."
        else
          c.tag = "Yellow · usually a point · materials have no price yet"
          c.why = "Yellow: a point most crafts, but you'd need to buy materials for it, and some have no price yet."
        end
      else
        c.tag = "Green · a point now and then · you can make " .. o.can .. " now"
        c.why = "Green: only a small chance of a point each craft. Worth it only if you have nothing better to do with these materials; otherwise they usually sell for more."
      end
      choices[#choices + 1] = c
    end
  end
  -- rank: guaranteed with your own materials (cheapest materials to give up first, the guide's own recipe on a tie), then
  -- guaranteed to buy (cheapest first), then yellow from your own materials. Yellow you'd have to buy for and green you
  -- can make are shown as other options, never as "best".
  local function rank(c)
    if c.kind == "sure" and c.free then return 1 end
    if c.kind == "sure" then return 2 end                    -- to buy for (priced ones first, see below)
    if c.kind == "likely" and c.free then return 3 end
    if c.kind == "likely" then return 4 end
    return 5                                                 -- green from your bags
  end
  table.sort(choices, function(a, b)
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    if a.guide ~= b.guide then return a.guide end
    local ka = (ra == 2 or ra == 4) and a.buy or a.worth
    local kb = (rb == 2 or rb == 4) and b.buy or b.worth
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
    if #others < 12 then others[#others + 1] = choices[i] end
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
  return LS.PDB(k).skill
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
-- Where each kind of item goes. Weapons: a two-hander is measured against your main hand and off hand together; off-hand
-- weapons only for classes that dual-wield; the ranged slot holds bows, guns, wands and, for Paladins, Shamans and Druids, relics.
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_SHIELD = { 17 },
  INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
local SLOTNAME = { [1] = "head", [2] = "neck", [3] = "shoulders", [5] = "chest", [6] = "waist", [7] = "legs", [8] = "feet",
  [9] = "wrists", [10] = "hands", [11] = "finger", [12] = "finger", [13] = "trinket", [14] = "trinket", [15] = "back", [16] = "weapon",
  [17] = "off hand", [18] = "ranged slot" }

-- Every class's three talent trees in the game's order, each with its role and how much each stat matters to it (main stats 1,
-- useful ones less). An item's overall value for you is the weighted sum of its stats. MDPS/RDPS: how much weapon damage per
-- second counts in the melee and ranged slots (melee specs live by their weapon; casters only care about a wand's).
-- Roles: tank, melee, ranged, caster, healer.
local SPECS = {   -- role and stat weights per spec (weapon DPS: MDPS melee, RDPS ranged; DEF defense skill)
  -- Sources: WoW Forever guides by Method, Icy Veins, Timesaver, Rankedboost and Skycoach (see README).
  WARRIOR = { { "Arms",          "melee",  { STR = 1, AGI = 0.6, STA = 0.5, AP = 0.5, MDPS = 7, RDPS = 0.3 } },
              { "Fury",          "melee",  { STR = 1, AGI = 0.6, STA = 0.5, AP = 0.5, MDPS = 7, RDPS = 0.3 } },
              { "Protection",    "tank",   { STA = 1, AGI = 1, STR = 0.6, DEF = 0.8, ARMOR = 0.04, AP = 0.3, MDPS = 3.5, RDPS = 0.3 } } },
  PALADIN = { { "Holy",          "healer", { INT = 1, SPI = 0.5, STA = 0.3, HEAL = 0.5, SP = 0.1, MDPS = 0.3 } },
              { "Protection",    "tank",   { STA = 1, DEF = 1.1, SP = 0.85, STR = 0.6, AGI = 0.6, INT = 0.3, ARMOR = 0.03, MDPS = 3.5 } },   -- holy damage is its threat
              { "Retribution",   "melee",  { STR = 1, AGI = 0.55, STA = 0.5, INT = 0.3, SP = 0.45, AP = 0.5, MDPS = 7 } } },
  HUNTER  = { { "Beast Mastery", "ranged", { AGI = 1, INT = 0.3, STA = 0.5, AP = 0.4, MDPS = 0.8, RDPS = 6 } },
              { "Marksmanship",  "ranged", { AGI = 1, INT = 0.3, STA = 0.5, AP = 0.4, MDPS = 0.8, RDPS = 6 } },
              { "Survival",      "melee",  { AGI = 1, STR = 0.5, STA = 0.4, INT = 0.3, SPI = 0.2, AP = 0.5, MDPS = 7, RDPS = 2 } } },   -- Forever: dual-wield melee
  ROGUE   = { { "Assassination", "melee",  { AGI = 1, STR = 0.5, STA = 0.4, AP = 0.5, MDPS = 7, RDPS = 0.3 } },
              { "Combat",        "melee",  { AGI = 1, STR = 0.5, STA = 0.4, AP = 0.5, MDPS = 7, RDPS = 0.3 } },
              { "Subtlety",      "melee",  { AGI = 1, STR = 0.5, STA = 0.4, AP = 0.5, MDPS = 7, RDPS = 0.3 } } },
  PRIEST  = { { "Discipline",    "healer", { INT = 1, SPI = 1, STA = 0.3, HEAL = 0.5, SP = 0.1, RDPS = 1.5 } },
              { "Holy",          "healer", { INT = 1, SPI = 1, STA = 0.3, HEAL = 0.5, SP = 0.1, RDPS = 1.5 } },
              { "Shadow",        "caster", { INT = 1, SPI = 0.8, STA = 0.6, SP = 1, RDPS = 1.5 } } },
  SHAMAN  = { { "Elemental",     "caster", { INT = 1, SPI = 0.3, STA = 0.5, SP = 1, MDPS = 0.5 } },
              { "Enhancement",   "melee",  { STR = 1, AGI = 0.7, STA = 0.5, INT = 0.3, AP = 0.5, MDPS = 7 } },
              { "Restoration",   "healer", { INT = 1, SPI = 0.5, STA = 0.3, HEAL = 0.5, SP = 0.1, MDPS = 0.3 } } },
  MAGE    = { { "Arcane",        "caster", { INT = 1, SPI = 0.65, STA = 0.5, SP = 1, RDPS = 1.5 } },
              { "Fire",          "caster", { INT = 1, SPI = 0.65, STA = 0.5, SP = 1, RDPS = 1.5 } },
              { "Frost",         "caster", { INT = 1, SPI = 0.65, STA = 0.5, SP = 1, RDPS = 1.5 } } },
  WARLOCK = { { "Affliction",    "caster", { SP = 1, INT = 0.8, STA = 0.7, SPI = 0.3, RDPS = 1.5 } },     -- "prioritize +spell damage" (Method)
              { "Demonology",    "caster", { SP = 0.9, INT = 0.8, STA = 0.75, SPI = 0.3, RDPS = 1.5 } },
              { "Destruction",   "caster", { SP = 1, INT = 0.85, STA = 0.65, SPI = 0.3, RDPS = 1.5 } } },
  DRUID   = { { "Balance",       "caster", { INT = 1, SPI = 0.6, STA = 0.4, SP = 1 } },
              { "Feral",         "melee",  { AGI = 1, STR = 0.9, STA = 0.8, ARMOR = 0.02, AP = 0.4 } },     -- forms ignore weapon damage
              { "Restoration",   "healer", { INT = 1, SPI = 1, STA = 0.3, HEAL = 0.5, SP = 0.1 } } },
}
local CLASSDEFAULT = {   -- before talents (and if the game won't say): what levels each class best
  WARRIOR = 1, PALADIN = 3, HUNTER = 1, ROGUE = 2, PRIEST = 3, SHAMAN = 2, MAGE = 3, WARLOCK = 1, DRUID = 2,
}
local CLASSWORD = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
LS.SPECS, LS.CLASSWORD = SPECS, CLASSWORD
local STATKEY = { ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SP", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
  ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF" }
local STATWORD = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit", ARMOR = "Armor",
  SP = "Spell Power", HEAL = "Healing", AP = "Attack Power", DPS = "damage per second", DEF = "Defense" }

local function ClassKey()
  if not UnitClass then return "WARRIOR" end
  local _, c = UnitClass("player")                  -- (not "UnitClass and UnitClass(...)": that keeps only the first value)
  return c or "WARRIOR"
end
LS.ClassKey = ClassKey

-- Points spent in a talent tree, from either shape of GetTalentTabInfo: (name, icon, points, ...) on classic clients,
-- (id, name, description, icon, points, ...) on newer ones.
local function TreePoints(i)
  if not GetTalentTabInfo then return 0 end
  local t = { pcall(GetTalentTabInfo, i) }
  if not t[1] then return 0 end
  local pts = (type(t[2]) == "number" and type(t[3]) == "string") and t[6] or t[4]
  return type(pts) == "number" and pts or 0
end

-- WoW Forever keeps talents in the newer trait system: one tree per class whose three parts are groups, each with the points spent in it.
-- Returns the part with the most points, or nil while the game doesn't say.
local function ReadTree(trees)
  local S, C = C_SpecializationInfo, C_Traits
  local config = S.GetCombatConfigIDForSpecGroup(S.GetActiveSpecGroup() or 1)
  local info = config and C.GetConfigInfo(config)
  local tree = info and info.treeIDs and info.treeIDs[1]
  local groups = tree and C.GetGroupDisplayInfoByTreeID(tree)
  if not groups or #groups ~= #trees then return nil end
  local order, ids = {}, {}
  for i, g in ipairs(groups) do order[i] = g; ids[i] = g.groupID end
  table.sort(order, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
  local spent = {}
  for _, g in ipairs(C.GetGroupCurrencyInfo(config, ids) or {}) do
    local c = g.currencyInfos and g.currencyInfos[1]
    spent[g.traitNodeGroupID] = c and c.spent or 0
  end
  local best, bp = nil, 0
  for i, g in ipairs(order) do
    local p, at = spent[g.groupID] or 0, i
    for k, t in ipairs(trees) do if g.displayName == t[1] then at = k end end
    if p > bp then best, bp = at, p end
  end
  return best
end
local tree, treeAt, treeClass
local function TalentTree(trees)
  if not (C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup and C_Traits and C_Traits.GetGroupCurrencyInfo) then return nil end
  local now = GetTime and GetTime() or 0
  if treeAt and now - treeAt < 30 and treeClass == trees then return tree end           -- asked for every stat of every item
  local ok, t = pcall(ReadTree, trees)
  tree, treeAt, treeClass = ok and t or nil, now, trees
  return tree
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
  local mine = TalentTree(trees)
  if mine then return mine, trees[mine][1], "talents" end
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
local function SpecRow()
  local i = LS.Spec()
  local trees = SPECS[ClassKey()] or SPECS.WARRIOR
  return trees[i] or trees[1]
end
function LS.Role() return SpecRow()[2] end
local function Weights() return SpecRow()[3] end
function LS.MainStat()
  local best, bw
  for k, w in pairs(Weights()) do
    if (k == "STR" or k == "AGI" or k == "INT" or k == "SPI") and (not bw or w > bw) then best, bw = k, w end
  end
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
-- What armor is worth by role when a spec doesn't say (per point of armor, in stat points): more for those who get hit. Most
-- crafted gear at low skill has armor and no stats, so without this it would never count as an upgrade.
local ROLEARMOR = { tank = 0.04, melee = 0.03, ranged = 0.025, caster = 0.015, healer = 0.015 }
-- An item's overall value to your spec in a slot (weapon damage counts by slot: ranged, main hand, half in the off hand).
local function Score(st, slot)
  local w, s = Weights(), 0
  for k, v in pairs(st) do
    if k == "DPS" then
      local dw = (slot == 18) and (w.RDPS or 0) or (w.MDPS or 0)
      if slot == 17 then dw = dw * 0.5 end
      s = s + v * dw
    elseif k == "ARMOR" then s = s + v * (w.ARMOR or ROLEARMOR[LS.Role()] or 0.02)
    else s = s + v * (w[k] or 0.1) end
  end
  return s
end
LS.ItemScore = function(item, slot) return Score(Stats(item), slot) end

-- What each class can use. Armor subclass: 0 misc (rings, necks, trinkets, held items), 1 cloth, 2 leather, 3 mail, 4 plate,
-- 6 shield, 7 libram, 8 idol, 9 totem. Weapon subclass: 0/1 axes, 2 bows, 3 guns, 4/5 maces, 6 polearms, 7/8 swords, 10 staves,
-- 13 fist weapons, 15 daggers, 16 thrown, 18 crossbows, 19 wands.
local WEAPONS = {
  WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
  HUNTER  = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },        ROGUE   = { 2, 3, 4, 7, 13, 15, 16, 18 },
  PRIEST  = { 4, 10, 15, 19 }, SHAMAN = { 0, 1, 4, 5, 10, 13, 15 }, MAGE = { 7, 10, 15, 19 }, WARLOCK = { 7, 10, 15, 19 },
  DRUID   = { 4, 5, 10, 13, 15 },
}
local RELIC = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" }
local function DualWield(level)
  local c = ClassKey()
  return c == "ROGUE" or ((c == "WARRIOR" or c == "HUNTER") and level >= 20)
end
local function CanUse(classID, sub, equipLoc, level)
  local c = ClassKey()
  if classID == 4 then
    if sub == 0 or sub == 1 then return true end
    if sub == 2 then return not (c == "MAGE" or c == "PRIEST" or c == "WARLOCK") end
    if sub == 3 then return c == "WARRIOR" or c == "PALADIN" or ((c == "HUNTER" or c == "SHAMAN") and level >= 40) end
    if sub == 4 then return (c == "WARRIOR" or c == "PALADIN") and level >= 40 end
    if sub == 6 then return c == "WARRIOR" or c == "PALADIN" or c == "SHAMAN" end
    if RELIC[sub] then return RELIC[sub] == c end
    return false
  end
  if classID == 2 then
    for _, ok in ipairs(WEAPONS[c] or {}) do if ok == sub then
      if equipLoc == "INVTYPE_WEAPONOFFHAND" then return DualWield(level) end
      return true
    end end
  end
  return false
end
LS.CanUse = CanUse

local function StatDiff(new, old)
  local parts = {}
  local w = Weights()
  local keys = {}
  for k in pairs(new) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local wa, wb = (a == "DPS") and 9 or (w[a] or 0), (b == "DPS") and 9 or (w[b] or 0)
    if wa ~= wb then return wa > wb end
    return a < b
  end)
  for _, k in ipairs(keys) do
    local d = (new[k] or 0) - (old[k] or 0)
    if d > 0 and #parts < 3 then                                     -- armor sorts last: listed when there's room
      if k == "DPS" then
        if (k == "DPS" and ((w.MDPS or 0) + (w.RDPS or 0)) >= 1) then parts[#parts + 1] = string.format("+%.1f damage per second", d) end
      else parts[#parts + 1] = "+" .. d .. " " .. STATWORD[k] end
    end
  end
  return table.concat(parts, ", ")
end

local function Linked(slot) return GetInventoryItemLink and GetInventoryItemLink("player", slot) end
local function EquipLocOf(link) return link and select(9, ItemInfo(link)) end

-- Would this item be an upgrade, and where? Returns { slot, gain, big, text } or nil. Works for any item the game can describe.
local function Evaluate(itemID, level)
  -- what the game knows without loading the item: cloth, bags and what your class can't wear need no further look
  if C_Item and C_Item.GetItemInfoInstant then
    local ok, id, _, _, loc, _, class, kind = pcall(C_Item.GetItemInfoInstant, itemID)
    if ok and id and loc and not (SLOTS[loc] and CanUse(class, kind, loc, level)) then return nil end
  end
  local name, link, _, _, minLevel, _, _, _, equipLoc, icon, _, classID, sub = ItemInfo(itemID)
  if not name then                                         -- not loaded yet: ask the game; the advice refreshes when it arrives
    if C_Item and C_Item.RequestLoadItemDataByID and LS.requested and not LS.requested[itemID] then
      LS.requested[itemID] = true
      LS.waitingItems, LS.waitingGear = true, true
      pcall(C_Item.RequestLoadItemDataByID, itemID)
    end
    return nil
  end
  local slots = SLOTS[equipLoc or ""]
  if not slots or (minLevel or 0) > level or not CanUse(classID, sub, equipLoc, level) then return nil end
  local new = Stats(link or ("item:" .. itemID))
  local mainLoc = EquipLocOf(Linked(16))
  local best
  for _, sl in ipairs(slots) do
    local okSlot = true
    if sl == 17 and (equipLoc == "INVTYPE_WEAPON") and not DualWield(level) then okSlot = false end
    if sl == 17 and mainLoc == "INVTYPE_2HWEAPON" and equipLoc ~= "INVTYPE_2HWEAPON" then okSlot = false end      -- no off hand with a two-hander
    if okSlot then
      local cur, cs, worst
      if equipLoc == "INVTYPE_2HWEAPON" then
        local a, b = Linked(16), Linked(17)
        cs = a and Stats(a) or {}
        worst = (a and Score(cs, 16) or 0) + (b and Score(Stats(b), 17) or 0)
        cur = a or b
      else
        cur = Linked(sl)
        cs = cur and Stats(cur) or {}
        worst = cur and Score(cs, sl) or 0
      end
      local ns = Score(new, sl)
      local empty = not cur
      local need = math.max(0.5, level * 0.05)                     -- worth mentioning: about +1 stat at level 20, +3 at 60
      if ns > 0 and (empty or ns >= worst + math.max(need, worst * 0.1)) and (not best or ns - worst > best.gain) then
        -- "big" only when the stats say so: an empty slot filled with a few points of armor is an upgrade, not a big one
        local big = (empty and ns >= need * 3) or (not empty and ns >= worst * 1.5 + need)
        local diff = StatDiff(new, cs)
        local slotName = SLOTNAME[sl] or "gear"
        local text
        if empty then
          text = (big and "Big upgrade: fills" or "Fills") .. " your empty " .. slotName .. " slot" .. (diff ~= "" and (": " .. diff) or "") .. "."
        else
          text = (big and "Big upgrade" or "Upgrade") .. " for your " .. slotName .. (diff ~= "" and (": " .. diff .. " over what you have") or "") .. "."
        end
        best = { id = itemID, name = name, icon = icon, slot = slotName, gain = ns - worst, big = big, empty = empty, text = text }
      end
    end
  end
  return best
end

-- Gear you can craft that beats what you wear (the open profession's recipes). Returns up to max upgrades, big ones first.
function LS.GearUpgrades(max)
  if not (TS and ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen)) then return {} end
  local level = (UnitLevel and UnitLevel("player")) or 1
  local found, byRid = {}, {}
  for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    local sch = type(ri) == "table" and ri.learned ~= false and Safe(TS.GetRecipeSchematic, rid, false)
    local out = type(sch) == "table" and sch.outputItemID
    local u = out and Evaluate(out, level)
    if u then
      u.rid, u.can = rid, Safe(TS.GetCraftableCount, rid) or ri.numAvailable or 0
      byRid[rid] = u
      if not found[u.slot] or u.gain > found[u.slot].gain then found[u.slot] = u end
    end
  end
  local list = {}
  for _, u in pairs(found) do list[#list + 1] = u end
  table.sort(list, function(a, b) if a.big ~= b.big then return a.big end return a.gain > b.gain end)
  for i = #list, (max or 3) + 1, -1 do list[i] = nil end
  list.byRid = byRid                                       -- every recipe whose item is an upgrade, for the craft card
  return list
end

-- Class and spec items WoW Forever's crafters make (Enchanting relics, trinkets, wands, staves and orbs; Engineering scopes),
-- with the role or spec each suits and about the skill each needs. Item ids let the game describe them (level, stats, icon).
-- Effect-only items (relics, trinkets) are suggested for an empty slot; ones with stats are judged like any gear.
LS.CLASSITEMS = {
  -- relics
  { id = 249396, name = "Mystic Mushroom",               class = "DRUID",   specs = { Balance = 1, Restoration = 1 }, skill = 130, effect = "+5% Spirit" },
  { id = 249441, name = "Talons of Wrath",               class = "DRUID",   specs = { Balance = 1 },                  skill = 210, effect = "a chance to restore mana when you cast Wrath" },
  { id = 220606, name = "Idol of the Dream",             class = "DRUID",   specs = { Feral = 1 },                    skill = 300, effect = "Rip lasts 2 seconds longer" },
  { id = 279251, name = "Idol of the Ursine Twins",      class = "DRUID",   specs = { Feral = 1 },                    skill = 300, effect = "Lacerate can reset Mangle's cooldown" },
  { id = 279250, name = "Idol of Swiftness",             class = "DRUID",   specs = { Restoration = 1 },              skill = 300, effect = "Swiftmend's cooldown is 3 seconds shorter" },
  { id = 249397, name = "Tenets of the Silver Hand",     class = "PALADIN", specs = { Protection = 1, Retribution = 1, Holy = 1 }, skill = 130, effect = "+1% damage against Undead" },
  { id = 249442, name = "Libram of Invocation",          class = "PALADIN", specs = { Retribution = 1, Protection = 1 }, skill = 210, effect = "Seals cost 5% less mana" },
  { id = 279247, name = "Steadfast Libram",              class = "PALADIN", specs = { Protection = 1 },               skill = 300, effect = "+30% block value while Holy Shield is up" },
  { id = 279248, name = "Libram of Infusion",            class = "PALADIN", specs = { Holy = 1 },                     skill = 300, effect = "+6% critical chance on Holy Shock" },
  { id = 228175, name = "Libram of Holy Alacrity",       class = "PALADIN", specs = { Holy = 1 },                     skill = 300, effect = "Holy Shock speeds up your next Holy Light" },
  { id = 249398, name = "Polished Driftwood Icon",       class = "SHAMAN",  specs = { Elemental = 1, Restoration = 1 }, skill = 130, effect = "8% of your mana regeneration continues while casting" },
  { id = 249443, name = "Totem of Ancestral Protection", class = "SHAMAN",  specs = { Enhancement = 1 },              skill = 210, effect = "Grounding Totem's cooldown is 1 second shorter" },
  { id = 228176, name = "Totem of Thunder",              class = "SHAMAN",  specs = { Elemental = 1 },                skill = 300, effect = "+1% critical chance on Lightning Bolt" },
  { id = 279249, name = "Totem of Urgency",              class = "SHAMAN",  specs = { Restoration = 1 },              skill = 300, effect = "+4% critical chance on Lesser Healing Wave" },
  -- trinkets
  { id = 249470, name = "Molten Heart of the Mountain",  roles = { melee = 1, ranged = 1, tank = 1 }, skill = 265, effect = "+55 attack power for 15 seconds" },
  { id = 249469, name = "Frozen Heart of the Mountain",  classSpecs = { MAGE = { Frost = 1 }, WARLOCK = { Affliction = 1, Demonology = 1, Destruction = 1 }, PRIEST = { Shadow = 1 } },
    skill = 265, effect = "up to +29 Frost and Shadow damage for 15 seconds" },
  { id = 249473, name = "Dormant Heart of the Mountain", roles = { healer = 1 }, skill = 265, effect = "up to +40 healing on your big heals for 15 seconds" },
}
-- With stats, judged like any gear: wands, staves and off-hand orbs (Enchanting), and scopes for hunters (Engineering).
LS.STATCRAFTS = { 11287, 11288, 11289, 217287, 249144, 249234, 249232, 249237, 249385,     -- wands
                  249392, 249393, 249453, 249454, 249394, 249395 }                          -- staves, orbs
LS.SCOPES = { { 4405, "Crude Scope", 70 }, { 4406, "Standard Scope", 115 }, { 4407, "Accurate Scope", 180 },
              { 10546, "Deadly Scope", 210 }, { 10548, "Sniper Scope", 240 }, { 279272, "SAF-T Ultra Precision Scope", 300 } }
local MAKER = { relic = "an enchanter", trinket = "an enchanter" }

local function SuitsMe(it)
  local c = ClassKey()
  local _, spec = LS.Spec()
  if it.class and it.class ~= c then return false end
  if it.specs and not it.specs[spec] then return false end
  if it.roles and not it.roles[LS.Role()] then return false end
  if it.classSpecs then local cs = it.classSpecs[c]; if not (cs and cs[spec]) then return false end end
  return true
end

-- Class items for your spec: relics and trinkets for an empty slot, and crafted wands, staves, orbs and scopes that beat what
-- you have. Marked "ask" with who makes them, unless the open profession knows the recipe (then "can make").
function LS.ClassItemUpgrades(max)
  local level = (UnitLevel and UnitLevel("player")) or 1
  local cap = level * 6 + 30
  local known = {}
  if TS and ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then
    for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
      local ri = Safe(TS.GetRecipeInfo, rid)
      if type(ri) == "table" and ri.learned ~= false and ri.name then
        local k = { rid = rid, can = Safe(TS.GetCraftableCount, rid) or 0 }
        local sch = Safe(TS.GetRecipeSchematic, rid, false)
        known[ri.name] = k
        if type(sch) == "table" and sch.outputItemID then known[sch.outputItemID] = k end        -- names differ by language
      end
    end
  end
  local out = {}
  local function fits(id, skill)
    local name, _, _, _, minLevel = ItemInfo(id)
    if name and minLevel then return minLevel <= level end
    return skill <= cap
  end
  -- relics and trinkets: an empty slot, the best fitting one (highest skill)
  local pick = {}
  for _, it in ipairs(LS.CLASSITEMS) do
    if SuitsMe(it) and fits(it.id, it.skill) then
      local kind = it.class and "relic" or "trinket"
      local free = (kind == "relic") and not Linked(18) or (kind == "trinket" and (not Linked(13) or not Linked(14)))
      if free and (not pick[kind] or it.skill > pick[kind].skill) then pick[kind] = it end
    end
  end
  for kind, it in pairs(pick) do
    local k = known[it.id] or known[it.name]
    local icon = select(10, ItemInfo(it.id)) or 133434
    out[#out + 1] = { id = it.id, name = it.name, icon = icon, slot = kind == "relic" and "relic slot" or "trinket", big = true, gain = 50,
      ask = not k, maker = MAKER[kind], rid = k and k.rid, can = k and k.can,
      text = "Your " .. (kind == "relic" and "relic slot is" or "trinket slot is") .. " empty: it suits your " .. LS.SpecName() .. " (" .. it.effect .. ")." }
  end
  -- crafted gear with stats (wands, staves, orbs)
  for _, id in ipairs(LS.STATCRAFTS) do
    local u = Evaluate(id, level)
    if u then
      local k = known[id] or known[u.name]
      u.ask, u.maker, u.rid, u.can = not k, "an enchanter", k and k.rid, k and k.can
      out[#out + 1] = u
    end
  end
  -- hunters: a scope on a bare bow, gun or crossbow
  if ClassKey() == "HUNTER" then
    local link = Linked(18)
    local loc = EquipLocOf(link)
    local ench = link and link:match("item:%d+:(%d*)")
    if link and (loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT") and (ench == nil or ench == "" or ench == "0") then
      local best
      for _, sc in ipairs(LS.SCOPES) do if fits(sc[1], sc[3]) then best = sc end end
      if best then
        local k = known[best[1]] or known[best[2]]
        out[#out + 1] = { id = best[1], name = best[2], icon = select(10, ItemInfo(best[1])) or 134441, slot = "ranged slot",
          big = true, gain = 40, ask = not k, maker = "an engineer", rid = k and k.rid, can = k and k.can, scope = true,
          text = "Your ranged weapon has no scope: anyone can attach one. Buy it at the auction house or ask an engineer." }
      end
    end
  end
  -- one per slot, best first
  local seen, list = {}, {}
  table.sort(out, function(a, b) if a.big ~= b.big then return a.big end return (a.gain or 0) > (b.gain or 0) end)
  for _, u in ipairs(out) do if not seen[u.slot] then seen[u.slot] = true; list[#list + 1] = u end end
  for i = #list, (max or 3) + 1, -1 do list[i] = nil end
  return list
end

-- WoW Forever's enchants by slot, with about the Enchanting skill each needs (from the 1.60.1 client data; credit: the
-- SkillUp Forever project's published extracts). Used to suggest enchants to ask an enchanter for.
LS.ENCHANTS = {
  ["2H Weapon"] = { { "Lesser Intellect", 100 }, { "Lesser Spirit", 110 }, { "Minor Impact", 110 }, { "Lesser Impact", 150 }, { "Impact", 200 }, { "Lesser Agility", 210 }, { "Lesser Strength", 220 }, { "Greater Impact", 240 }, { "Grand Arcanist", 280 }, { "Grand Inquisitor", 280 }, { "Agility", 290 }, { "Strength", 290 }, { "Superior Impact", 295 }, { "Major Intellect", 300 }, { "Major Spirit", 300 }, { "Mighty Healing Power", 300 }, { "Mighty Spell Power", 300 }, { "Spellblasting", 300 } },
  ["Boots"] = { { "Minor Agility", 125 }, { "Minor Stamina", 130 }, { "Lesser Agility", 160 }, { "Lesser Stamina", 170 }, { "Lesser Spirit", 190 }, { "Stamina", 215 }, { "Minor Speed", 225 }, { "Agility", 235 }, { "Greater Stamina", 260 }, { "Spirit", 275 }, { "Speed", 280 }, { "Greater Agility", 295 } },
  ["Bracer"] = { { "Inferior Stamina", 1 }, { "Minor Deflect", 60 }, { "Minor Spirit", 60 }, { "Minor Intellect", 70 }, { "Minor Stamina", 80 }, { "Minor Strength", 80 }, { "Minor Healing Power", 90 }, { "Minor Agility", 95 }, { "Lesser Spirit", 120 }, { "Lesser Stamina", 135 }, { "Lesser Agility", 140 }, { "Lesser Strength", 140 }, { "Lesser Intellect", 155 }, { "Spirit", 165 }, { "Lesser Deflection", 170 }, { "Stamina", 170 }, { "Strength", 180 }, { "Agility", 190 }, { "Lesser Healing Power", 205 }, { "Intellect", 210 }, { "Greater Spirit", 220 }, { "Deflection", 235 }, { "Greater Agility", 240 }, { "Greater Strength", 240 }, { "Greater Stamina", 245 }, { "Greater Intellect", 255 }, { "Superior Spirit", 270 }, { "Mana Regeneration", 290 }, { "Superior Agility", 295 }, { "Superior Strength", 295 }, { "Greater Spellpower", 300 }, { "Healing Power", 300 }, { "Spell Power", 300 }, { "Superior Deflection", 300 }, { "Superior Intellect", 300 }, { "Superior Stamina", 300 } },
  ["Chest"] = { { "Minor Intellect", 20 }, { "Inferior Stamina", 50 }, { "Minor Absorption", 70 }, { "Lesser Intellect", 80 }, { "Lesser Stamina", 85 }, { "Stamina", 125 }, { "Lesser Absorption", 145 }, { "Intellect", 150 }, { "Minor Stats", 155 }, { "Greater Stamina", 160 }, { "Retricutioner", 180 }, { "Greater Intellect", 185 }, { "Lesser Stats", 200 }, { "Absorption", 220 }, { "Superior Stamina", 220 }, { "Superior Intellect", 230 }, { "Stats", 245 }, { "Major Stamina", 275 }, { "Major Intellect", 290 }, { "Greater Stats", 300 }, { "Living Stats", 300 } },
  ["Cloak"] = { { "Minor Resistance", 75 }, { "Minor Protection", 90 }, { "Minor Agility", 110 }, { "Lesser Protection", 120 }, { "Lesser Fire Resistance", 130 }, { "Lesser Shadow Resistance", 135 }, { "Defense", 155 }, { "Fire Resistance", 175 }, { "Greater Defense", 205 }, { "Resistance", 205 }, { "Lesser Agility", 225 }, { "Greater Resistance", 265 }, { "Superior Defense", 285 }, { "Agility", 300 }, { "Dodge", 300 }, { "Greater Fire Resistance", 300 }, { "Greater Nature Resistance", 300 }, { "Stealth", 300 }, { "Subtlety", 300 } },
  ["Gloves"] = { { "Fishing", 145 }, { "Herbalism", 145 }, { "Mining", 145 }, { "Skinning", 200 }, { "Agility", 210 }, { "Advanced Mining", 215 }, { "Advanced Herbalism", 225 }, { "Strength", 225 }, { "Advanced Skinning", 250 }, { "Minor Haste", 250 }, { "Riding Skill", 250 }, { "Greater Agility", 270 }, { "Greater Strength", 295 }, { "Lotus Claw", 295 }, { "Arcane Power", 300 }, { "Fire Power", 300 }, { "Frost Power", 300 }, { "Healing Power", 300 }, { "Holy Power", 300 }, { "Natural Power", 300 }, { "Shadow Power", 300 }, { "Superior Agility", 300 }, { "Superior Strength", 300 }, { "Threat", 300 } },
  ["Necklace"] = { { "Agility", 210 }, { "Deflection", 210 }, { "Healing Power", 210 }, { "Spell Power", 210 }, { "Strength", 210 } },
  ["Off-Hand"] = { { "Excellent Spirit", 300 }, { "Superior Intellect", 300 }, { "Wisdom", 300 } },
  ["Shield"] = { { "Minor Stamina", 110 }, { "Lesser Protection", 115 }, { "Lesser Spirit", 135 }, { "Lesser Stamina", 155 }, { "Spirit", 180 }, { "Lesser Block", 195 }, { "Stamina", 210 }, { "Greater Spirit", 230 }, { "Frost Resistance", 235 }, { "Greater Stamina", 265 }, { "Superior Spirit", 280 }, { "Critical Strike", 300 }, { "Excellent Stamina", 300 }, { "Law of Nature", 300 } },
  ["Weapon"] = { { "Minor Beastslayer", 90 }, { "Minor Striking", 100 }, { "Insight", 140 }, { "Recovery", 140 }, { "Revelation", 140 }, { "Lesser Striking", 145 }, { "Lesser Beastslayer", 175 }, { "Lesser Elemental Slayer", 175 }, { "Dismantle", 180 }, { "Winter's Might", 190 }, { "Striking", 195 }, { "Demonslaying", 230 }, { "Greater Striking", 245 }, { "Fiery Weapon", 265 }, { "Grand Crusader", 280 }, { "Grand Sorcerer", 280 }, { "Icy Chill", 285 }, { "Agility", 290 }, { "Strength", 290 }, { "Unholy Weapon", 295 }, { "Crusader", 300 }, { "Healing Power", 300 }, { "Lifestealing", 300 }, { "Mighty Intellect", 300 }, { "Mighty Spirit", 300 }, { "Spell Power", 300 }, { "Superior Striking", 300 } },
}

-- Which equipped slot each kind of enchant goes on, and what the item there must be.
local ENCHSLOT = { Bracer = 9, Chest = 5, Cloak = 15, Boots = 8, Gloves = 10, Shield = 17, ["2H Weapon"] = 16, Weapon = 16,
  Necklace = 2, ["Off-Hand"] = 17 }
local NEEDLOC = { Shield = "INVTYPE_SHIELD", ["2H Weapon"] = "INVTYPE_2HWEAPON", ["Off-Hand"] = "INVTYPE_HOLDABLE" }
-- WoW Forever's own enchant amounts (game version 1.60.1, as listed by Rankedboost and Blizzard Watch). Stat enchants only;
-- spell power, healing, weapon damage and effects are handled in EnchantValue.
local AMOUNT = {
  Bracer = { ["Inferior Stamina"] = 2, ["Minor Stamina"] = 3, ["Minor Spirit"] = 3, ["Minor Strength"] = 3, ["Minor Agility"] = 3,
    ["Minor Intellect"] = 3, ["Lesser Spirit"] = 4, ["Lesser Stamina"] = 4, ["Lesser Strength"] = 4, ["Lesser Agility"] = 4,
    ["Lesser Intellect"] = 3, Spirit = 5, Stamina = 5, Strength = 5, Agility = 5, Intellect = 5, ["Greater Spirit"] = 7,
    ["Greater Agility"] = 7, ["Greater Strength"] = 7, ["Greater Stamina"] = 7, ["Greater Intellect"] = 7, ["Superior Spirit"] = 9,
    ["Superior Agility"] = 9, ["Superior Strength"] = 9, ["Superior Intellect"] = 9, ["Superior Stamina"] = 9,
    ["Minor Deflect"] = 3, ["Lesser Deflection"] = 5, Deflection = 7, ["Superior Deflection"] = 9 },
  Boots = { ["Minor Agility"] = 3, ["Minor Stamina"] = 3, ["Lesser Agility"] = 4, ["Lesser Stamina"] = 4, ["Lesser Spirit"] = 4,
    Stamina = 5, Agility = 5, Spirit = 5, ["Greater Stamina"] = 7, ["Greater Agility"] = 7 },
  Chest = { ["Minor Intellect"] = 2, ["Inferior Stamina"] = 2, ["Lesser Intellect"] = 3, ["Lesser Stamina"] = 3, Stamina = 4,
    Intellect = 4, ["Greater Stamina"] = 6, ["Greater Intellect"] = 6, ["Superior Stamina"] = 8, ["Superior Intellect"] = 8,
    ["Major Stamina"] = 10, ["Major Intellect"] = 10, ["Minor Stats"] = 1, ["Lesser Stats"] = 2, Stats = 3, ["Greater Stats"] = 4 },
  Cloak = { ["Minor Agility"] = 1, ["Lesser Agility"] = 3, Agility = 5,
    ["Minor Protection"] = 10, ["Lesser Protection"] = 20, Defense = 30, ["Greater Defense"] = 60, ["Superior Defense"] = 70 },   -- armor
  Gloves = { Agility = 7, Strength = 7, ["Greater Agility"] = 10, ["Greater Strength"] = 10, ["Superior Agility"] = 15, ["Superior Strength"] = 15 },
  Shield = { ["Minor Stamina"] = 3, ["Lesser Stamina"] = 5, Stamina = 7, ["Greater Stamina"] = 9, ["Excellent Stamina"] = 12,
    ["Lesser Spirit"] = 3, Spirit = 5, ["Greater Spirit"] = 7, ["Superior Spirit"] = 9, ["Lesser Protection"] = 30 },             -- armor
  Necklace = { Agility = 5, Strength = 5, Deflection = 5 },
  ["Off-Hand"] = { ["Excellent Spirit"] = 12, ["Superior Intellect"] = 9 },
  Weapon = { Agility = 15, Strength = 15, ["Mighty Intellect"] = 22, ["Mighty Spirit"] = 22,
    ["Minor Striking"] = 1, ["Lesser Striking"] = 2, Striking = 3, ["Greater Striking"] = 4, ["Superior Striking"] = 5 },
  ["2H Weapon"] = { ["Lesser Intellect"] = 5, ["Lesser Spirit"] = 5, ["Major Intellect"] = 9, ["Major Spirit"] = 9,
    ["Lesser Agility"] = 15, ["Lesser Strength"] = 15, Agility = 25, Strength = 25,
    ["Minor Impact"] = 4, ["Lesser Impact"] = 5, Impact = 6, ["Greater Impact"] = 7, ["Superior Impact"] = 9 },
}
local TIER = { Inferior = 2, Minor = 3, Lesser = 4, Greater = 7, Superior = 9, Major = 10, Excellent = 12, Mighty = 22 }  -- if not listed
local STATNAME = { Strength = "STR", Agility = "AGI", Stamina = "STA", Intellect = "INT", Spirit = "SPI" }
-- Spell power and healing enchants: { spell power } or { healing, spell damage } (Forever's healing ones add a third as damage).
local SPELLAMT = { Necklace = 6, Weapon = 30, ["2H Weapon|Mighty Spell Power"] = 55, ["2H Weapon|Spellblasting"] = 65, ["Bracer|Greater Spellpower"] = 16 }
local HEALAMT = { Necklace = { 11, 4 }, ["Bracer|Minor Healing Power"] = { 8, 3 }, ["Bracer|Lesser Healing Power"] = { 16, 6 },
  ["Bracer|Healing Power"] = { 24, 8 }, Gloves = { 35, 12 }, Weapon = { 55, 19 }, ["2H Weapon|Mighty Healing Power"] = { 100, 34 } }
-- School damage enchants (+20 on gloves, +15 Frost on Winter's Might): only for specs that cast that school; the number is
-- about how much of their damage it covers (most Destruction warlocks cast Shadow Bolt; Balance splits Arcane and Nature).
local SCHOOL = {
  ["Arcane Power"]   = { MAGE = { Arcane = 0.6 }, DRUID = { Balance = 0.6 } },
  ["Fire Power"]     = { MAGE = { Fire = 0.9 }, WARLOCK = { Destruction = 0.3 } },
  ["Frost Power"]    = { MAGE = { Frost = 0.95 } },
  ["Winter's Might"] = { MAGE = { Frost = 0.95 } },
  ["Shadow Power"]   = { WARLOCK = { Affliction = 0.85, Demonology = 0.85, Destruction = 0.85 }, PRIEST = { Shadow = 1 } },
  ["Natural Power"]  = { DRUID = { Balance = 0.5 }, SHAMAN = { Elemental = 0.85 } },
  ["Holy Power"]     = { PALADIN = { Protection = 1 } },
}
local SCHOOLAMT = { ["Winter's Might"] = 15 }
-- Not obtainable in WoW Forever (Season of Discovery recipes left in the game files), or only useful against one kind of foe.
local SKIP = { ["Grand Crusader"] = true, ["Grand Arcanist"] = true, ["Grand Inquisitor"] = true, ["Grand Sorcerer"] = true,
  Demonslaying = true, ["Minor Beastslayer"] = true, ["Lesser Beastslayer"] = true, ["Lesser Elemental Slayer"] = true, Dismantle = true,
  ["Living Stats"] = true, ["Bracer|Spell Power"] = true }
-- About how fast each weapon type swings (for +weapon damage enchants): 1H axe/mace/sword 2.6, 2H 3.4, staff 3.0, polearm 3.3,
-- fist 2.0, dagger 1.8.
local SPEED = { [0] = 2.6, [1] = 3.4, [4] = 2.6, [5] = 3.4, [6] = 3.3, [7] = 2.6, [8] = 3.4, [10] = 3.0, [13] = 2.0, [15] = 1.8 }
local function WeaponSpeed(link, where)
  local sub = link and select(13, ItemInfo(link))
  return SPEED[sub or -1] or ((where == "2H Weapon") and 3.4 or 2.6)
end

-- What an enchant is worth to your spec, in "stat points" (your weights times Forever's amounts). Effects are valued as the
-- WoW Forever guides rate them: Crusader (+100 Strength procs) about 32 Strength; weapon damage by how fast you swing and how
-- much weapon damage your spec gets from it; Revelation about two percent spell crit; Insight a Spirit proc; Recovery a tank
-- heal. ctx: { slot = 16 or 17, speed = weapon speed }. Returns value and the stat it's mostly about.
local function EnchantValue(where, effect, ctx)
  if type(where) ~= "string" or type(effect) ~= "string" then return nil end
  ctx = ctx or {}
  if SKIP[effect] or SKIP[where .. "|" .. effect] then return nil end
  local w = Weights()
  local role = LS.Role()
  local _, spec = LS.Spec()
  local level = (UnitLevel and UnitLevel("player")) or 1
  local tank = role == "tank"
  local melee = role == "melee" or role == "tank"                         -- lives by melee hits (not hunters, not casters)
  local caster = role == "caster"
  local healer = role == "healer"
  local offhand = ctx.slot == 17
  local tierWord, rest = effect:match("^(%a+) (.+)$")
  if not TIER[tierWord or ""] then tierWord, rest = nil, effect end          -- "Spell Power" is a name, not a tier
  local amt = AMOUNT[where] and AMOUNT[where][effect]
  -- plain stats
  local key = STATNAME[rest]
  if key then return (w[key] or 0) * (amt or TIER[tierWord or ""] or 5), key end
  if rest == "Stats" then
    local per = amt or ({ Minor = 1, Lesser = 2, Greater = 4 })[tierWord or ""] or 3
    return ((w.STR or 0) + (w.AGI or 0) + (w.STA or 0) + (w.INT or 0) + (w.SPI or 0)) * per
  end
  if effect == "Wisdom" then return (w.INT or 0) * 6 + (w.SPI or 0) * 5, "INT" end            -- +6 Intellect, +5 Spirit
  -- defense skill and armor
  if rest == "Deflect" or rest == "Deflection" then return amt and (w.DEF or 0) * amt or nil end
  if (where == "Cloak" or where == "Shield") and (rest == "Protection" or rest == "Defense") and amt then
    return amt * (w.ARMOR or 0.015)
  end
  -- spell power and healing
  if rest == "Spell Power" or rest == "Spellpower" or effect == "Spellblasting" then
    local sp = SPELLAMT[where .. "|" .. effect] or SPELLAMT[where]
    return sp and sp * ((w.SP or 0) + (w.HEAL or 0)) or nil, "SP"                  -- spell power raises healing too
  end
  if rest == "Healing Power" then
    if (w.HEAL or 0) == 0 then return nil end                                    -- healing first: nothing for damage casters
    local h = HEALAMT[where .. "|" .. effect] or HEALAMT[where]
    return h and (h[1] * (w.HEAL or 0) + h[2] * (w.SP or 0)) or nil, "HEAL"
  end
  if SCHOOL[effect] then
    local mine = SCHOOL[effect][ClassKey()]
    local share = mine and mine[spec]
    return (share and (caster or tank)) and (SCHOOLAMT[effect] or 20) * (w.SP or 0) * share or nil
  end
  if effect == "Mana Regeneration" then return (caster or healer) and (w.SPI or 0) * 10 or nil end   -- 4 mana every 5 sec
  -- WoW Forever's new weapon effects
  if effect == "Insight" then return (caster or healer) and (w.SPI or 0) * 10 or nil, "SPI" end
  if effect == "Revelation" then return caster and 24 * (w.SP or 0) * 0.9 or nil end
  if effect == "Recovery" then return tank and (w.STA or 0) * 8 or nil end
  -- melee
  if effect == "Crusader" then return melee and (w.STR or 0) * 32 * (offhand and 0.7 or 1) or nil end
  if rest == "Striking" or rest == "Impact" or effect == "Striking" or effect == "Impact" then
    local dmg = amt or 3
    if not melee or (w.MDPS or 0) == 0 then return nil end                      -- forms (Feral) ignore weapon damage
    return dmg / (ctx.speed or 2.6) * (w.MDPS or 0) * (offhand and 0.5 or 1)
  end
  if effect == "Fiery Weapon" or effect == "Lifestealing" or effect == "Icy Chill" or effect == "Unholy Weapon" then
    return melee and math.max(w.STR or 0, w.AGI or 0) * 10 * (offhand and 0.7 or 1) or nil
  end
  if effect == "Minor Speed" or effect == "Speed" then return level < 60 and 6 or 3 end   -- run speed: worth most while leveling
  return nil
end

-- Is the item in that slot bare, and does the enchant fit it? Returns true and the item's link.
local function BareFit(where, slotOverride)
  local slot = slotOverride or ENCHSLOT[where]
  local link = slot and GetInventoryItemLink and GetInventoryItemLink("player", slot)
  if not link then return false end
  local ench = link:match("item:%d+:(%d*)")
  if not (ench == nil or ench == "" or ench == "0") then return false end
  local need = NEEDLOC[where]
  local loc = select(9, ItemInfo(link))
  if need and loc ~= need then return false end
  if where == "Weapon" and slot == 17 and loc ~= "INVTYPE_WEAPON" and loc ~= "INVTYPE_WEAPONOFFHAND" then return false end
  return true, link
end

-- Enchants for slots that have none. Enchanters: the best ones they know (can make them now?). Everyone else: Forever's best
-- enchants for their spec and level, to ask an enchanter for. Up to max { name, slot, text, rid, can, ask }.
function LS.EnchantUpgrades(max)
  local open = (LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen
  local best = {}
  local function consider(where, effect, rid, can, icon, ask, slotOverride)
    local ok, link = BareFit(where, slotOverride)
    if not ok then return end
    local slot = slotOverride or ENCHSLOT[where]
    local v, k = EnchantValue(where, effect, { slot = slot, speed = WeaponSpeed(link, where) })
    if not v or v < 1 then return end
    if not best[slot] or v > best[slot].v then
      local mine = k and k == select(2, LS.MainStat())
      best[slot] = { v = v, rid = rid, can = can, icon = icon, ask = ask, maker = "an enchanter", name = "Enchant " .. where .. " - " .. effect, slot = SLOTNAME[slot],
        text = "Your " .. SLOTNAME[slot] .. " " .. ((slot == 2 or slot == 15 or slot == 5 or slot == 16 or slot == 17) and "has" or "have") .. " no enchant"
          .. (mine and (": " .. STATWORD[k] .. " is what your " .. LS.SpecName() .. " wants most") or (": a good fit for your " .. LS.SpecName())) .. "." }
    end
  end
  if LS.prof == "enchanting" and TS and open then
    for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
      local ri = Safe(TS.GetRecipeInfo, rid)
      local nm = type(ri) == "table" and ri.learned ~= false and ri.name
      local where, effect
      local e = nm and LS.ENCHANTOF and LS.ENCHANTOF[rid]                     -- by recipe: names differ by language
      if e then where, effect = e[1], e[2]
      elseif nm then where, effect = nm:match("^Enchant (.-) %- (.+)$") end  -- not "nm and nm:match()": that keeps only `where`
      if where and ENCHSLOT[where] then
        local can = Safe(TS.GetCraftableCount, rid) or ri.numAvailable or 0
        consider(where, effect, rid, can, ri.icon, false)
        if where == "Weapon" then consider(where, effect, rid, can, ri.icon, false, 17) end
      end
    end
  else
    local level = (UnitLevel and UnitLevel("player")) or 1
    local cap = level * 6 + 30                                     -- enchants that suit your level's gear and budget
    for where, list in pairs(LS.ENCHANTS) do
      if ENCHSLOT[where] then
        for _, e in ipairs(list) do
          if e[2] <= cap then
            consider(where, e[1], nil, nil, 136244, true)
            if where == "Weapon" then consider(where, e[1], nil, nil, 136244, true, 17) end
          end
        end
      end
    end
  end
  local list = {}
  for _, b in pairs(best) do list[#list + 1] = b end
  table.sort(list, function(a, b) return a.v > b.v end)
  for i = #list, (max or 3) + 1, -1 do list[i] = nil end
  return list
end

-- Merchant's Favor and Craftsman's Writs ---------------------------------------------------------------------------------
-- Your Merchant's Favor (WoW Forever's merchant currency), read from the game; nil if the game doesn't list it.
function LS.FavorBalance()
  local CI = C_CurrencyInfo
  if CI and CI.GetCurrencyInfo then
    local t = Safe(CI.GetCurrencyInfo, 3402)
    if type(t) == "table" and t.name and t.name:find("Merchant", 1, true) then return t.quantity or 0 end
  end
  if CI and CI.GetCurrencyListSize and CI.GetCurrencyListInfo then
    for i = 1, (Safe(CI.GetCurrencyListSize) or 0) do
      local t = Safe(CI.GetCurrencyListInfo, i)
      if type(t) == "table" and t.name and t.name:find("Merchant's Favor", 1, true) then return t.quantity or 0 end
    end
  end
end

-- Where to spend it: your faction's merchant camp, where each profession has a recipe vendor.
function LS.FavorCamp()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  if f == "Horde" then return { name = "Durotar Supply and Logistics", zone = "The Barrens, west of the Crossroads", map = 1413, x = 42.0, y = 33.5 } end
  return { name = "Azeroth Commerce Authority", zone = "Three Corners, Redridge Mountains", map = 1433, x = 11.0, y = 72.5 }
end

-- Craftsman's Writs you hold ("Craftsman's Writ: Azure Silk Hood") and quests asking for an item this profession makes.
-- Returns { { item = name, from = "writ" | "quest", rid = recipe you know or nil, can = how many you can make } }.
function LS.Writs()
  local want, seen = {}, {}
  local CC = C_Container
  local nbags = (NUM_BAG_SLOTS or 4)
  for bag = 0, nbags do
    local n = (CC and CC.GetContainerNumSlots and Safe(CC.GetContainerNumSlots, bag)) or (GetContainerNumSlots and Safe(GetContainerNumSlots, bag)) or 0
    for slot = 1, n do
      local link = (CC and CC.GetContainerItemLink and Safe(CC.GetContainerItemLink, bag, slot)) or (GetContainerItemLink and Safe(GetContainerItemLink, bag, slot))
      local nm = type(link) == "string" and link:match("%[(.-)%]")
      local item = nm and nm:match("^Craftsman's Writ: (.+)$")
      if item and not seen[item] then seen[item] = true; want[#want + 1] = { item = item, from = "writ" } end
    end
  end
  -- quests: an objective naming an item you can make in the open window ("Azure Silk Hood: 0/1")
  local QL = C_QuestLog
  local names = {}
  if TS and ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then
    for _, rid in ipairs(Safe(TS.GetAllRecipeIDs) or {}) do
      local ri = Safe(TS.GetRecipeInfo, rid)
      if type(ri) == "table" and ri.learned ~= false and ri.name then names[ri.name] = rid end
    end
  end
  if QL and QL.GetNumQuestLogEntries and QL.GetInfo and QL.GetQuestObjectives then
    for i = 1, (Safe(QL.GetNumQuestLogEntries) or 0) do
      local q = Safe(QL.GetInfo, i)
      if type(q) == "table" and q.questID and not q.isHeader then
        for _, o in ipairs(Safe(QL.GetQuestObjectives, q.questID) or {}) do
          local item = type(o.text) == "string" and o.text:match("^(.-):%s*%d+/%d+")
          if item and names[item] and not seen[item] and not o.finished then
            seen[item] = true; want[#want + 1] = { item = item, from = "quest", quest = q.title }
          end
        end
      end
    end
  end
  for _, w in ipairs(want) do
    w.rid = names[w.item]
    if w.rid then w.can = Safe(TS.GetCraftableCount, w.rid) or 0 end
  end
  return want
end

-- Everything for the window and the card, worked out at most every 10 seconds per skill level and bag state.
local cache = {}
function LS.Advice(force, skill, guideRid)
  local now = GetTime and GetTime() or 0
  skill = skill or (LS.state and LS.state.skill)
  local key = tostring(LS.prof) .. ":" .. tostring(skill) .. ":" .. tostring(guideRid)
  if not force and cache.key == key and now - (cache.at or 0) < 10 then return cache.val end
  local np = LS.NextPoint(guideRid)
  local val = np and { next = np, sell = LS.SellAdvice(4), gear = LS.GearUpgrades(4), enchants = LS.EnchantUpgrades(3),
                       classItems = LS.ClassItemUpgrades(3), farm = LS.FarmPlan and LS.FarmPlan(6) or {},
                       writs = LS.Writs(), favor = LS.FavorBalance() } or nil
  cache.key, cache.at, cache.val = key, now, val
  return val
end
function LS.AdviceReset()
  cache.key = nil
  LS.recipeNews = (LS.recipeNews or 0) + 1                  -- the list of what you can craft is worked out again too
end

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
  for _, e in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "QUEST_LOG_UPDATE", "CURRENCY_DISPLAY_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, e)
    if e ~= "PLAYER_EQUIPMENT_CHANGED" and e ~= "QUEST_LOG_UPDATE" and e ~= "CURRENCY_DISPLAY_UPDATE" then treeAt = nil end
    LS.AdviceReset()
  end)
end
