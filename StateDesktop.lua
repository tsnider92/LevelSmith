-- Desktop's own version of State.lua, which DS LevelSmith keeps as it is. A fix that belongs in both goes in both files;
-- tests/desktop/test_client.py notices when the shared one changes and this one doesn't.
-- State layer: computes everything, draws nothing.
-- LS.GetState() returns a plain table. Another display (e.g. DS Forever's second screen)
-- can render the same state. LS.RegisterCallback(fn) is called with the state after each
-- refresh, and LevelSmithDB.export holds a small serializable copy.
local _, LS = ...
local TS = LS.TS or C_TradeSkillUI                                 -- Client.lua: the game's answers, kept for a moment
LS.TOTAL = 300
LS.callbacks = {}

local function Safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a = pcall(fn, ...)
  if ok then return a end
end
LS.Safe = Safe

-- Saved data. LevelSmithDB itself holds what every character shares: settings, vendor prices, recipe ids, farming finds.
-- What belongs to one character is in LevelSmithDB.chars[its GUID] (a GUID outlives a rename and is never reused by a remade
-- character): name, realm and class, the profession it follows (active), and p[profession] = { skill, maxSkill, ... } (LS.PDB).
function LS.DB() LevelSmithDB = LevelSmithDB or {}; return LevelSmithDB end

-- WoW Forever characters have two names, and only both together are one character: UnitName gives the last name second, where
-- other versions of the game give the realm. Kept as one name, written the way the game writes it.
function LS.NameJoin()
  local k = Constants and Constants.CharacterNameSeparatorConsts
  local j = k and k.CHARACTERNAME_SURNAME_SEPARATOR
  return type(j) == "string" and j ~= "" and j or " ", j ~= nil or RegionalUniqueNamesEnabled and Safe(RegionalUniqueNamesEnabled) == true
end
local function ReadName(c)
  if not UnitName then return end
  local ok, first, last = pcall(UnitName, "player")
  if not ok or type(first) ~= "string" or first == "" or first == UNKNOWNOBJECT then return end
  local join, two = LS.NameJoin()
  if type(last) == "string" and last ~= "" then c.name, c.whole = first .. join .. last, true
  elseif first:find(join, 1, true) or not two then c.name, c.whole = first, true
  elseif not c.whole then c.name = first end
end
local nobody = {}                                                   -- never saved: only used until the game says who is playing
function LS.CharDB()
  local db = LS.DB()
  db.p = nil    -- up to 1.17.2: one skill per profession with no word on whose it was, so it can't be given to anyone
  local id = Safe(UnitGUID, "player")
  if type(id) ~= "string" then return nobody end
  if type(db.chars) ~= "table" then db.chars = {} end
  local c = db.chars[id]
  if type(c) ~= "table" then c = {}; db.chars[id] = c end
  if not c.whole then ReadName(c) end
  if LS.char ~= c then
    LS.char = c
    ReadName(c)
    c.realm = Safe(GetRealmName)
    if UnitClass then c.class = select(2, UnitClass("player")) end
  end
  return c
end
function LS.RegisterCallback(fn) LS.callbacks[#LS.callbacks + 1] = fn end

-- Prefer the game's own item name; fall back to the built-in list while it isn't cached yet.
-- Items we have no name for are requested from the game; Main.lua refreshes when they arrive.
LS.requested = {}
local names = {}                                                   -- what the game called it: asked for hundreds of times a refresh
local function ItemName(id)
  if names[id] then return names[id] end
  local n = C_Item and Safe(C_Item.GetItemNameByID, id)
  if n then names[id] = n return n end
  if LS.ITEM[id] then return LS.ITEM[id] end
  if C_Item and C_Item.RequestLoadItemDataByID and not LS.requested[id] then
    LS.requested[id] = true
    LS.waitingItems = true
    pcall(C_Item.RequestLoadItemDataByID, id)
  end
  return "item:" .. id
end
local function Have(id)
  if LS.pool then return math.max(0, LS.pool[id] or 0) end                     -- what all your characters hold together (ShopAll.lua)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id, true) or 0 end
  return (GetItemCount and GetItemCount(id, true)) or 0
end
-- Real prices only, never invented: Auctionator's auction data, and the price a vendor actually asked you (learned from merchant
-- windows you open). A material takes the cheaper of the two.
local function AuctionPrice(id)
  if Auctionator and Auctionator.API and Auctionator.API.v1 then
    local p = Safe(Auctionator.API.v1.GetAuctionPriceByItemID, "LevelSmith", id)
    if type(p) == "number" and p > 0 then return p end
  end
end
-- What WoW Forever's vendors charge for the reagents they sell (the game's own buy price, copper each; from the WoW Forever
-- 1.60.1 client data). Reputation discounts make it a little cheaper in game; a price a vendor actually showed you wins.
LS.VENDOR_LIST = {
  [2320] = 10, [2321] = 100, [4291] = 500, [8343] = 2000, [14341] = 5000,
  [2324] = 25, [2325] = 1000, [2604] = 50, [2605] = 100, [4340] = 350, [4341] = 500, [4342] = 2500, [6260] = 50, [6261] = 1000, [10290] = 2500,
  [4289] = 50, [3371] = 4, [3372] = 40, [8925] = 500, [18256] = 6000, [2880] = 100, [3466] = 2000, [3857] = 500, [4400] = 2000,
  [10647] = 2000, [10648] = 500, [2678] = 2, [2692] = 40, [3713] = 160, [159] = 5, [1179] = 25, [2596] = 120,
  [4470] = 38, [11291] = 4500, [17034] = 200, [17035] = 400,
}
local function VendorPrice(id)
  local db = LS.DB()
  local v = db.vendor and db.vendor[id]
  -- a few pieces in stock (blasting powder, tubes) are no source for a whole step: only goods seen without a limit count
  if type(v) == "number" and v > 0 and (LS.VENDOR_LIST[id] or (db.always or {})[id]) then return v end
  return LS.VENDOR_LIST[id]
end
function LS.PriceInfo(id)
  local ah, vp = AuctionPrice(id), VendorPrice(id)
  if vp and (not ah or vp <= ah) then return vp, "vendor" end
  if ah then return ah, "auction" end
end
local function Price(id) return (LS.PriceInfo(id)) end
function LS.PriceSource()
  if Auctionator and Auctionator.API and Auctionator.API.v1 then return "Auctionator" end
end
LS.ItemName, LS.Have, LS.Price, LS.AuctionPrice, LS.VendorPrice = ItemName, Have, Price, AuctionPrice, VendorPrice

-- Materials trade-supply vendors usually sell (thread, dye, vials, flux, spices, rods). This only marks them "vendor" so you know
-- where to look; their price is the one a vendor really showed you (LS.LearnMerchant), never a number from this list.
LS.VENDOR_ITEMS = {}
for _, id in ipairs({ 2320, 2321, 4291, 8343, 14341,                                   -- threads
  2324, 2325, 2604, 2605, 4340, 4341, 4342, 6260, 6261, 10290,                        -- bleach and dyes
  4289, 3371, 3372, 8925, 18256, 2880, 3466, 3857, 4399, 4400, 10647, 10648,         -- salt, vials, flux, coal, stocks, ink
  2678, 2692, 3713, 159, 1179, 2596,                                                  -- cooking
  6217, 4470, 11291, 17034, 17035, 247786 }) do                                        -- enchanting rods, wood, seeds, motes
  LS.VENDOR_ITEMS[id] = true
end
function LS.IsVendorItem(id) return LS.VENDOR_ITEMS[id] or VendorPrice(id) ~= nil end

