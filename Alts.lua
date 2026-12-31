-- Alts (desktop only): gear your characters can make for each other. Every character leaves its gear, level and spec here when you play
-- it, and the gear it can craft when you open its profession window. From that the page says what to make here and send to whom, and
-- which of your characters can make an upgrade for the one you are on.
-- Kept in LevelSmithDB.chars (State.lua), beside each character's skills: side, level, spec, seen, gear[slot] = { id, loc, stats },
-- makes[profession] = { [recipe] = item }, enchants = { [recipe] = name }, noAlt = left out here.
local _, LS = ...
local T = LS.T
local C = T.C
local Safe = LS.Safe
local TS = LS.TS or C_TradeSkillUI
local max = math.max

-- What an item is worth to somebody else -------------------------------------------------------------------------------------------
-- The advisor (Advisor.lua) judges gear for the character you are on, from what the game says about "player". These are its rules
-- applied to a saved character; tests/desktop/test_alts.py holds the two together.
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
local STATKEY = { ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SP", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
  ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF" }
local STATWORD = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit", ARMOR = "Armor",
  SP = "Spell Power", HEAL = "Healing", AP = "Attack Power", DPS = "damage per second", DEF = "Defense" }
local ROLEARMOR = { tank = 0.04, melee = 0.03, ranged = 0.025, caster = 0.015, healer = 0.015 }
local WEAPONS = {
  WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
  HUNTER  = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },        ROGUE   = { 2, 3, 4, 7, 13, 15, 16, 18 },
  PRIEST  = { 4, 10, 15, 19 }, SHAMAN = { 0, 1, 4, 5, 10, 13, 15 }, MAGE = { 7, 10, 15, 19 }, WARLOCK = { 7, 10, 15, 19 },
  DRUID   = { 4, 5, 10, 13, 15 },
}
local RELIC = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" }
local SOULBOUND, QUESTBOUND = 1, 4                                  -- GetItemInfo's bind types that can't be mailed

local function ItemInfo(item) return (GetItemInfo or C_Item.GetItemInfo)(item) end
local function Stats(item)
  local t = Safe((C_Item and C_Item.GetItemStats) or GetItemStats, item)
  local out = {}
  for k, v in pairs(type(t) == "table" and t or {}) do local s = STATKEY[k]; if s then out[s] = (out[s] or 0) + v end end
  return out
end
local function Row(c) local trees = LS.SPECS[c.class] or LS.SPECS.WARRIOR; return trees[c.spec or 1] or trees[1] end
local function DualWield(c) return c.class == "ROGUE" or ((c.class == "WARRIOR" or c.class == "HUNTER") and c.level >= 20) end
local function CanUse(c, classID, sub, loc)
  local k, level = c.class, c.level
  if classID == 4 then
    if sub == 0 or sub == 1 then return true end
    if sub == 2 then return not (k == "MAGE" or k == "PRIEST" or k == "WARLOCK") end
    if sub == 3 then return k == "WARRIOR" or k == "PALADIN" or ((k == "HUNTER" or k == "SHAMAN") and level >= 40) end
    if sub == 4 then return (k == "WARRIOR" or k == "PALADIN") and level >= 40 end
    if sub == 6 then return k == "WARRIOR" or k == "PALADIN" or k == "SHAMAN" end
    return RELIC[sub] ~= nil and RELIC[sub] == k
  elseif classID == 2 then
    for _, ok in ipairs(WEAPONS[k] or {}) do
      if ok == sub then return loc ~= "INVTYPE_WEAPONOFFHAND" or DualWield(c) end
    end
  end
  return false
end
local function Score(c, st, slot)
  local row, s = Row(c), 0
  local w = row[3]
  for k, v in pairs(st) do
    if k == "DPS" then
      local dw = (slot == 18) and (w.RDPS or 0) or (w.MDPS or 0)
      s = s + v * (slot == 17 and dw * 0.5 or dw)
    elseif k == "ARMOR" then s = s + v * (w.ARMOR or ROLEARMOR[row[2]] or 0.02)
    elseif STATWORD[k] then s = s + v * (w[k] or 0.1) end            -- saved gear also has its id and slot kind here
  end
  return s
