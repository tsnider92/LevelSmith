-- Best move (desktop only): the guide looks at what you have and says what to do now. Your materials, skills and prices, and what your
-- other characters left behind, become a short ranked list: craft what you already have the materials for, train or learn first, sell
-- materials nobody needs, sell them and make something cheaper instead, send them to an alt, switch to an alt, or start on the
-- profession that costs least. It walks the same routes as the guide; prices are Auctionator's or a vendor's, never invented.
--   LS.Moves()    the list, best first: { kind, prof, title, why, gain (points) or gold, spell, alt, trainer = go there, shop = open it }
--   LS.MoveNote(st)  one line for the craft card when the best move is somewhere else
local _, LS = ...
local T = LS.T
local C = T.C
local Safe = LS.Safe
local TS = LS.TS or C_TradeSkillUI
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local CUT = 0.95                    -- what the auction house leaves you
local WORTH = 1.2                   -- selling and buying something else has to be this much better before we say so
local CLEAR = 500                   -- copper a point: less isn't worth leaving the plan you shopped for
local FEW = 5                       -- points below which sending things or switching characters isn't worth the walk
local MAIN = { alchemy = true, blacksmithing = true, enchanting = true, engineering = true, leatherworking = true, tailoring = true,
               mining = true, herbalism = true, skinning = true }

-- every material the routes use, and per profession which step crafts one (bolts of cloth, blasting powder)
local MATS, MAKERS, TOOLS = {}, {}, {}                             -- TOOLS: the one hammer a step asks for, never used up or sold
for key, P in pairs(LS.PROFS) do
  if not P.gather then
    MAKERS[key] = {}
    for _, s in ipairs(P.route) do
      for _, m in ipairs(s.m or {}) do MATS[m[1]] = true end
      for _, a in ipairs(s.also or {}) do for _, m in ipairs(a.m or {}) do MATS[m[1]] = true end end
      for _, o in ipairs(s.once or {}) do if o[2] == 1 then TOOLS[o[1]] = true else MATS[o[1]] = true end end
      if LS.MakesAll(s, P.route) then MAKERS[key][s.makes] = s end
    end
  end
end

-- What each character leaves behind: its materials and the professions it has (beside its gear, Alts.lua). ----------------------------
function LS.SaveBags()
  local c = LS.CharDB()
  local mats, profs, any = {}, {}, false
  for id in pairs(MATS) do local n = LS.Have(id); if n > 0 then mats[id] = n end end
  local keep = LS.prof
  for key in pairs(LS.PROFS) do
    LS.SetProfession(key)
    local skill, live = LS.ReadSkill()
    if skill and live then profs[key], any = floor(skill), true; LS.PDB().skill = skill end
  end
  LS.SetProfession(keep)
  c.mats = mats
  if any then c.profs = profs end                                  -- nothing at all: the game is still loading
end
local function Profs(c)
  if c.profs then return c.profs end
  local out = {}                                                   -- a character last played before this was kept
  for key, p in pairs(c.p or {}) do if type(p) == "table" and p.skill and LS.PROFS[key] then out[key] = floor(p.skill) end end
  return out
end

-- Walking a route with what is in a character's bags ------------------------------------------------------------------------------
local function Name(s)
  return s.name or (s[3] and s[3] > 0 and C_Spell and Safe(C_Spell.GetSpellName, s[3])) or (s.makes and LS.ItemName(s.makes)) or "the next recipe"
end
local function Knows(c, key, s)
  if c == LS.CharDB() then
    local keep = LS.prof
    LS.SetProfession(key)
    local yes = LS.Knows(s)
    LS.SetProfession(keep)
    return yes
  end
  local p = (c.p or {})[key] or {}
  if (p.known or {})[LS.StepKey(s)] then return true end
  if p.looked then return false end