-- Remember what the open merchant sells for gold (crafting materials only), per single item. Returns how many prices changed.
function LS.LearnMerchant()
  local n = GetMerchantNumItems and Safe(GetMerchantNumItems)
  if type(n) ~= "number" or n <= 0 then return 0 end
  local db = LS.DB()
  db.vendor = db.vendor or {}
  db.always = db.always or {}                                 -- goods a vendor never runs out of
  local changed = 0
  for i = 1, math.min(n, 200) do
    local id = GetMerchantItemID and Safe(GetMerchantItemID, i)
    if type(id) ~= "number" and GetMerchantItemLink then
      local link = Safe(GetMerchantItemLink, i)
      id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    end
    local price, qty, extended, left
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = Safe(C_MerchantFrame.GetItemInfo, i)
      if type(info) == "table" then price, qty, extended, left = info.price, info.stackCount, info.hasExtendedCost, info.numAvailable end
    end
    if price == nil and GetMerchantItemInfo then
      local t = { pcall(GetMerchantItemInfo, i) }
      if t[1] then price, qty, left, extended = t[4], t[5], t[6], t[9] end     -- name, texture, price, stackCount, numAvailable, ..., extendedCost
    end
    if type(id) == "number" and type(price) == "number" and price > 0 and not extended and (type(left) ~= "number" or left < 0) then
      local mat = LS.VENDOR_ITEMS[id]
      if not mat then
        local cls
        if C_Item and C_Item.GetItemInfoInstant then cls = select(7, pcall(C_Item.GetItemInfoInstant, id)) end
        if cls == nil and GetItemInfoInstant then cls = select(7, pcall(GetItemInfoInstant, id)) end
        mat = (cls == 7)                                            -- classID 7 = Tradeskill (pcall adds one value in front)
      end
      if mat then
        local each = price / math.max(1, tonumber(qty) or 1)
        if not db.always[id] then db.always[id] = true; changed = changed + 1 end
        if db.vendor[id] ~= each then db.vendor[id] = each; changed = changed + 1 end
      end
    end
  end
  return changed
end

-- Points per craft by colour, the vendor price of an item, and a recipe's colour as a word (crafting options, picks).
local GAIN = { optimal = 1, medium = 0.6, easy = 0.25 }
LS.GAIN = GAIN
LS.sells = {}                                                   -- never changes
local function SellPrice(id)
  if LS.sells[id] then return LS.sells[id] end
  local v
  if C_Item and C_Item.GetItemInfo then local t = { pcall(C_Item.GetItemInfo, id) }; if t[1] then v = t[12] end end
  if v == nil and GetItemInfo then local t = { pcall(GetItemInfo, id) }; if t[1] then v = t[12] end end
  if type(v) == "number" and v > 0 then LS.sells[id] = v return v end
end
LS.SellPrice = SellPrice
local function DiffWord(ri, D)
  local v = ri.relativeDifficulty
  if v == D.Optimal then return "optimal" elseif v == D.Medium then return "medium" elseif v == D.Easy then return "easy" end
  return "trivial"
end

-- Rank you hold, from the current skill cap.
local function T_Money(c) return (LS.T and LS.T.Money) and LS.T.Money(c) or (tostring(math.floor(c)) .. "c") end
local RANK = { [75] = "Apprentice", [150] = "Journeyman", [225] = "Expert", [300] = "Artisan" }

function LS.ProfInfo() return TS and Safe(TS.GetBaseProfessionInfo) end

-- Professions ----------------------------------------------------------------
-- Each profession (one data file each: Route.lua is Enchanting, Alchemy.lua, Cooking.lua, ...) supplies a route,
-- training gates and trainers, and registers itself in LS.PROFS.
function LS.ProfKey(info)
  if not info then return nil end
  local name = tostring(info.professionName or "")
  for key, P in pairs(LS.PROFS) do
    if info.professionID == P.id or name:find(P.match) then return key end
  end
end

function LS.SetProfession(key)
  local P = LS.PROFS[key]
  if not P then return false end
  LS.prof, LS.P = key, P
  LS.route, LS.TRAINING, LS.TRAINERS, LS.TOTAL, LS.PROFNAME = P.route, P.training, P.trainers, P.total, P.name
  return true
end
LS.SetProfession("enchanting")

-- What this character has saved for a profession (the one being followed when no key is given).
function LS.PDB(key)
  local c = LS.CharDB()
  key = key or LS.prof
  if type(c.p) ~= "table" then c.p = {} end
  if type(c.p[key]) ~= "table" then c.p[key] = {} end
  return c.p[key]
end