end
local function Better(c, new, old)
  local w, keys, parts = Row(c)[3], {}, {}
  for k in pairs(new) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local wa, wb = a == "DPS" and 9 or (w[a] or 0), b == "DPS" and 9 or (w[b] or 0)
    if wa ~= wb then return wa > wb end
    return a < b
  end)
  for _, k in ipairs(keys) do
    local d = (new[k] or 0) - (old[k] or 0)
    if d > 0 and #parts < 3 then
      if k ~= "DPS" then parts[#parts + 1] = "+" .. d .. " " .. STATWORD[k]
      elseif (w.MDPS or 0) + (w.RDPS or 0) >= 1 then parts[#parts + 1] = string.format("+%.1f damage per second", d) end
    end
  end
  return table.concat(parts, ", ")
end

-- What the game says about an item, kept for the session: nil until it has loaded.
local known = {}
local function Item(id)
  local it = known[id]
  if it then return it end
  local name, link, _, _, minLevel, _, _, _, loc, icon, _, classID, sub, bind = ItemInfo(id)
  if not name then
    if C_Item and C_Item.RequestLoadItemDataByID and not LS.requested[id] then
      LS.requested[id] = true
      pcall(C_Item.RequestLoadItemDataByID, id)
    end
    LS.waitingItems = true                                          -- Core.lua refreshes when it arrives
    return nil
  end
  it = { id = id, name = name, level = minLevel or 0, loc = loc or "", icon = icon, class = classID, sub = sub, bind = bind,
         stats = Stats(link or ("item:" .. id)) }
  known[id] = it
  return it
end

local EFFECT = {}                                                    -- relics and trinkets whose worth is an effect, not stats
for _, e in ipairs(LS.CLASSITEMS or {}) do EFFECT[e.id] = e end
local function Suits(c, e)
  local row = Row(c)
  return not (e.class and e.class ~= c.class) and not (e.specs and not e.specs[row[1]]) and not (e.roles and not e.roles[row[2]])
    and not (e.classSpecs and not (e.classSpecs[c.class] and e.classSpecs[c.class][row[1]]))
end

-- Would character c gain by wearing this item? { id, name, icon, slot, slotName, gain, big, diff } or nil.
function LS.AltFit(c, id)
  local it = Item(id)
  if not it or not c.gear or not c.level then return nil end
  local slots = SLOTS[it.loc]
  if not slots or it.level > c.level or not CanUse(c, it.class, it.sub, it.loc) then return nil end
  local effect = EFFECT[id]
  if effect then
    if not Suits(c, effect) then return nil end
    for _, sl in ipairs(slots) do
      if not c.gear[sl] then
        return { id = id, name = it.name, icon = it.icon, slot = sl, slotName = SLOTNAME[sl], gain = 1, diff = effect.effect }
      end
    end
    return nil
  end
  local main, best = c.gear[16], nil
  for _, sl in ipairs(slots) do
    local can = not (sl == 17 and (it.loc == "INVTYPE_WEAPON" and not DualWield(c) or main and main.loc == "INVTYPE_2HWEAPON"))
    if can then
      local cur = c.gear[sl]
      local worn = cur and Score(c, cur, sl) or 0
      if it.loc == "INVTYPE_2HWEAPON" then
        local off = c.gear[17]
        worn = worn + (off and Score(c, off, 17) or 0)
        cur = cur or off
      end
      local new, least = Score(c, it.stats, sl), max(0.5, c.level * 0.05)
      if new > 0 and (not cur or new >= worn + max(least, worn * 0.1)) and (not best or new - worn > best.gain) then
        local big = not cur and new >= least * 3 or cur and new >= worn * 1.5 + least or false
        best = { id = id, name = it.name, icon = it.icon, slot = sl, slotName = SLOTNAME[sl], gain = new - worn, big = big,
                 diff = Better(c, it.stats, it.loc == "INVTYPE_2HWEAPON" and not c.gear[sl] and {} or cur or {}) }
      end
    end
  end
  return best
end

-- What each character leaves behind ------------------------------------------------------------------------------------------------
-- Its gear, level and spec. Returns false while the game hasn't loaded all of it.
function LS.SaveGear()
  local c = LS.CharDB()
  if not c.class or not GetInventoryItemLink then return false end
  local gear, whole, any = {}, true, false
  for sl in pairs(SLOTNAME) do
    local link = GetInventoryItemLink("player", sl)
    if link then
      any = true
      local name, _, _, _, _, _, _, _, loc = ItemInfo(link)
      if name then
        local g = Stats(link)
        g.id, g.loc = tonumber(link:match("item:(%d+)")), loc
        gear[sl] = g
      else whole = false end
    end
  end
  if not whole or (not any and c.gear and next(c.gear)) then return false end   -- still loading (just logged in)
  c.gear = gear
  c.level = UnitLevel and UnitLevel("player") or c.level or 1
  c.side = UnitFactionGroup and UnitFactionGroup("player") or c.side
  c.spec = LS.Spec()
  c.seen = time and time() or c.seen
  return true
end

-- The gear it can craft: from its own open profession window.
local function MakesGear(id)
  if not (C_Item and C_Item.GetItemInfoInstant) then return true end
  for _, sc in ipairs(LS.SCOPES or {}) do if sc[1] == id then return true end end      -- goes on a ranged weapon (Gear.lua)
  local loc = select(4, C_Item.GetItemInfoInstant(id))
  return loc == nil or SLOTS[loc] ~= nil
end
function LS.SaveMakes()
  if not (TS and LS.OpenWindowFrame()) or Safe(TS.IsTradeSkillLinked) or Safe(TS.IsTradeSkillGuild) then return end
  local key = LS.ProfKey(LS.ProfInfo())
  local ids = key and Safe(TS.GetAllRecipeIDs)
  if type(ids) ~= "table" or #ids == 0 then return end
  local infos, says = {}, false                                     -- a window that marks what you know: only that counts
  for _, rid in ipairs(ids) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    if type(ri) == "table" then infos[rid] = ri; says = says or ri.learned ~= nil end
  end
  local list, enchants, all = {}, {}, {}
  for rid, ri in pairs(infos) do
    local learned = ri.learned or not says
    if learned then all[#all + 1] = rid end
    local sch = learned and Safe(TS.GetRecipeSchematic, rid, false)
    local out = type(sch) == "table" and sch.outputItemID
    if out and MakesGear(out) then list[rid] = out end
    if key == "enchanting" and learned and LS.ENCHANTOF[rid] then enchants[rid] = ri.name end
  end
  local c = LS.CharDB()
  c.makes = c.makes or {}
  c.makes[key] = list
  c.recipes = c.recipes or {}
  c.recipes[key] = all                                              -- everything it can craft, to sell (Earn.lua)
  if key == "enchanting" then c.enchants = enchants end
  -- a profession given up: a character has two of these at most, so a third one saved means one is gone
  local MAIN = { "alchemy", "blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring" }
  local n = 0
  for _, k in ipairs(MAIN) do if c.makes[k] then n = n + 1 end end
  if n > 2 then
    for _, k in ipairs(MAIN) do
      local p = c.makes[k] and k ~= key and Safe(TS.GetProfessionInfoBySkillLineID, LS.PROFS[k].skillLine)
      if type(p) == "table" and (p.skillLevel or 0) == 0 then c.makes[k] = nil; c.recipes[k] = nil end
    end
  end
end

-- Who needs what -------------------------------------------------------------------------------------------------------------------
-- The others you can mail to: same realm and side (a character not seen since this was added has no gear yet).
function LS.Alts()
  local me, out = LS.CharDB(), {}
  local side = UnitFactionGroup and UnitFactionGroup("player")
  for _, c in pairs(LS.DB().chars or {}) do
    if type(c) == "table" and c ~= me and c.name and c.class and c.realm == me.realm and (not c.side or not side or c.side == side) then out[#out + 1] = c end
  end
  table.sort(out, function(a, b)
    if (a.gear ~= nil) ~= (b.gear ~= nil) then return a.gear ~= nil end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    return a.name < b.name
  end)
  return out
end
local function Mailable(id) local it = known[id]; return it and it.bind ~= SOULBOUND and it.bind ~= QUESTBOUND end
LS.CanMail = Mailable

-- The best thing per slot that maker can craft for wearer: { [slot] = fit }, each with rid and prof.
local function BestFor(wearer, maker, mailed, best)
  best = best or {}
  for prof, list in pairs(maker.makes or {}) do
    for rid, id in pairs(list) do
      local u = LS.AltFit(wearer, id)
      if u and (not mailed or Mailable(id)) then
        local b = best[u.slotName]
        if not b or u.gain > b.gain or (u.gain == b.gain and rid < b.rid) then
          u.rid, u.prof, u.maker, u.wearer = rid, prof, maker, wearer
          best[u.slotName] = u
        end
      end
    end
  end
  return best
end
local function Order(a, b)
  if (a.big or false) ~= (b.big or false) then return a.big or false end
  if a.gain ~= b.gain then return a.gain > b.gain end
  return a.rid < b.rid
end

-- { mine = what to make for yourself, send = what to make here for the others, ask = what the others can make for you (better than you can yourself), alts = everyone }
function LS.AltPlan()
  LS.SaveGear()
  local me, plan = LS.CharDB(), { mine = {}, send = {}, ask = {}, alts = LS.Alts() }
  local mine, theirs = BestFor(me, me), {}
  for _, u in pairs(mine) do plan.mine[#plan.mine + 1] = u end
  table.sort(plan.mine, Order)
  for _, c in ipairs(plan.alts) do
    if not c.noAlt then
      local list = {}
      for _, u in pairs(BestFor(c, me, true)) do list[#list + 1] = u end
      table.sort(list, Order)
      for i, u in ipairs(list) do if i <= 3 then plan.send[#plan.send + 1] = u end end
      BestFor(me, c, true, theirs)
    end
  end
  for slot, u in pairs(theirs) do if not mine[slot] or u.gain > mine[slot].gain then plan.ask[#plan.ask + 1] = u end end
  table.sort(plan.send, Order)
  local left = {}                                                    -- one in your bags goes to the alt who gains the most by it
  for i, u in ipairs(plan.send) do
    left[u.id] = left[u.id] or LS.Have(u.id)
    u.have, u.rank = left[u.id] > 0, i
    left[u.id] = left[u.id] - 1
  end
  table.sort(plan.send, function(a, b)
    if a.have ~= b.have then return a.have end                       -- already made: only the mailbox is missing
    return a.rank < b.rank
  end)
  table.sort(plan.ask, Order)
  return plan
end

function LS.AltName(c) return c.name .. " (" .. (LS.CLASSWORD[c.class] or "") .. " " .. (c.level or "?") .. ")" end
local function ClassColor(c)
  local k = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
  return k and { k.r, k.g, k.b } or C.text
end
LS.ClassColor = ClassColor

-- The alts an item is an upgrade for, best first: for the craft card and item tooltips.
function LS.AltsFor(id)
  local out = {}
  for _, c in ipairs(LS.Alts()) do
    local u = not c.noAlt and LS.AltFit(c, id)
    if u and Mailable(id) then u.wearer, u.rid = c, 0; out[#out + 1] = u end
  end
  table.sort(out, Order)
  return out
end
-- "Send one to Bob (Mage 23): +3 Intellect." when the craft card's recipe makes gear for an alt.
function LS.AltNote(rid)
  if LS.DB().upgradeTips == false or not rid then return nil end
  local list = (LS.CharDB().makes or {})[LS.prof]
  local u = list and list[rid] and LS.AltsFor(list[rid])[1]
  return u and ("Send one to " .. LS.AltName(u.wearer) .. (u.diff ~= "" and (": " .. u.diff) or "") .. ".")
end

-- Item tooltips: after LevelSmith's own disenchant lines (Disenchant.lua calls this for every item you hover).
do
  local add = LS.AddDisenchantLines
  local function Bound(tt)
    for i = 2, 6 do
      local fs = _G[(tt:GetName() or "") .. "TextLeft" .. i]
      local t = fs and fs:GetText()
      if t and ITEM_SOULBOUND and t == ITEM_SOULBOUND then return true end
    end
  end
  function LS.AddDisenchantLines(tt, link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local gear = id and LS.DB().upgradeTips ~= false and C_Item and C_Item.GetItemInfoInstant and SLOTS[select(4, C_Item.GetItemInfoInstant(id)) or ""]
    if gear and tt.GetName and not Bound(tt) then
      for i, u in ipairs(LS.AltsFor(id)) do
        if i <= 2 then
          tt:AddLine("LevelSmith · Upgrade for " .. LS.AltName(u.wearer), C.good[1], C.good[2], C.good[3])
          if u.diff ~= "" then tt:AddLine(u.diff, C.dim[1], C.dim[2], C.dim[3]) end
        end
      end
    end
    return add(tt, link)
  end
end

-- The window ----------------------------------------------------------------------------------------------------------------------
local SW, HEAD, ROWH, SEND, ASK, CHARS = 640, 62, 40, 6, 4, 9
local F = T.Box(UIParent, "LevelSmithAltsFrame")
LS.altsFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithAltsFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Alts")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.sub:SetText("Gear your characters can make for each other")
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.rule = T.Hairline(F); F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

F.heads, F.empty = {}, {}
for i = 1, 3 do F.heads[i] = T.Text(F, 12, C.head); F.empty[i] = T.Text(F, 11, C.dim) end
F.rows = {}
for i = 1, SEND + ASK do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 8, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -5); r.name:SetWidth(SW - 200)
  r.who = T.Text(r, 11, C.text); r.who:SetWordWrap(false); r.who:SetJustifyH("RIGHT"); r.who:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -5); r.who:SetWidth(150)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -22); r.info:SetWidth(SW - 200)
  r.state = T.Text(r, 10, C.dim); r.state:SetWordWrap(false); r.state:SetJustifyH("RIGHT"); r.state:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -22); r.state:SetWidth(130)
  r:SetScript("OnEnter", function(self) self.hl:Show(); T.ShowTip(self, "ANCHOR_RIGHT", self.tipTitle or "", self.tip) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self) if self.rid then T.Click(); LS.OpenRecipe(self.rid, self.tipTitle) end end)
  r:Hide()
  F.rows[i] = r
end
F.chars = {}
local CW = math.floor((SW - 32 - 12) / 3)
for i = 1, CHARS do
  local b = T.Button(F, CW, 24, "", "seg")
  T.OnClick(b, function(self) self.char.noAlt = not self.char.noAlt or nil; LS.AltsUpdate() end)
  F.chars[i] = b
end
T.OnAccent(function() for _, b in ipairs(F.chars) do b:Restyle() end end)
F.note = T.Text(F, 10, C.faint)

local function Known(c)                                               -- "Tailoring, Cooking": the windows it has opened
  local names = {}
  for k in pairs(c.makes or {}) do names[#names + 1] = LS.PROFS[k].name end
  table.sort(names)
  return table.concat(names, ", ")
end

function LS.AltsUpdate()
  if not F:IsShown() then return end
  local plan = LS.AltPlan()
  local me = LS.CharDB()
  local y, n = HEAD + 12, 0
  for _, r in ipairs(F.rows) do r:Hide() end
  local function section(i, head, empty)
    F.heads[i]:SetText(head); F.empty[i]:SetText(empty or "")
    y = y + T.Place(F.heads[i], F, 16, y) + 6
    local h = T.Place(F.empty[i], F, 16, y, SW - 32)
    y = y + h
  end
  local function row(u, who, state, tip)
    n = n + 1
    local r = F.rows[n]
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); r:Show()
    r.icon:SetIcon(u.icon); r.name:SetText(u.name); r.who:SetText(who); r.state:SetText(state or "")
    r.info:SetText((u.big and T.Paint(C.good, "Big upgrade") or "Upgrade") .. " · " .. u.slotName .. (u.diff ~= "" and (" · " .. u.diff) or ""))
    r.tipTitle, r.tip = u.name, tip
    y = y + ROWH
    return r
  end

  local open = LS.OpenWindowFrame() and LS.ProfKey(LS.ProfInfo())
  section(1, "Make and send", #plan.alts == 0 and "LevelSmith has only seen this character so far. Log in on your others once each."
    or not next(me.makes or {}) and "Open your profession windows once, so LevelSmith knows what you can make."
    or #plan.send == 0 and "Nothing you can make here beats what your alts wear.")
  for i = 1, math.min(SEND, #plan.send) do
    local u = plan.send[i]
    local can = open == u.prof and (Safe(TS.GetCraftableCount, u.rid) or 0) or nil
    local r = row(u, T.Paint(ClassColor(u.wearer), "Send to " .. LS.AltName(u.wearer)),
      u.have and T.Paint(C.good, "you have one") or can and (can > 0 and T.Paint(C.good, "can make now") or T.Paint(C.faint, "needs materials"))
        or T.Paint(C.faint, LS.PROFS[u.prof].name),
      "Mail it to " .. u.wearer.name .. "." .. (open == u.prof and " Click to show the recipe." or ""))
    r.rid = open == u.prof and open == LS.prof and u.rid or nil
  end
  y = y + 10
  section(2, "Your alts can make for you", #plan.alts == 0 and "Upgrades your other characters can craft for this one show here."
    or #plan.ask == 0 and "Nothing your alts can make beats what you wear or can make yourself.")
  for i = 1, math.min(ASK, #plan.ask) do
    local u = plan.ask[i]
    local r = row(u, T.Paint(ClassColor(u.maker), "Craft on " .. u.maker.name), T.Paint(C.faint, LS.PROFS[u.prof].name),
      "Log in on " .. u.maker.name .. ", craft it with " .. LS.PROFS[u.prof].name .. " and mail it to " .. (me.name or "") .. ".")
    r.rid = nil
  end
  y = y + 10
  F.heads[3]:SetShown(#plan.alts > 0)
  F.empty[3]:SetText("")
  for i, b in ipairs(F.chars) do
    local c = plan.alts[i]
    b:SetShown(c ~= nil)
    b.char = c
  end
  if #plan.alts > 0 then
    section(3, "Your characters  ·  click to leave one out")
    for i = 1, math.min(CHARS, #plan.alts) do
      local c, b = plan.alts[i], F.chars[i]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", F, "TOPLEFT", 16 + ((i - 1) % 3) * (CW + 6), -(y + math.floor((i - 1) / 3) * 30))
      b:SetLabel(c.gear and T.Paint(c.noAlt and C.faint or ClassColor(c), LS.AltName(c)) or T.Paint(C.faint, c.name .. ": log in once"))
      b:SetSelected(c.gear ~= nil and not c.noAlt)
      b.tipTitle = c.name
      local k = Known(c)
      b.tipText = not c.gear and "Log in on this character once, so LevelSmith can see its gear."
        or k ~= "" and ("Professions seen: " .. k .. ".") or "Open its profession windows once, so LevelSmith knows what it can make."
    end
    y = y + math.ceil(math.min(CHARS, #plan.alts) / 3) * 30 + 6
  end
  F.note:SetText("Gear, level and recipes are as you last left each character. Only characters on this realm and side, because the mail goes no further.")
  y = y + T.Place(F.note, F, 16, y, SW - 32)
  F:SetHeight(y + 16)
end

function LS.ToggleAlts(open)
  if F:IsShown() then if not open then F:Hide() end return end
  F:Show(); LS.AltsUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("altfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)
LS.RegisterCallback(function() LS.AltsUpdate() end)

-- When to look: after logging in, changing gear, spec or level, and while a profession window is open.
do
  local queued = {}
  local function Later(what, delay, fn)
    if queued[what] then return end
    queued[what] = true
    C_Timer.After(delay, function() queued[what] = nil; pcall(fn) end)
  end
  local tries = 0
  local function Gear()
    if LS.SaveGear() then tries = 0; LS.AltsUpdate(); LS.GearUpdate()
    elseif tries < 5 then tries = tries + 1; Later("gear", 2, Gear) end
  end
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
                       "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "PLAYER_LOGOUT" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGOUT" then pcall(LS.SaveGear)
    elseif e:find("^TRADE") then Later("makes", 0.6, function() LS.SaveMakes(); LS.AltsUpdate(); LS.GearUpdate() end)
    else tries = 0; Later("gear", 1, Gear) end
  end)
end