end
-- How far a character may go: the skill its rank stops at, and the ranks it can learn on the way
local function Limit(c, key, skill)
  local cap = ((c.p or {})[key] or {}).maxSkill
  local ranks = {}
  for _, t in ipairs(LS.PROFS[key].training) do
    local trained = cap and cap > t.capSkill or not cap and skill > t.capSkill
    if not trained then
      if (c.level or 1) < t.minLevel then return t.capSkill, ranks, t end
      ranks[#ranks + 1] = t
    end
  end
  return LS.PROFS[key].total, ranks
end
-- Takes n of an item out of the bags, crafting it first when the route does that (bolts). Vendor goods are bought on the way.
local function Take(r, id, n, deep)
  local have = r.pool[id] or 0
  if have >= n then r.pool[id] = have - n return true end
  local maker = MAKERS[r.key][id]
  if maker and not deep then
    local per = maker.makesN or 1
    local k = ceil((n - have) / per)
    for _, m in ipairs(maker.m) do if not Take(r, m[1], m[2] * k, true) then return false end end
    r.pool[id] = have + k * per - n
    return true
  end
  if not LS.IsVendorItem(id) then return false end
  r.pool[id] = 0
  r.buy[id] = (r.buy[id] or 0) + n - have
  return true
end

-- The points a character gets out of a pile of materials by following the route from its skill.
-- { points, from, to, crafts = { { name, n, spell, learn } }, used = { [item] = n }, buy = { [vendor item] = n }, ranks = to train on the way }
function LS.Reach(c, key, pile, from)
  local P = LS.PROFS[key]
  local limit, ranks = Limit(c, key, from)
  local r = { key = key, from = from, pool = {}, buy = {}, crafts = {}, ranks = {}, used = {} }
  for id, n in pairs(pile) do r.pool[id] = n end
  local at = from
  for _, s in ipairs(P.route) do
    if at < s[2] and at < limit then
      local learn = Knows(c, key, s) == false
      if learn and (s.formulaName or s.formula) then break end      -- not from a trainer: can't count on it
      local each, n, stop = (s[2] - s[1]) / max(1, s[4]), 0, false
      for _, o in ipairs(s.once or {}) do if not TOOLS[o[1]] and (r.pool[o[1]] or 0) < o[2] and not LS.IsVendorItem(o[1]) then stop = true end end
      while not stop and at < min(s[2], limit) - 0.001 do
        local before = {}
        for id, v in pairs(r.pool) do before[id] = v end
        local bought = {}
        for id, v in pairs(r.buy) do bought[id] = v end
        for _, m in ipairs(s.m or {}) do if not stop and not Take(r, m[1], m[2]) then stop = true end end
        if stop then r.pool, r.buy = before, bought                  -- half a craft doesn't count
        else
          n, at = n + 1, at + each
          if s.makes then r.pool[s.makes] = (r.pool[s.makes] or 0) + (s.makesN or 1) end
        end
      end
      if n > 0 then r.crafts[#r.crafts + 1] = { name = Name(s), n = n, spell = s[3] and s[3] > 0 and s[3] or nil, learn = learn or nil, step = s } end
      if stop then break end
    end
  end
  r.to = min(floor(at + 0.001), limit)
  r.points = max(0, r.to - from)
  for id, n in pairs(pile) do local u = n - (r.pool[id] or 0); if u > 0 and MATS[id] then r.used[id] = u end end
  for _, t in ipairs(ranks) do if t.capSkill < r.to then r.ranks[#r.ranks + 1] = t.rank end end
  return r
end

-- What the rest of a character's routes will use: { [item] = n }
local function Needs(c, need, only)
  for key, skill in pairs(Profs(c)) do
    local P = LS.PROFS[key]
    if not P.gather and (not only or key == only) and skill < P.total then
      local mine = {}
      for _, s in ipairs(P.route) do
        if skill < s[2] then
          local part = (s[2] - max(skill, s[1])) / (s[2] - s[1])
          local n = ceil(s[4] * LS.Share(s, skill))
          for _, m in ipairs(s.m or {}) do mine[m[1]] = (mine[m[1]] or 0) + n * m[2] end
          for _, a in ipairs(s.also or {}) do for _, m in ipairs(a.m or {}) do mine[m[1]] = (mine[m[1]] or 0) + ceil((a.crafts or 1) * part) * m[2] end end
          for _, o in ipairs(s.once or {}) do mine[o[1]] = (mine[o[1]] or 0) + o[2] end
          if s.makes then mine[s.makes] = (mine[s.makes] or 0) - n * (s.makesN or 1) end
        end
      end
      for id, maker in pairs(MAKERS[key]) do                        -- more bolts than the points make: more cloth
        local short = mine[id] or 0
        if short > 0 then for _, m in ipairs(maker.m) do mine[m[1]] = (mine[m[1]] or 0) + ceil(short / (maker.makesN or 1)) * m[2] end end
      end
      for id, n in pairs(mine) do if n > 0 then need[id] = (need[id] or 0) + n end end
    end
  end
  return need
end

local function Tradable(id)
  local bind = select(14, (GetItemInfo or C_Item.GetItemInfo)(id))
  return bind ~= 1 and bind ~= 4
end
local function SellFor(id)                                          -- what one brings you
  local a, v = LS.AuctionPrice(id), LS.SellPrice(id)
  a = a and a * CUT
  if a and (not v or a > v) then return a, true end
  return v
end
local function List(ids, most)                                      -- "40 Linen Cloth and 2 more"
  local rows, names = {}, {}
  for id, n in pairs(ids) do rows[#rows + 1] = { id = id, n = n, worth = (SellFor(id) or 0) * n } end
  table.sort(rows, function(a, b) if a.worth ~= b.worth then return a.worth > b.worth end return a.id < b.id end)
  for i = 1, min(most, #rows) do names[i] = T.Commas(rows[i].n) .. " " .. LS.ItemName(rows[i].id) end
  return table.concat(names, ", ") .. (#rows > most and (" and " .. #rows - most .. " more") or ""), rows
end

-- With the window open the game says what every recipe gives now: is it better to sell the materials you'd use and buy for another?
local function SellInstead()
  local list = LS.CraftOptions and LS.CraftOptions()
  local free, other
  for _, o in ipairs(list or {}) do
    if (o.diff == "optimal" or o.diff == "medium") and o.mats and #o.mats > 0 then
      local back = o.out and LS.SellPrice(o.out) or 0
      if (o.can or 0) >= 1 then
        local sell, ids = 0, {}
        for _, m in ipairs(o.mats) do
          local each = not LS.IsVendorItem(m.id) and Tradable(m.id) and LS.AuctionPrice(m.id)
          if each then sell = sell + each * CUT * m.per; ids[#ids + 1] = m end
        end
        local per = (sell - back) / o.gain
        if not free or per < free.per then free = { o = o, per = per, ids = ids } end
      end
      if o.cost then
        local per = (o.cost - back) / o.gain
        if not other or per < other.per then other = { o = o, per = per } end
      end
    end
  end
  if free and other and other.o.id ~= free.o.id and #free.ids > 0 and free.per > max(other.per, 0) * WORTH and free.per - other.per >= CLEAR then return free, other end
end

local function Stuck(c, key, skill)                                  -- at a cap its level doesn't let it pass, or finished
  if skill >= LS.PROFS[key].total then return true end
  local limit, _, t = Limit(c, key, skill)
  return skill >= limit, t
end

LS.CharProfs, LS.CharStuck = Profs, Stuck

local function Work()
  LS.SaveBags()
  local me, out = LS.CharDB(), {}
  me.level = UnitLevel and UnitLevel("player") or me.level or 1
  local mine, bag = Profs(me), me.mats
  local open = LS.OpenWindowFrame() and LS.ProfKey(LS.ProfInfo())
  local free, moving = 0, false
  local function add(m) out[#out + 1] = m return m end

  -- 1. my own professions
  local cheapest
  local mains = 0
  for key, skill in pairs(mine) do
    local P = LS.PROFS[key]
    if MAIN[key] then mains = mains + 1 end
    if not P.gather and skill < P.total then
      local stuck, gate = Stuck(me, key, skill)
      local _, ranks = Limit(me, key, skill)
      local follow = key == LS.prof and 4 or 0
      if stuck then
        add({ kind = "level", prof = key, rank = 10, title = P.name .. " waits for level " .. gate.minLevel,
              why = "No more points at " .. gate.capSkill .. " until you learn " .. gate.rank .. ", and you are level " .. me.level .. "." })
      else
        moving = true
        if ranks[1] and skill >= ranks[1].capSkill then
          add({ kind = "train", prof = key, rank = 100 + follow, trainer = true, title = "Train " .. ranks[1].rank .. " " .. P.name,
                why = "No recipe gives points at " .. skill .. " until you do." })
        end
        local r = LS.Reach(me, key, bag, skill)
        local first = r.crafts[1]
        local a, b
        if key == open then a, b = SellInstead() end
        if a then
          add({ kind = "swap", prof = key, rank = 95 + follow, spell = b.o.id, title = "Sell your " .. LS.ItemName(a.ids[1].id) .. ", make " .. b.o.name .. " instead",
                why = "Your materials sell for about " .. T.Money(a.per) .. " a point. " .. b.o.name .. " costs about " .. T.Money(max(b.per, 0)) .. " a point to buy for." })
        end
        if r.points >= 1 and first and next(r.used) then
          local worth = 0
          for id, n in pairs(r.used) do worth = worth + (SellFor(id) or 0) * n end
          local buy = next(r.buy) and List(r.buy, 1)
          add({ kind = first.learn and "learn" or "craft", prof = key, rank = (a and 50 or 80) + follow + min(r.points, 30) / 5, gain = r.points, spell = first.spell, step = first.step,
                title = (first.learn and "Learn " .. first.name .. ", then make " .. first.n or "Make " .. first.n .. " " .. first.name),
                why = "You have the materials: " .. P.name .. " " .. r.from .. " to " .. r.to .. "."
                  .. (buy and " Only " .. buy .. " from a vendor is missing." or "") .. (r.ranks[1] and " Train " .. r.ranks[1] .. " on the way." or "") })
        elseif key == open then                                      -- nothing for the route: does another recipe you know use what you have?
          local np = LS.NextPoint()
          local o = np and np.best and np.best.free and np.best.o
          if o and (o.can or 0) >= 1 then
            local n = max(1, floor(o.can * (o.gain or 0.6)))
            add({ kind = "craft", prof = key, rank = (a and 50 or 78) + follow, gain = n, spell = o.id, pick = o.id, title = "Make " .. o.can .. " " .. o.name,
                  why = "Not on the route, but you have the materials and it still gives points." })
          end
        end
        local keep = LS.prof
        LS.SetProfession(key)
        local top = LS.NextBracket(skill)
        local ok, _, _, sum = pcall(LS.ShopList, key, skill, top)
        LS.SetProfession(keep)
        if ok and sum and sum.unpriced == 0 and sum.cost > 0 then
          local per = sum.cost / (top - skill)
          if not cheapest or per < cheapest.per then cheapest = { per = per, key = key, skill = skill, top = top, cost = sum.cost } end
          free = free + 1
        end
      end
    end
  end
  local crafting = false
  for _, m in ipairs(out) do if m.kind == "craft" or m.kind == "learn" or m.kind == "swap" then crafting = true end end
  if cheapest then
    local name = LS.PROFS[cheapest.key].name
    add({ kind = "buy", prof = cheapest.key, rank = crafting and 45 or 65, shop = true, gain = cheapest.top - cheapest.skill,
          title = "Buy for " .. name .. " " .. cheapest.skill .. " to " .. cheapest.top,
          why = "About " .. T.Money(cheapest.cost) .. " in all, " .. T.Money(cheapest.per) .. " a point."
            .. (free > 1 and " The cheapest of your professions right now." or "") })
  end

  -- 2. what my own routes leave over, for the others
  local need, left = Needs(me, {}), {}
  for id, n in pairs(bag) do
    local spare = n - (need[id] or 0)
    if spare > 0 and not LS.KEEP_ITEMS[id] and not LS.IsVendorItem(id) and Tradable(id) then left[id] = spare end
  end
  local alts, sends = {}, {}
  for _, c in ipairs(LS.Alts()) do if not c.noAlt then alts[#alts + 1] = c end end
  for _, c in ipairs(alts) do
    local own = c.mats or {}
    local both = {}
    for id, n in pairs(own) do both[id] = n end
    for id, n in pairs(left) do both[id] = (both[id] or 0) + n end
    local best
    for key, skill in pairs(Profs(c)) do
      if not LS.PROFS[key].gather and not Stuck(c, key, skill) then
        local alone, with = LS.Reach(c, key, own, skill), LS.Reach(c, key, both, skill)
        if alone.points >= FEW and (not best or alone.points > best.points) then best = alone end
        if with.points - alone.points >= FEW then sends[#sends + 1] = { c = c, r = with, own = own, more = with.points - alone.points } end
      end
    end
    if best then
      add({ kind = "switch", prof = best.key, alt = c, rank = (moving and 55 or 88) + min(best.points, 30) / 5, gain = best.points,
            title = "Switch to " .. LS.AltName(c), why = "It has the materials for " .. LS.PROFS[best.key].name .. " " .. best.from .. " to " .. best.to .. "." })
    end
  end
  table.sort(sends, function(a, b) if a.more ~= b.more then return a.more > b.more end return a.c.name .. a.r.key < b.c.name .. b.r.key end)
  local got = {}
  for _, s in ipairs(sends) do
    local ids, fits = {}, not got[s.c]
    for id, n in pairs(s.r.used) do
      local want = n - (s.own[id] or 0)
      if want > 0 then ids[id] = want; if want > (left[id] or 0) then fits = false end end        -- already promised to another
    end
    if fits and next(ids) then
      got[s.c] = true
      for id, n in pairs(ids) do left[id] = left[id] - n end
      add({ kind = "send", prof = s.r.key, alt = s.c, rank = 60 + min(s.more, 30) / 5, gain = s.more, title = "Send " .. List(ids, 1) .. " to " .. s.c.name,
            why = "You don't need them. With them " .. s.c.name .. "'s " .. LS.PROFS[s.r.key].name .. " goes from " .. s.r.from .. " to " .. s.r.to .. "." })
    end
  end

  -- 3. nothing to do here: which other character has something to level?
  if not moving then
    local best
    for _, c in ipairs(alts) do
      for key, skill in pairs(Profs(c)) do
        if not LS.PROFS[key].gather and not Stuck(c, key, skill) and (not best or skill > best.skill) then best = { c = c, key = key, skill = skill } end
      end
    end
    local said = false
    for _, m in ipairs(out) do if m.kind == "switch" then said = true end end
    if best and not said then
      add({ kind = "switch", prof = best.key, alt = best.c, rank = 70, title = "Switch to " .. LS.AltName(best.c),
            why = "Nothing here can go up right now. " .. best.c.name .. "'s " .. LS.PROFS[best.key].name .. " is at " .. best.skill .. "." })
    end
  end

  -- 4. a profession nobody has started, for materials nobody needs
  local start
  local function try(c, full)
    for key, P in pairs(LS.PROFS) do
      if not P.gather and not Profs(c)[key] and not (MAIN[key] and full) then
        local r = LS.Reach({ level = c.level, p = {} }, key, left, 1)
        if r.points >= 15 and next(r.used) and (not start or r.points > start.r.points) then start = { c = c, r = r } end
      end
    end
  end
  if me.profs then try(me, mains >= 2) end
  if not start then
    for _, c in ipairs(alts) do
      if c.profs then
        local n = 0
        for key in pairs(c.profs) do if MAIN[key] then n = n + 1 end end
        try(c, n >= 2)
      end
    end
  end
  if start then
    local P, mineToo = LS.PROFS[start.r.key], start.c == me
    for id, n in pairs(start.r.used) do left[id] = (left[id] or 0) - n end
    add({ kind = "start", prof = start.r.key, alt = not mineToo and start.c or nil, rank = (moving and 52 or 75), gain = start.r.points,
          title = mineToo and "Learn " .. P.name or "Learn " .. P.name .. " on " .. start.c.name,
          why = "Your spare " .. List(start.r.used, 1):gsub("^%S+ ", "") .. " is enough to reach " .. start.r.to .. "." })
  end

  -- 5. sell what no character needs
  for _, c in ipairs(alts) do
    for id, n in pairs(Needs(c, {})) do if left[id] then left[id] = left[id] - max(0, n - ((c.mats or {})[id] or 0)) end end
  end
  local sell, sum = {}, 0
  for id, n in pairs(left) do
    local each, auction = SellFor(id)
    if n > 0 and each and auction then sell[id] = n; sum = sum + each * n end
  end
  if sum >= 100 then
    add({ kind = "sell", rank = moving and 48 or 72, gold = sum, title = "Sell " .. List(sell, 1),
          why = (#alts > 0 and "None of your characters need them" or "None of your professions need them") .. ". About " .. T.Money(sum) .. " at auction, after its cut." })
  end

  table.sort(out, function(a, b)
    if a.rank ~= b.rank then return a.rank > b.rank end
    return a.title < b.title
  end)
  return out
end

local cache = {}
function LS.Moves(force)
  local now = GetTime()
  if force or not cache.list or now - cache.at > 10 then cache.list, cache.at = Work(), now end
  return cache.list
end

-- One line on the craft card, when the best thing to do isn't the card's own profession.
-- Selling what the shopping list just had you buy ("swap") stays on the Best move page: on the card it reads as a mistake.
function LS.MoveNote(st)
  local ok, list = pcall(LS.Moves)
  if not ok then LS.lastError = list return nil end
  local m = list[1]
  if not m or m.kind == "level" or m.kind == "buy" or m.kind == "swap" or (m.prof == st.key and m.kind ~= "send" and m.kind ~= "switch") then return nil end
  return m.title .. ". " .. m.why
end

-- The craft card keeps to the plan you shop for. Only when you turn "Let the craft card follow this advice" on does it leave the guide's
-- recipe by itself, and then only for a sure point from materials your route has no use for (Plan.lua), not when those would sell for
-- more than the guide's recipe costs.
local SmartPick = LS.SmartPick
function LS.NeedsOf(c, only) return Needs(c, {}, only) end
function LS.SmartPick(idx, guide, name, skill)
  local rid, why = SmartPick(idx, guide, name, skill)
  if rid and LS.OpenWindowFrame() then
    local mine, theirs
    for _, o in ipairs(LS.CraftOptions() or {}) do if o.id == rid then mine = o elseif o.id == guide then theirs = o end end
    if mine and not LS.Spare(mine) then return nil end
    if mine and theirs and mine.cost and theirs.cost then              -- after what a vendor pays for the result
      local function back(o) return o.out and LS.SellPrice(o.out) or 0 end
      if (mine.cost * CUT - back(mine)) / mine.gain > max((theirs.cost - back(theirs)) / theirs.gain, 0) * WORTH then return nil end
    end
  end
  return rid, why
end

-- The window ----------------------------------------------------------------------------------------------------------------------
local SW, HEAD, ROWH, ROWS = 640, 62, 46, 6
local F = T.Box(UIParent, "LevelSmithMovesFrame")
LS.movesFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithMovesFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Best move")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.sub:SetText("From your materials, skills, prices and characters")
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.rule = T.Hairline(F); F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

local WORD = { craft = "Craft", learn = "Learn", train = "Train", swap = "Sell and switch", sell = "Sell", send = "Send", switch = "Switch character",
               buy = "Buy", start = "New profession", level = "Wait" }
local function Tint(m)
  local k = m.kind
  return (k == "craft" or k == "buy") and C.good or (k == "sell" or k == "swap" or k == "train" or k == "learn") and C.gold or k == "level" and C.faint or C.info
end
local function Gain(m)
  if m.gold then return T.Money(m.gold) end
  return m.gain and T.Paint(C.good, m.gain == 1 and "+1 point" or "+" .. m.gain .. " points") or ""
end
local function Icon(m)
  if m.prof then return LS.PROFS[m.prof].icon end
  return "Interface\\Icons\\INV_Misc_Coin_02"
end

-- What a click does; nil when it's something only the player can do
local function Action(m)
  if m.kind == "train" then return "Go there" end
  if m.kind == "learn" then return "Show it" end
  if m.kind == "craft" or m.kind == "swap" then return "Show it" end
  if m.kind == "buy" then return "Shopping list" end
  if m.kind == "start" and not m.alt then return "Open the guide" end
end
local function Do(m)
  local ok, other = LS.Choose(m.prof)
  if not ok then F.note:SetText(T.Paint(C.warn, "Close your " .. other .. " window to see the " .. LS.PROFS[m.prof].name .. " guide.")) return end
  if m.kind == "train" then if not LS.navTarget then LS.GoTrainer() end
  elseif m.shop then LS.OpenPage("shop") return
  elseif (m.kind == "swap" or m.pick) and LS.OpenWindowFrame() then LS.PickOption(m.spell) end
  F:Hide()
end

local B = CreateFrame("Frame", nil, F)
F.best = B
B:SetWidth(SW - 24)
B.bg = B:CreateTexture(nil, "BACKGROUND"); B.bg:SetAllPoints(); B.bg:SetColorTexture(1, 1, 1, 0.05)
B.bar = B:CreateTexture(nil, "ARTWORK"); B.bar:SetPoint("TOPLEFT"); B.bar:SetPoint("BOTTOMLEFT"); B.bar:SetWidth(3)
B.head = T.Text(B, 12, C.head); B.head:SetPoint("TOPLEFT", B, "TOPLEFT", 14, -10); B.head:SetWidth(200)
B.gain = T.Text(B, 12, C.gold); B.gain:SetJustifyH("RIGHT"); B.gain:SetPoint("TOPRIGHT", B, "TOPRIGHT", -12, -9); B.gain:SetWidth(160)
B.icon = T.Icon(B, 34); B.icon:SetPoint("TOPLEFT", B, "TOPLEFT", 14, -30)
B.name = T.Text(B, 14, C.text); B.why = T.Text(B, 11, C.dim)
B.use = T.Button(B, 150, 22, "", "primary")
T.OnClick(B.use, function() if B.move then Do(B.move) elseif B.page then LS.OpenPage(B.page) end end)
T.OnAccent(function() B.use:Restyle() end)

F.label = T.Text(F, 12, C.head)
F.rows = {}
for i = 1, ROWS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 8, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -7); r.name:SetWidth(SW - 160)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -25); r.info:SetWidth(SW - 80)
  r.gain = T.Text(r, 11, C.gold); r.gain:SetWordWrap(false); r.gain:SetJustifyH("RIGHT"); r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -7); r.gain:SetWidth(90)
  r:SetScript("OnEnter", function(self)
    self.hl:Show()
    local a = self.move and Action(self.move)
    T.ShowTip(self, "ANCHOR_RIGHT", self.move and self.move.title or "", self.move and self.move.why, a and "Click: " .. a or nil)
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self) if self.move and Action(self.move) then T.Click(); Do(self.move) end end)
  r:Hide()
  F.rows[i] = r
end
F.note = T.Text(F, 10, C.faint)

-- Nothing stands out: what to do instead, by where this character is. Icon, heading, title, why, button, the page it opens
local function Quiet()
  local st = LS.state
  if st and st.unlearned and not LS.CharDB().active then st = nil end   -- shown by default, not chosen on this character
  if not st then
    return nil, "Nothing to go on yet", "Choose a profession to start", "Learn one, or gather some materials, and the best thing to do shows here.", "Choose a profession", "picker"
  elseif st.complete then
    return st.icon, "Done", LS.PROFNAME .. " is at " .. LS.TOTAL, "Choose the next profession to level, or make gear with this one.", "Choose a profession", "picker"
  end
  return st.icon, "On track", "Follow your guide", "Nothing in your bags or on your other characters beats it right now.", "Open the guide", "guide"
end

function LS.MovesUpdate()
  if not F:IsShown() then return end
  local list = LS.Moves(true)
  local y = HEAD + 10
  local m = list[1]
  B.move = m
  local col = m and Tint(m) or C.faint
  B.bar:SetColorTexture(col[1], col[2], col[3], 1)
  local qIcon, qHead, qTitle, qWhy, qAct, qPage
  if not m then qIcon, qHead, qTitle, qWhy, qAct, qPage = Quiet() end
  B.page = qPage
  B.head:SetText(m and WORD[m.kind] or qHead)
  B.gain:SetText(m and Gain(m) or "")
  B.icon:SetIcon(m and Icon(m) or qIcon or "Interface\\Icons\\INV_Misc_Book_09")
  B.name:SetText(m and m.title or qTitle)
  B.why:SetText(m and m.why or qWhy)
  local h = 30 + T.Place(B.name, B, 58, 30, SW - 100)
  h = h + 4 + T.Place(B.why, B, 58, h + 4, SW - 100)
  local act = qAct
  if m then act = Action(m) end
  B.use:SetShown(act ~= nil)
  if act then
    B.use:SetLabel(act)
    B.use:ClearAllPoints(); B.use:SetPoint("TOPLEFT", B, "TOPLEFT", 58, -(h + 10))
    h = h + 32
  end
  h = max(h, 64) + 12
  B:ClearAllPoints(); B:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); B:SetHeight(h)
  y = y + h + 14
  F.label:SetText(#list > 1 and "Also worth doing" or "")
  y = y + T.Place(F.label, F, 16, y) + (#list > 1 and 4 or 0)
  for i, r in ipairs(F.rows) do
    local e = list[i + 1]
    r:SetShown(e ~= nil); r.move = e
    if e then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
      r.icon:SetIcon(Icon(e)); r.name:SetText(e.title); r.info:SetText(e.why); r.gain:SetText(Gain(e))
      y = y + ROWH
    end
  end
  y = y + 10
  F.note:SetText((LS.PriceSource() and "" or "Check prices at an auction house, and it can also compare buying and selling. ")
    .. (#LS.Alts() > 0 and "Your other characters count as you last left them." or ""))
  y = y + T.Place(F.note, F, 16, y, SW - 32)
  F:SetHeight(y + 16)
end
function LS.ToggleMoves(open)
  if F:IsShown() then if not open then F:Hide() end return end
  F:Show(); LS.MovesUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("movefade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)
LS.RegisterCallback(function() LS.MovesUpdate() end)

-- Bags, skills and level change what's best; the last look at a character is kept when it logs out.
do
  local ev = CreateFrame("Frame")
  local queued
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_LOGOUT" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    cache.list = nil
    if e == "PLAYER_LOGOUT" then pcall(LS.SaveBags) return end
    if queued then return end
    queued = true
    C_Timer.After(2, function() queued = nil; pcall(LS.SaveBags); if F:IsShown() then LS.Refresh() end end)
  end)
end