-- Follow the profession window you have open; otherwise use the one you used last.
function LS.Detect()
  local open = (LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen
  local key = open and LS.ProfKey(LS.ProfInfo())
  local track = not open and LS.TrackKey()               -- the profession chosen in the picker, kept on screen (Gather.lua)
  if track then if track ~= LS.prof then LS.SetProfession(track) end return end
  if key then
    if key ~= LS.prof then LS.SetProfession(key) end
    LS.CharDB().active = key
  elseif not LS.activeLoaded then
    LS.activeLoaded = true
    local a = LS.CharDB().active or LS.DB().active                  -- DB().active: up to 1.17.2, shared by every character
    if a and a ~= LS.prof then LS.SetProfession(a) end
  end
end

function LS.ReadSkill()
  if LS.P.gather then return LS.ReadGather() end
  local info = LS.ProfInfo()
  if info and LS.ProfKey(info) == LS.prof and info.skillLevel then
    if info.maxSkillLevel and info.maxSkillLevel > 0 then LS.PDB().maxSkill = info.maxSkillLevel end
    return info.skillLevel, true
  end
  local p = TS and Safe(TS.GetProfessionInfoBySkillLineID, LS.P.skillLine)
  if p and p.skillLevel and p.skillLevel > 0 then
    if p.maxSkillLevel and p.maxSkillLevel > 0 then LS.PDB().maxSkill = p.maxSkillLevel end
    return p.skillLevel, true
  end
  local skill, cap = LS.ListedSkill()
  if skill then
    if cap and cap > 0 then LS.PDB().maxSkill = cap end
    return skill, true
  end
  return LS.PDB().skill, false
end

-- The open window's recipes by lower-case name, scanned at most every 5 seconds. Returns map, recipe count, display names.
-- Nil while the window has not loaded its recipe list yet, so the next refresh simply tries again.
local scan
function LS.RecipeMap()
  if not (TS and LS.ProfKey(LS.ProfInfo()) == LS.prof) then return nil end
  local now = GetTime and GetTime() or 0
  if scan and scan.prof == LS.prof and now - scan.at < 5 then return scan.map, scan.count, scan.display end
  local ids = Safe(TS.GetAllRecipeIDs)
  if type(ids) ~= "table" or #ids == 0 then return nil end
  local map, display = {}, {}
  for _, rid in ipairs(ids) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    local nm = ri and type(ri.name) == "string" and ri.name:lower()
    if nm and not map[nm] then map[nm] = rid; display[nm] = ri.name end
  end
  scan = { prof = LS.prof, at = now, map = map, count = #ids, display = display }
  return map, #ids, display
end

-- Recipes with spell id 0 are found by name in the open profession window, then remembered (per profession).
-- A step can list other names the same recipe goes by (tryNames): guides disagree on a few Forever recipe names.
function LS.ResolveSpell(s)
  local id = s[3] or s.spell
  if id and id > 0 then return id end
  if not s.name then return nil end
  local db = LS.DB(); db.ids = db.ids or {}
  local key = (LS.prof or "") .. ":" .. s.name
  if db.ids[key] then return db.ids[key] end
  -- the recipe's ID from WoW Forever's game data (Data.lua): matches in any game language, window open or not
  local gen = LS.RECIPEID and LS.RECIPEID[LS.prof or ""]
  local gid = gen and gen[s.name:lower()]
  local map = LS.RecipeMap()
  if not map then return gid end
  local rid = map[s.name:lower()]
  for _, n in ipairs(s.tryNames or {}) do rid = rid or map[n:lower()] end
  rid = rid or gid
  if rid then db.ids[key] = rid return rid end
end

local function Mats(s, crafts)
  local out = {}
  local sid = LS.ResolveSpell(s)
  local sch = sid and TS and Safe(TS.GetRecipeSchematic, sid, false)
  if sch and sch.reagentSlotSchematics then
    for _, slot in ipairs(sch.reagentSlotSchematics) do
      local r = slot.reagents and slot.reagents[1]
      if r and r.itemID then out[#out + 1] = { id = r.itemID, per = slot.quantityRequired or 1 } end
    end
  end
  if #out == 0 then
    for _, m in ipairs(s.m or {}) do out[#out + 1] = { id = m[1], per = m[2] } end
  end
  for _, m in ipairs(out) do
    m.need = m.per * crafts
    m.have = Have(m.id)
    m.missing = math.max(0, m.need - m.have)
    m.name = ItemName(m.id)
  end
  return out
end

-- The share of a step's crafts that lies between two skills. A recipe gives a sure point until it turns yellow, then fewer and
-- fewer until grey, so the last points of a step take most of its crafts.
function LS.Share(s, from, to)
  from, to = math.max(from, s[1]), math.min(to or s[2], s[2])
  local c = s.name and LS.STEPCOLORS and LS.STEPCOLORS[s.name:lower()]
  if not c then return math.max(0, (to - from) / (s[2] - s[1])) end
  local part, all = 0, 0
  for k = s[1], s[2] - 1 do
    local w = k < c[1] and 1 or 1 / math.max(0.1, (c[2] - k) / (c[2] - c[1]))
    all = all + w
    if k >= from and k < to then part = part + w end
  end
  return part / all
end
local function CraftsLeft(s, skill)
  return math.max(1, math.ceil(s[4] * LS.Share(s, skill)))
end

-- Items one craft produces. Most recipes make one; a few make two (Fire Oil, Stonescale Oil): makesN.
local function Yield(s) return s.makesN or 1 end

-- A step can carry side recipes (also = {...}) you craft during the same skill range, for example the powder
-- that a later step turns into bombs. Their count shrinks with the parent step as you level.
-- Side recipe: { name=, spell=, crafts=, makes=, makesN=, m={{itemID,perCraft}} }
local function AlsoCrafts(parent, a, skill)
  local frac = (parent[2] - math.max(skill, parent[1])) / (parent[2] - parent[1])
  return math.max(1, math.ceil((a.crafts or 1) * frac))
end

-- How much of an item the route from a skill on uses up (its own steps' crafts only)
local function Uses(id, skill, route)
  local n = 0
  for _, t in ipairs(route or LS.route) do
    if skill < t[2] then
      local use = 0                                              -- less what the step's own side recipes make of it (the maces' stones)
      for _, m in ipairs(t.m or {}) do if m[1] == id then use = use + CraftsLeft(t, skill) * m[2] end end
      for _, a in ipairs(t.also or {}) do
        for _, m in ipairs(a.m or {}) do if m[1] == id then use = use + AlsoCrafts(t, a, skill) * m[2] end end
        if a.makes == id then use = use - AlsoCrafts(t, a, skill) * Yield(a) end
      end
      n = n + math.max(0, use)
    end
  end
  return n
end
-- Is a step's product a part the step is meant to make all of (powder, bolts, tubes)? Not leather: later steps use far more of that
-- than the scraps step makes, so the rest is bought. craftExtra = made as needed, however many (cloth bolts).
function LS.MakesAll(s, route)
  if not s.makes then return false end
  return s.craftExtra or Uses(s.makes, 0, route) <= (s[4] or s.crafts or 0) * Yield(s)
end
-- Crafts of a parts step that later steps still wait for, whatever your skill says
local function Owed(s, skill)
  if not s.makes or s.craftExtra or not LS.MakesAll(s) then return 0 end
  return math.max(0, math.ceil((Uses(s.makes, skill) - Have(s.makes)) / Yield(s)))
end
-- The step before stays the craft to do while its parts are short and it can still give points: { index, crafts, what they are for }
local making                                                  -- the part being made for the step you're on, until there is enough
local function Short(idx, skill)
  local s = LS.route[idx]
  for _, m in ipairs(s.m or {}) do
    local id, have = m[1], Have(m[1])
    local need = CraftsLeft(s, skill) * m[2]
    if have < m[2] or making == id and have < need then
      for i = idx - 1, 1, -1 do
        local t = LS.route[i]
        if t.makes == id and LS.MakesAll(t) then
          local sid = LS.ResolveSpell(t)
          local ri = sid and TS and Safe(TS.GetRecipeInfo, sid)
          if type(ri) ~= "table" or ri.learned == false then break end
          making = id
          return i, math.ceil((need - have) / Yield(t)), s.name
        end
      end
    end
  end
  making = nil
end
local function Tool(s)                                         -- the one spanner or rod a step makes: never put off for parts
  local o = s and LS.OUTPUT and LS.OUTPUT[LS.ResolveSpell(s) or 0]
  return o and LS.KEEP_ITEMS[o[1]] or false
end
local function Held(idx, skill)
  if Tool(LS.route[idx]) then return end
  local at = Tool(LS.route[idx - 1]) and idx - 2 or idx - 1
  local s = LS.route[at]
  local training = LS.TrainingStatus(skill)
  if training and training.atCap then return end
  local part, n, use = Short(idx, skill)
  if part then return part, n, use end
  if not s then return end
  local c = s.name and LS.STEPCOLORS and LS.STEPCOLORS[s.name:lower()]
  local n = c and skill < c[2] and Owed(s, skill) or 0
  if n == 0 then return end
  local sid = LS.ResolveSpell(s)
  local ri = sid and TS and Safe(TS.GetRecipeInfo, sid)
  if type(ri) ~= "table" or ri.learned == false then return end
  local D = Enum and Enum.TradeskillRelativeDifficulty
  if D and ri.relativeDifficulty == D.Trivial then return end
  for i = idx, #LS.route do
    for _, m in ipairs(LS.route[i].m or {}) do if m[1] == s.makes then return at, n, LS.route[i].name end end
  end
end

local function DiffKey(rinfo, frac)
  local D = Enum and Enum.TradeskillRelativeDifficulty
  if D and rinfo and rinfo.relativeDifficulty ~= nil then
    local v, k = rinfo.relativeDifficulty, "trivial"
    if v == D.Optimal then k = "optimal" elseif v == D.Medium then k = "medium" elseif v == D.Easy then k = "easy" end
    return k, false
  end
  return (frac < 0.6) and "optimal" or "medium", true
end

-- A recipe's name is its spell's name, which the game knows even when the profession window is closed.
local spellNames = {}
local function SpellName(id)
  if spellNames[id] then return spellNames[id] end
  local n
  if C_Spell and C_Spell.GetSpellName then n = Safe(C_Spell.GetSpellName, id) end
  if type(n) ~= "string" or n == "" then
    local info = C_Spell and C_Spell.GetSpellInfo and Safe(C_Spell.GetSpellInfo, id)
    n = type(info) == "table" and info.name or nil
  end
  if type(n) ~= "string" or n == "" then n = GetSpellInfo and Safe(GetSpellInfo, id) end
  if type(n) == "string" and n ~= "" then spellNames[id] = n return n end
end

-- Returns the step's recipe name, and whether it came from a real source (so it is worth remembering).
local function StepName(s, rinfo)
  if s.name then
    if s.tryNames and rinfo and rinfo.name then return rinfo.name, true end   -- the game's own spelling wins
    return s.name, true
  end
  if rinfo and rinfo.name then return rinfo.name, true end
  local id = s[3]
  if id and id > 0 then
    local n = SpellName(id)
    if n then return n, true end
    local ri = TS and Safe(TS.GetRecipeInfo, id)
    if ri and ri.name then return ri.name, true end
  end
  local mem = LS.PDB().names
  if mem and mem[s[1]] then return mem[s[1]], true end
  return "Recipe " .. tostring(id or "?"), false
end
local function Range(s)
  if s[2] - s[1] == 1 then return tostring(s[1]) end
  return s[1] .. "-" .. s[2]
end

-- Training ----------------------------------------------------------------
function LS.TrainersFor(rank)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac and fac:lower()
  local out = {}
  for _, t in ipairs(LS.TRAINERS[rank] or {}) do
    if t.side == "both" or not fac or t.side == fac then out[#out + 1] = t end
  end
  return out
end

-- The trainer nearest to you on your continent; without a position, one on your map, else the first (a capital city).
local function World(map, x, y)
  if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, cont, v = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
  if not (ok and cont and v) then return nil end
  local okXY, wx, wy = pcall(v.GetXY, v)
  if okXY and type(wx) == "number" and type(wy) == "number" then return cont, wx, wy end
end
local spots = {}                                            -- trainers don't move: { continent, x, y } by trainer
local function Nearest(list)
  local map = C_Map and Safe(C_Map.GetBestMapForUnit, "player")
  if not map then return 1 end
  local pos = Safe(C_Map.GetPlayerMapPosition, map, "player")
  local cont, px, py
  if pos then
    local ok, x, y = pcall(pos.GetXY, pos)
    if ok and x and y then cont, px, py = World(map, x, y) end
  end
  local best, dist
  if cont then
    for k, t in ipairs(list) do
      if not spots[t] then spots[t] = { World(t.map, t.x / 100, t.y / 100) } end
      local w = spots[t]
      if w[1] == cont then
        local d = (w[2] - px) ^ 2 + (w[3] - py) ^ 2
        if not dist or d < dist then best, dist = k, d end
      end
    end
  end
  if best then return best end
  for k, t in ipairs(list) do if t.map == map then return k end end
  return 1
end

function LS.PickTrainer(rank)
  local list = LS.TrainersFor(rank)
  if #list == 0 then return nil, 0, 0 end
  local db = LS.PDB()
  local i = db.trainer and db.trainer[rank]
  if not i or i > #list then
    i = Nearest(list)
  end
  return list[i], i, #list
end

function LS.NextTrainer(rank)
  local _, i, n = LS.PickTrainer(rank)
  if n == 0 then return end
  local db = LS.PDB()
  db.trainer = db.trainer or {}                -- not in db.pick: that is the recipe picked for the step, and goes with the step
  db.trainer[rank] = (i % n) + 1
end

-- First rank you have not trained yet and are eligible for, or about to be (within 15 skill points).
function LS.TrainingStatus(skill)
  local maxSkill = LS.PDB().maxSkill
  local level = UnitLevel and UnitLevel("player") or 1
  for _, t in ipairs(LS.TRAINING) do
    local trained
    if maxSkill then trained = maxSkill > t.capSkill else trained = skill > t.capSkill end
    if not trained then
      local out = { rank = t.rank, minSkill = t.minSkill, capSkill = t.capSkill, minLevel = t.minLevel, level = level, how = t.how }
      if skill >= t.minSkill then
        out.status = (level >= t.minLevel) and "ready" or "level"
      elseif skill >= t.minSkill - 15 then
        out.status = "soon"; out.away = t.minSkill - skill
      else
        return nil
      end
      out.atCap = skill >= t.capSkill or nil     -- no recipe gives points until this rank is learned
      out.trainer, out.pick, out.count = LS.PickTrainer(t.rank)
      return out
    end
  end
end

-- What the materials you still miss cost, or nil when a price isn't known (or nothing is missing).
local function MissingCost(mats)
  local gold = 0
  for _, m in ipairs(mats) do
    if m.missing > 0 then
      local p = Price(m.id)
      if not p then return nil end
      gold = gold + p * m.missing
    end
  end
  return gold > 0 and gold or nil
end

-- What can change in a crafting state while no profession window is open: how many of the step's materials you have, and the
-- training (a trainer visit, a level up). Updates st in place, cheaply; true when something changed.
function LS.Recount(st)
  if type(st) ~= "table" or st.gather or st.key ~= LS.prof then return false end
  local changed = false
  local mats = st.step and st.step.mats
  for _, m in ipairs(mats or {}) do
    local have = Have(m.id)
    if have ~= m.have then m.have, m.missing, changed = have, math.max(0, m.need - have), true end
  end
  if changed then st.step.gold = MissingCost(mats) end
  LS.ReadSkill()                                            -- notes the rank's cap when the game reports it
  local was, now = st.training, LS.TrainingStatus(st.skill)
  if (was and was.rank) ~= (now and now.rank) or (was and was.status) ~= (now and now.status)
     or (was and was.trainer) ~= (now and now.trainer) then changed = true end
  st.maxSkill = LS.PDB().maxSkill
  st.rank = st.maxSkill and RANK[st.maxSkill] or nil
  st.training, st.capped = now, now and now.atCap or nil
  return changed
end

function LS.GetState()
  LS.Detect()
  local skill, live = LS.ReadSkill()
  local known = skill
  skill = skill or 1
  if live then LS.PDB().skill = skill end
  local st = { skill = skill, live = live, total = LS.TOTAL, prof = LS.PROFNAME, key = LS.prof, ladder = {},
               line = LS.P.skillLine, accent = LS.P.accent, icon = LS.P.icon, stepTotal = #LS.route }
  st.maxSkill = LS.PDB().maxSkill
  st.rank = st.maxSkill and RANK[st.maxSkill] or nil
  st.training = LS.TrainingStatus(skill)
  st.capped = st.training and st.training.atCap or nil   -- the card and the button say to train before crafting
  st.check = LS.checkResult and LS.checkResult[LS.prof] or nil
  if LS.P.gather then return LS.GatherState(st, known) end
  -- a crafting profession chosen before it is learned: the card starts with the way to its first trainer. Never while a window is
  -- open: a window whose skill can't be read yet doesn't mean the profession isn't known.
  if not known and not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then
    st.unlearned = true
    st.training = LS.FirstRank("Learn it from a trainer to start. Already know it? Open its window once.")
  end

  local idx
  for i, s in ipairs(LS.route) do if skill < s[2] then idx = i break end end
  if not idx then st.complete = true st.stepNo = st.stepTotal return st end
  local held, owed, heldFor = Held(idx, skill)
  idx = held or idx
  st.stepNo = idx

  local s = LS.route[idx]
  local sid = LS.ResolveSpell(s)
  local rinfo = sid and TS and Safe(TS.GetRecipeInfo, sid)
  local frac = math.max(0, math.min(1, (skill - s[1]) / (s[2] - s[1])))
  local crafts = held and owed or math.max(CraftsLeft(s, skill), Owed(s, skill))
  local diff, estimated = DiffKey(rinfo, frac)

  local pd = LS.PDB()
  pd.names = pd.names or {}
  local sname, solid = StepName(s, rinfo)
  if solid then pd.names[s[1]] = sname end   -- remembered so /ls status can name steps for professions that aren't open

  st.step = {
    index = idx, spell = sid, name = sname, from = s[1], to = s[2],
    craftsLeft = crafts, difficulty = diff, estimated = estimated,
    learned = not (rinfo and rinfo.learned == false),
    icon = rinfo and rinfo.icon or nil, makes = s.makes,
    train = not held and s.train or nil, note = s.note, alt = s.alt and s.alt[2],
    hold = held and owed or nil, holdFor = heldFor,          -- past the step's skills, but later crafts still need its parts
    formula = s.formulaName or (s.formula and (LS.ITEM[s.formula] or ItemName(s.formula))),
  }
  -- Another recipe for this step: the player's own pick from Options (LS.PickOption), or with "cheapest at your skill" on, the
  -- recipe whose skill points cost least at live prices. Only recipes you know that the game shows still giving points.
  local function UseRecipe(rid, note)
    if not (TS and Enum and Enum.TradeskillRelativeDifficulty) then return false end
    local ri = Safe(TS.GetRecipeInfo, rid)
    local k = type(ri) == "table" and DiffWord(ri, Enum.TradeskillRelativeDifficulty) or nil
    if not (type(ri) == "table" and ri.learned ~= false and k and k ~= "trivial") then return false end
    crafts = math.max(1, math.ceil((s[2] - math.max(skill, s[1])) / GAIN[k]))
    s = { s[1], s[2], rid, crafts, name = ri.name }
    sid, rinfo, diff, estimated = rid, ri, k, false
    st.step.spell, st.step.name, st.step.craftsLeft, st.step.difficulty, st.step.estimated = rid, ri.name, crafts, k, false
    st.step.icon, st.step.makes, st.step.formula, st.step.learned = ri.icon, nil, nil, true
    st.step.note, st.step.alt = note, nil
    return true
  end
  local guideName = st.step.name
  st.step.guideSpell, st.step.guideName = sid, guideName
  local pick = pd.pick
  if pick and pick.step ~= idx then pd.pick = nil; pick = nil end
  if pick then
    if UseRecipe(pick.rid, "Your pick (the guide says " .. tostring(guideName) .. "). More > Use the guide's recipe goes back.") then
      st.step.picked = true
    else
      pd.pick = nil
    end
  elseif LS.SmartOn() and LS.SmartPick and not held then
    -- the advice must never stop the card: on a failure the card keeps the guide's recipe and the error is kept for /ls debug
    local ok, rid, why = pcall(LS.SmartPick, idx, sid, guideName, skill)
    if not ok then LS.lastError = rid; rid = nil end
    if rid and UseRecipe(rid, why) then st.step.smart = true end
  end
  st.step.mats = Mats(s, crafts)
  -- how many you can craft right now (only while the window is open: that's when the game knows)
  if sid and TS and ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) and LS.ProfKey(LS.ProfInfo()) == LS.prof then
    local can = Safe(TS.GetCraftableCount, sid)
    if type(can) ~= "number" and type(rinfo) == "table" then can = rinfo.numAvailable end
    if type(can) == "number" then st.step.can = can end
    st.step.enchant = type(rinfo) == "table" and rinfo.isEnchantingRecipe == true or nil
  end
  -- THE GAME HAS THE LAST WORD: the route says what usually works, the open window says what this recipe gives you now. A step
  -- whose recipe the game already shows grey gives no more points, so the card says so and names the best recipe you have instead.
  if diff == "trivial" and not estimated and st.step.learned and not held then
    st.step.grey = true
    local best = LS.LiveAlternative(sid)
    st.step.alt = best and ("Grey now (no more points). Try " .. best.name .. " (" .. best.word .. (best.can and best.can > 0
      and (", you can make " .. best.can) or "") .. ")") or "Grey now (no more points). Move on to the next step."
  end
  -- other recipes that give points (What next has them all), a big upgrade you can craft, or an enchant for a bare slot (only
  -- while the window is open: that's when the game knows)
  if LS.Advice and (LS.OpenWindowFrame and LS.OpenWindowFrame() or LS.windowOpen) then
    local ok, adv = pcall(LS.Advice, false, skill, st.step.guideSpell)
    local np = ok and adv and adv.next
    if np then
      local list, cur = {}, st.step.spell
      if np.best and np.best.o.id ~= cur then list[#list + 1] = np.best end
      for _, c in ipairs(np.others or {}) do if c.o.id ~= cur then list[#list + 1] = c end end
      st.step.options, st.step.bestOption = list, np.best and np.best.o.id or nil
    end
    if ok and adv and LS.DB().upgradeTips ~= false then
      local u = adv.gear and adv.gear[1]
      local mine = adv.gear and adv.gear.byRid and adv.gear.byRid[st.step.spell]
      local ci
      for _, c in ipairs(adv.classItems or {}) do if not c.ask then ci = c break end end
      for _, c in ipairs(st.step.options or {}) do
        local g = adv.gear and adv.gear.byRid and adv.gear.byRid[c.o.id]
        c.upgrade = g and g.text or nil
      end
      if mine then st.step.upgrade = "Keep one " .. mine.name .. ". " .. mine.text
      elseif u then st.step.upgrade = u.name .. ": " .. u.text
      elseif ci then st.step.upgrade = ci.name .. ": " .. ci.text
      elseif adv.enchants and adv.enchants[1] and not adv.enchants[1].ask then local e = adv.enchants[1]; st.step.upgrade = e.name .. ": " .. e.text end
      for _, w in ipairs(adv.writs or {}) do
        if w.rid then
          st.step.writ = (w.from == "writ" and "A Craftsman's Writ wants " or "A quest wants ") .. w.item .. ": you know the recipe"
            .. ((w.can or 0) > 0 and (" and can make " .. w.can .. " now") or ", but you're short of materials") .. "."
          break
        end
      end
    end
  end
  -- the step's best material to farm yourself (only ones you can: your level and gathering skills)
  if LS.FarmPlan and st.step.mats then
    local list = {}
    for _, m in ipairs(st.step.mats) do
      if (m.missing or 0) > 0 then
        local p = LS.PriceInfo and LS.PriceInfo(m.id)
        list[#list + 1] = { id = m.id, name = m.name, missing = m.missing, cost = p and p * m.missing or nil, vendor = LS.IsVendorItem(m.id) }
      end
    end
    local plan = LS.FarmPlan(nil, list)
    local trip = LS.FarmTrips and LS.FarmTrips(plan)[1]
    local best = plan[1]
    if trip and #trip.items > 1 then                                  -- several of the step's materials on one trip
      local names, value = {}, 0
      for _, o in ipairs(trip.items) do
        names[#names + 1] = LS.T.Commas(o.missing) .. " " .. o.name
        value = value + (o.value or 0)
      end
      local last = table.remove(names)
      st.step.farm = "Farm " .. table.concat(names, ", ") .. " and " .. last .. " together in " .. trip.zone .. ": "
        .. LS.TripLabel(trip.items) .. (value > 0 and (". Saves about " .. LS.T.Money(value)) or "") .. "."
    elseif best and best.ok then
      local how = best.label:gsub(", levels (%d+%-%d+)", " (levels %1)")
      st.step.farm = LS.T.Commas(best.missing) .. " " .. best.name .. ": " .. how .. ((best.where or "") ~= "" and (best.learned and " at your spot in " or " in ") .. best.where or "")
        .. (best.value and (". Saves about " .. LS.T.Money(best.value)) or "") .. "." .. (best.learned and " Click it under Materials to go there." or "")
    end
  end
  -- the route's alternative for this stretch (Data.lua), priced at your prices: say so when it's clearly cheaper than the
  -- guide's recipe, counting only what you'd still have to buy
  local plan = LS.ALTS and LS.ALTS[LS.prof or ""] and LS.ALTS[LS.prof or ""][s[1] .. "-" .. s[2]]
  if plan and st.step.mats and not st.step.picked and not st.step.smart and not st.step.grey then
    local function BuyCost(mats)
      local c = 0
      for _, m in ipairs(mats) do
        if (m.missing or 0) > 0 then
          local p = LS.PriceInfo(m.id)
          if not p then return nil end
          c = c + p * m.missing
        end
      end
      return c
    end
    local g = BuyCost(st.step.mats)
    local lo = math.max(skill, s[1])
    local n = math.max(1, math.ceil(plan.crafts * (s[2] - lo) / (s[2] - s[1])))
    local am = {}
    for _, m in ipairs(plan.m) do am[#am + 1] = { id = m[1], missing = math.max(0, m[2] * n - Have(m[1])) } end
    local a = BuyCost(am)
    if g and a and g - a >= math.max(500, g * 0.1) then
      local rid = LS.ResolveSpell({ name = plan.name }) or plan.spell
      local ri = rid and TS and Safe(TS.GetRecipeInfo, rid)
      local known = type(ri) == "table" and ri.learned ~= false
      local M = LS.T.Money
      st.step.cheaper = plan.name .. ": about " .. M(a) .. " for " .. n .. " crafts instead of " .. M(g) .. "."
        .. (known and " You know it: pick it in More." or " Learn or buy its recipe to use it.")
      st.step.cheaperSave, st.step.cheaperName, st.step.cheaperKnown = g - a, plan.name, known
    end
  end
  -- Working Overtime (WoW Forever's Legacy perk): skill-ups come more often on yellow and green recipes, so fewer crafts
  if LS.DB().overtime and (diff == "medium" or diff == "easy") and not st.step.grey then
    st.step.note = (st.step.note and (st.step.note .. " ") or "") .. "Working Overtime: each rank makes yellow and green skill-ups about 4% more likely (about 20% at rank 5, from players' logged crafts), so this step likely takes up to 1 in 6 fewer crafts than shown. Buy in smaller batches."
  end
  if s.also then
    st.step.also = {}
    for _, a in ipairs(s.also) do
      local n = AlsoCrafts(s, a, skill)
      st.step.also[#st.step.also + 1] = { name = a.name, crafts = n, makes = a.makes, mats = Mats(a, n) }
    end
  end
  st.step.gold = MissingCost(st.step.mats)

  for i = math.max(1, idx - 1), math.min(#LS.route, idx + 3) do
    local r = LS.route[i]
    local ri = (i == idx) and rinfo or nil
    st.ladder[#st.ladder + 1] = {
      range = Range(r), from = r[1], to = r[2], name = (StepName(r, ri)),
      status = (i < idx) and "done" or ((i == idx) and "now" or "next"),
      train = r.train and true or nil,
      spell = (i == idx) and sid or LS.ResolveSpell(r),   -- what a click on the row opens (nil until the recipe is matched)
    }
  end
  return st
end

-- Totals for everything from the current skill to the end of the route, minus what you own.
-- Items a step crafts itself (bolts, powders, oils) are subtracted so they are not counted twice. A recipe that makes
-- two per craft says so with makesN; side recipes (also = {...}) are counted like steps.
-- A step flagged craftExtra (cloth bolts) is the way you get that item: if later steps use more of it than the
-- skill-up crafts produce, the shortfall is turned into the raw material to craft it, so the list says what to buy.
-- The next training bracket's top (75, 150, 225, 300) above a skill: what the shopping list's "to next training" covers.
function LS.NextBracket(skill)
  for _, cap in ipairs({ 75, 150, 225 }) do if skill < cap then return cap end end
  return LS.TOTAL
end
-- The shopping list's reach: "rank" = up to the next training bracket, otherwise the whole rest of the route. Players with
-- the Working Overtime perk need fewer crafts, so the smaller batch is their default.
function LS.ShopScope()
  local db = LS.DB()
  if db.shopScope then return db.shopScope end
  return db.overtime and "rank" or "all"
end

function LS.ShopList(forKey, forSkill, upTo)
  if not forKey then LS.Detect() end
  local skill = forSkill or LS.ReadSkill() or 1
  if LS.P.gather then return {}, skill, { cost = 0, priced = 0, unpriced = 0, untilSkill = LS.TOTAL } end   -- nothing to buy
  local untilS = upTo or ((not forKey and LS.ShopScope() == "rank") and LS.NextBracket(skill) or nil)
  if untilS and untilS >= LS.TOTAL then untilS = nil end
  local tot, gross, made, madeByName, maker, order, byWord = {}, {}, {}, {}, {}, {}, {}
  for _, s in ipairs(LS.route) do
    -- what you make yourself, looked up over the whole route, even past steps
    if s.makes then maker[s.makes] = s; order[#order + 1] = s.makes end
    if s.makesName then byWord[s.makesName:lower()] = s end
    for _, a in ipairs(s.also or {}) do if a.makes then maker[a.makes] = a; order[#order + 1] = a.makes end end
  end
  -- what a recipe needs, and what it makes (so a stack you craft yourself is not bought as well)
  local goes = {}                                            -- what each material goes into: { [id] = { { name, n, to = the step's last skill } } }
  local function Goes(id, name, n, to)
    goes[id] = goes[id] or {}
    for _, g in ipairs(goes[id]) do if g.name == name then g.n = g.n + n; g.to = math.max(g.to, to) return end end
    table.insert(goes[id], { name = name, n = n, to = to })
  end
  local function Tally(step, crafts, to)
    for _, m in ipairs(Mats(step, crafts)) do
      Goes(m.id, step.makes and ItemName(step.makes) or (StepName(step)) or "", m.need, to)
      tot[m.id] = (tot[m.id] or 0) + m.need
      gross[m.id] = (gross[m.id] or 0) + m.need
    end
    for _, o in ipairs(step.once or {}) do        -- one-time items for the step: a tool, quest hand-ins {itemID, count}
      tot[o[1]] = (tot[o[1]] or 0) + o[2]
      gross[o[1]] = (gross[o[1]] or 0) + o[2]
    end
    local out = crafts * Yield(step)
    if step.makes then
      tot[step.makes] = (tot[step.makes] or 0) - out
      made[step.makes] = (made[step.makes] or 0) + out
    end
    if step.makesName then
      local k = step.makesName:lower()
      madeByName[k] = (madeByName[k] or 0) + out
    end
  end
  for _, s in ipairs(LS.route) do
    if skill < s[2] and (not untilS or s[1] < untilS) then
      -- a step that runs past the bracket only counts its share up to it
      local lo = math.max(skill, s[1])
      local part = (untilS and s[2] > untilS) and ((untilS - lo) / (s[2] - lo)) or 1
      Tally(s, math.max(1, math.ceil(s[4] * LS.Share(s, lo, untilS))), s[2])
      for _, a in ipairs(s.also or {}) do Tally(a, math.max(1, math.ceil(AlsoCrafts(s, a, skill) * part)), s[2]) end
    end
  end
  for id in pairs(tot) do
    local byName = madeByName[ItemName(id):lower()]
    if byName then tot[id] = tot[id] - byName; made[id] = (made[id] or 0) + byName end
    local s = byWord[ItemName(id):lower()]
    if s and not maker[id] then maker[id] = s; order[#order + 1] = id end
  end
  -- shortfall of a craftable intermediate -> raw materials (minus the ones already in your bags)
  local extras, uses = {}, {}
  for i = #order, 1, -1 do                                   -- the last maker first: a tube goes into a gizmo, not the other way round
    local id, step = order[i], maker[order[i]]
    local short = tot[id]
    if short and short > 0 and not (step.makes and LS.MakesAll(step)) then
      -- more of it than you were ever meant to make (leather), or a tool: only what your own spare materials still give
      local n = math.ceil(math.max(0, short - Have(id)) / Yield(step))
      for _, m in ipairs(Mats(step, 1)) do n = math.min(n, math.floor(math.max(0, Have(m.id) - math.max(0, tot[m.id] or 0)) / m.per)) end
      if n > 0 then
        tot[id] = short - n * Yield(step)
        for _, m in ipairs(Mats(step, 1)) do tot[m.id] = (tot[m.id] or 0) + n * m.per end
      end
    elseif short and short > 0 then
      tot[id] = nil
      local extra = short - Have(id)
      if short > extra then uses[id] = math.min(short, Have(id)) end
      if extra > 0 then
        local n = math.ceil(extra / Yield(step))          -- crafts needed to make that many
        for _, m in ipairs(Mats(step, 1)) do
          tot[m.id] = (tot[m.id] or 0) + n * m.per
          Goes(m.id, ItemName(id), n * m.per, untilS or LS.TOTAL)
          local list = extras[m.id] or {}
          extras[m.id] = list
          list[#list + 1] = { id = id, name = ItemName(id), count = extra, raw = n * m.per }
        end
      end
    end
  end
  local out = {}
  local totals = { cost = 0, priced = 0, unpriced = 0, source = LS.PriceSource(), uses = uses }      -- uses: what comes out of your bags
  for id, need in pairs(tot) do
    local have = Have(id)
    if need > 0 and have > 0 then uses[id] = (uses[id] or 0) + math.min(need, have) end
    local miss = need - have
    if need > 0 and miss > 0 then
      local e = { id = id, name = ItemName(id), need = need, have = have, missing = miss,
                  gross = gross[id], made = made[id], extras = extras[id], goes = goes[id] }
      if e.extras then table.sort(e.extras, function(a, b) return a.name < b.name end) end
      local p, src = LS.PriceInfo(id)
      e.vendor = LS.IsVendorItem(id) or nil
      if p then
        e.price, e.cost, e.src = p, p * miss, src
        totals.cost = totals.cost + e.cost
        totals.priced = totals.priced + 1
      else
        totals.unpriced = totals.unpriced + 1
      end
      out[#out + 1] = e
    end
  end
  table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
  for _, e in ipairs(out) do if e.src == "vendor" then totals.vendor = (totals.vendor or 0) + 1 end end
  totals.untilSkill = untilS or LS.TOTAL
  totals.back = LS.SellBack(skill, untilS)
  return out, skill, totals
end

-- What you can sell back of what the route makes from `skill` (to `upTo`): the products no later step uses and you don't
-- keep as a tool. Returns { vendor = copper, auction = copper (the better of auction after its 5% cut and vendor),
-- items = kinds, unpriced = kinds with no price yet, list = { [itemID] = count } }.
LS.KEEP_ITEMS = { [6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true,   -- enchanting rods
  [6219] = true, [10498] = true }                                                                -- spanner, micro-adjustor
function LS.SellBack(skill, upTo)
  if LS.P.gather then return { vendor = 0, auction = 0, items = 0, unpriced = 0, list = {} } end            -- nothing is made
  local used = {}
  for _, s in ipairs(LS.route or {}) do
    for _, m in ipairs(s.m or {}) do used[m[1]] = true end
    for _, a in ipairs(s.also or {}) do for _, m in ipairs(a.m or {}) do used[m[1]] = true end end
  end
  local list = {}
  for _, s in ipairs(LS.route or {}) do
    if skill < s[2] and (not upTo or s[1] < upTo) and not s.makes and not s.makesName then
      local lo = math.max(skill, s[1])
      local crafts = math.max(1, math.ceil(s[4] * LS.Share(s, lo, upTo)))
      local sid = LS.ResolveSpell(s)
      local o = sid and LS.OUTPUT and LS.OUTPUT[sid]
      if not o and s.name then                                   -- the game-data recipe, if the window gave another ID
        local gen = LS.RECIPEID and LS.RECIPEID[LS.prof or ""]
        local gid = gen and gen[s.name:lower()]
        o = gid and LS.OUTPUT and LS.OUTPUT[gid]
      end
      local sch = sid and TS and Safe(TS.GetRecipeSchematic, sid, false)   -- the open window knows the product best
      if type(sch) == "table" and type(sch.outputItemID) == "number" and sch.outputItemID > 0 then
        o = { sch.outputItemID, (o and o[2]) or Yield(s) }
      end
      if o and o[1] and not used[o[1]] and not LS.KEEP_ITEMS[o[1]] then list[o[1]] = (list[o[1]] or 0) + crafts * (o[2] or 1) end
    end
  end
  local r = { vendor = 0, auction = 0, items = 0, unpriced = 0, list = list }
  for id, n in pairs(list) do
    r.items = r.items + 1
    ItemName(id)                                              -- asks the game for the item if it isn't cached yet
    local v, a = SellPrice(id), AuctionPrice(id)
    if v then r.vendor = r.vendor + v * n end
    if v or a then r.auction = r.auction + math.max(v or 0, a and math.floor(a * 0.95) or 0) * n
    else r.unpriced = r.unpriced + 1 end
  end
  return r
end

-- The best recipe you know in the open window that still gives points: orange before yellow, ones you can make now first.
function LS.LiveAlternative(except)
  if not (TS and Enum and Enum.TradeskillRelativeDifficulty) then return nil end
  local D = Enum.TradeskillRelativeDifficulty
  local ids = Safe(TS.GetAllRecipeIDs)
  local best, bestScore
  for _, rid in ipairs(type(ids) == "table" and ids or {}) do
    if rid ~= except then
      local ri = Safe(TS.GetRecipeInfo, rid)
      if type(ri) == "table" and ri.learned ~= false and type(ri.name) == "string"
         and (ri.relativeDifficulty == D.Optimal or ri.relativeDifficulty == D.Medium) then
        local can = Safe(TS.GetCraftableCount, rid)
        if type(can) ~= "number" then can = ri.numAvailable end
        local score = ((ri.relativeDifficulty == D.Optimal) and 2 or 1) + ((type(can) == "number" and can > 0) and 4 or 0)
        if not bestScore or score > bestScore or (score == bestScore and ri.name < best.name) then
          best = { id = rid, name = ri.name, can = can, word = (ri.relativeDifficulty == D.Optimal) and "orange" or "yellow" }
          bestScore = score
        end
      end
    end
  end
  return best
end

-- CRAFTING OPTIONS. Every recipe you know that still gives points at your skill, straight from the open window (so it fits WoW
-- Forever's own recipes), with what it costs, what it sells for and what a skill point costs you that way. Prices are real only:
-- Auctionator's for materials and for the auction value of what you make, else the game's own vendor price for it. Points per
-- craft are the usual odds by colour (orange always, yellow about 6 in 10, green about 1 in 4), so per-point figures are estimates.
local function OptionMats(rid, facts)
  local out = {}
  local sch = Safe(TS.GetRecipeSchematic, rid, false)
  if type(sch) == "table" and sch.reagentSlotSchematics then
    for _, slot in ipairs(sch.reagentSlotSchematics) do
      local r = slot.reagents and slot.reagents[1]
      if r and r.itemID and (slot.quantityRequired or 0) > 0 then
        local f = facts[r.itemID]                                    -- the same few dozen materials in hundreds of recipes
        if not f then f = { ItemName(r.itemID), Have(r.itemID), Price(r.itemID) }; facts[r.itemID] = f end
        out[#out + 1] = { id = r.itemID, per = slot.quantityRequired, name = f[1], have = f[2], price = f[3] }
      end
    end
  end
  return out, sch
end
local kept = {}                                                    -- several parts of one refresh ask for the same list
function LS.CraftOptions()
  if not (TS and Enum and Enum.TradeskillRelativeDifficulty) then return nil end
  if not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) then return nil end
  local info = LS.ProfInfo()
  if type(info) == "table" and LS.ProfKey(info) ~= LS.prof then return nil end
  local mode = LS.DB().optSort or "points"
  local now = GetTime and GetTime()
  if kept.list and now and kept.at == now and kept.prof == LS.prof and kept.mode == mode and kept.news == LS.recipeNews then return kept.list end
  local D = Enum.TradeskillRelativeDifficulty
  local ids = Safe(TS.GetAllRecipeIDs)
  local list, facts = {}, {}
  for _, rid in ipairs(type(ids) == "table" and ids or {}) do
    local ri = Safe(TS.GetRecipeInfo, rid)
    if type(ri) == "table" and ri.learned ~= false and type(ri.name) == "string" then
      local k = DiffWord(ri, D)
      if k ~= "trivial" then
        local mats, sch = OptionMats(rid, facts)
        local cost, priced = 0, true
        for _, m in ipairs(mats) do if m.price then cost = cost + m.price * m.per else priced = false end end
        local outID = type(sch) == "table" and sch.outputItemID or nil
        local qn = 1
        if type(sch) == "table" and type(sch.quantityMin) == "number" then qn = (sch.quantityMin + (sch.quantityMax or sch.quantityMin)) / 2 end
        local value, src
        local ah = outID and AuctionPrice(outID)
        if ah then value, src = ah * qn, "auction" else
          local v = outID and SellPrice(outID)
          if v then value, src = v * qn, "vendor" end
        end
        local can = Safe(TS.GetCraftableCount, rid)
        if type(can) ~= "number" then can = ri.numAvailable end
        local o = { id = rid, name = ri.name, icon = ri.icon, diff = k, gain = GAIN[k], mats = mats, out = outID,
                    cost = (#mats > 0 and priced) and cost or nil, value = value, valueSrc = src, can = can }
        if o.cost and o.value then o.net = o.cost - o.value end            -- per craft: positive costs you, negative earns
        if o.net then o.perPoint = o.net / o.gain end
        list[#list + 1] = o
      end
    end
  end
  table.sort(list, function(a, b)
    local ka, kb
    if mode == "profit" then ka, kb = a.net, b.net else ka, kb = a.perPoint, b.perPoint end
    if (ka ~= nil) ~= (kb ~= nil) then return ka ~= nil end
    if ka and kb and ka ~= kb then return ka < kb end
    if a.gain ~= b.gain then return a.gain > b.gain end
    return a.name < b.name
  end)
  kept = { list = list, at = now, prof = LS.prof, mode = mode, news = LS.recipeNews }
  return list
end

-- "Let the craft card follow this advice" (Advisor.lua). The 1.1-1.5 "cheapest at your skill" switch carries over.
function LS.SmartOn() local db = LS.DB(); return db.smart or (db.smart == nil and db.cheapest) or false end
function LS.SetSmart(on)
  local db = LS.DB()
  db.smart = on and true or false
  db.cheapest = nil
  LS.PDB().smart = nil
  if LS.AdviceReset then LS.AdviceReset() end
  LS.Refresh()
end
LS.SetCheapest = LS.SetSmart

-- Make one of those the craft card's recipe for the current step (nil = back to the guide's own). The choice holds until the
-- step changes, or until the game shows that recipe grey.
function LS.PickOption(rid)
  local pd = LS.PDB()
  if rid then
    local st = LS.state
    pd.pick = { rid = rid, step = st and st.stepNo or nil }
  else
    pd.pick = nil
  end
  LS.Refresh()
end

-- THE ROUTE AGAINST YOUR GAME (WoW Forever has its own recipes and changes, so a guide can be wrong for it): every step of the open
-- profession checked against the window's own list. "missing" = no recipe of that name here (not taught yet, or named differently);
-- "grey" = the game says the recipe goes grey before the step ends (its maxTrivialLevel). Returns the issues, or nil with no window.
function LS.RouteCheck()
  if LS.P.gather then return nil end
  local map = LS.RecipeMap()
  if not map then return nil end
  local out = {}
  for i, s in ipairs(LS.route) do
    local rid = LS.ResolveSpell(s)
    local ri = rid and Safe(TS.GetRecipeInfo, rid)
    local label = s.name or (type(ri) == "table" and ri.name) or ("recipe " .. tostring(rid))
    if not (type(ri) == "table") then
      out[#out + 1] = { i = i, kind = "missing", text = ("step %d (%d-%d) %s: not in your recipe list"):format(i, s[1], s[2], label) }
    else
      local g = ri.maxTrivialLevel
      if type(g) == "number" and g > 0 then
        out.greyKnown = (out.greyKnown or 0) + 1
        if s[2] > g then
          out[#out + 1] = { i = i, kind = "grey", text = ("step %d (%d-%d) %s: grey at %d in your game"):format(i, s[1], s[2], label, g) }
        end
      end
    end
  end
  out.greyKnown = out.greyKnown or 0          -- steps whose grey level the game reported (0 = the game doesn't say, so grey can't be checked)
  return out
end

-- Small serializable copy for companions, plus callbacks.
function LS.Publish(st)
  local ex = { profession = st.prof, skill = st.skill, complete = st.complete or false }
  if st.step then
    ex.recipe, ex.craftsLeft, ex.until_ = st.step.name, st.step.craftsLeft, st.step.to
    ex.difficulty = st.step.difficulty
    ex.need = {}
    for _, m in ipairs(st.step.mats) do
      if m.missing > 0 then ex.need[#ex.need + 1] = m.missing .. " " .. m.name end
    end
  end
  LS.DB().export = ex
  for _, fn in ipairs(LS.callbacks) do pcall(fn, st) end
end

-- Profession planner: for every profession, what the rest of its route needs at today's prices (minus what you own), so you can
-- see which one is cheapest to level before you start. Skill comes from the game when it knows it, else the last one seen, else 1.
function LS.Plan()
  local keep = LS.prof
  local rows = {}
  for k in pairs(LS.PROFS) do if not LS.PROFS[k].gather then      -- gathering costs nothing: the planner lists it apart
    LS.SetProfession(k)
    local skill, live = LS.ReadSkill()
    local known = skill ~= nil
    skill = skill or 1
    local row = { key = k, name = LS.PROFNAME, icon = LS.P.icon, skill = skill, known = known, live = live, total = LS.TOTAL }
    if skill >= LS.TOTAL then row.done = true
    else
      local list, _, totals = LS.ShopList(k, skill)
      row.items, row.cost, row.priced, row.unpriced = #list, totals.cost, totals.priced, totals.unpriced
      row.back = totals.back
      row.net = totals.cost - ((totals.back and totals.back.vendor) or 0)    -- what it costs after vendoring what you make
      local left = 0
      for _, r in ipairs(LS.route) do if skill < r[2] then left = left + 1 end end
      row.steps = left
    end
    rows[#rows + 1] = row
  end end
  LS.SetProfession(keep)
  table.sort(rows, function(a, b)
    if (a.done or false) ~= (b.done or false) then return not a.done end
    local ca = (a.unpriced or 0) == 0 and (a.net or a.cost) or nil
    local cb = (b.unpriced or 0) == 0 and (b.net or b.cost) or nil
    if (ca ~= nil) ~= (cb ~= nil) then return ca ~= nil end
    if ca and cb and ca ~= cb then return ca < cb end
    if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) < (b.cost or 0) end
    return a.name < b.name
  end)
  return rows
end

-- What the picker's tiles show, by profession: name, icon, accent, total, skill (nil = not learned), train (the next rank can be learned
-- now), following (the guide on screen).
function LS.PickerRows()
  local keep, rows = LS.prof, {}
  local tracked = LS.TrackKey()
  for k, P in pairs(LS.PROFS) do
    LS.SetProfession(k)
    local skill = LS.ReadSkill()
    local t = skill and LS.TrainingStatus(skill)
    rows[k] = { key = k, name = P.name, icon = P.icon, accent = P.accent, total = P.total, skill = skill,
                train = t and t.status == "ready" or nil, following = tracked == k or nil }
  end
  LS.SetProfession(keep)
  return rows
end

-- One row per profession, from the skill last seen in each (open each window once).
function LS.Overview()
  local keep = LS.prof
  local keys = {}
  for k in pairs(LS.PROFS) do keys[#keys + 1] = k end
  table.sort(keys)
  local rows = {}
  for _, k in ipairs(keys) do
    LS.SetProfession(k)
    local pd = LS.PDB()
    local row = { name = LS.PROFNAME, skill = pd.skill, total = LS.TOTAL, gather = LS.P.gather }
    if row.gather then row.skill = LS.ReadGather() end
    if row.skill then
      for _, r in ipairs(LS.route) do
        if row.skill < r[2] then
          local nm, solid = StepName(r, nil)
          row.step = solid and nm or "next step"
          row.range = Range(r)
          break
        end
      end
      row.training = LS.TrainingStatus(row.skill)
    end
    rows[#rows + 1] = row
  end
  LS.SetProfession(keep)
  return rows
end

-- A cost after selling back what you make, as words. Long: the sure figure (selling to a vendor) and, when the auction
-- house pays more, that one too ("19g 30s  ·  a profit of 2g at auction"). Short, for a narrow column: the best case
-- ("net from 9g 10s", "can profit 2g").
function LS.Net(cost, back, short)
  local M, P, C = LS.T.Money, LS.T.Paint, LS.T.C
  local hi = cost - (back and back.vendor or 0)
  local lo = cost - (back and math.max(back.auction or 0, back.vendor or 0) or 0)
  if short then
    if lo < 0 then return "can profit " .. M(-lo) end
    return (lo < hi and "net from " or "net ") .. M(lo)
  end
  local function one(v) if v < 0 then return "a profit of " .. M(-v) end return M(v) end
  if lo >= hi then return one(hi) end
  return one(hi) .. P(C and C.faint or { 0.5, 0.5, 0.5 }, "  ·  ") .. one(lo) .. P(C and C.faint or { 0.5, 0.5, 0.5 }, " at auction")
end
