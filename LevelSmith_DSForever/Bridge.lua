-- LevelSmith: DS Forever / Bridge.lua
-- Sends LevelSmith's guide to the DS Forever app as one small document, {"type":"lsguide"}, through DS Forever's own export
-- channel (WowCompanion's WC.send / WC.push). The app draws it as the guide card at the top of its Professions room.
--
-- A SEPARATE ADD-ON: it changes nothing in LevelSmith or in DS Forever's add-ons. It reads LevelSmith's public API
-- (LevelSmithAPI, LevelSmith 0.9.2 and later) and writes through the core's sink. ## OptionalDeps loads both first when they are
-- installed; without DS Forever (a PC) it does nothing and shows no "missing dependency" in the AddOns list.
--
-- SAFETY (DS Forever's rule, Safety.lua): every value sent is a plain Lua value checked with WC.isPlain, and nothing is ever
-- concatenated here except LevelSmith's own words (CapLine); WC.encode guards the document again. A value that is not plain is left out, never sent as text.
--
-- WHAT IT SENDS, only when it changed (the encoded document is the dedupe key):
--   {"type":"lsguide","v":"lsds1","who":"Name-Realm","p":{
--      "prof","key","skill","total","done","n","of",
--      "step":{"name","rid","n","from","to","diff","learned","get","gold","grey","alt"},
--      "mats":[{"id","name","need","have"}, ...]   (at most 6),
--      "train":{"rank","st","at","cap","lvl","level","how","who","zone","more","pos":{"c","wx","wy","m","x","y"}},
--      "opts":[{"k","id","name","tag","diff","can","cur","guide"}, ...], "adv"}}   (k: its key is "opt:k")
--   {"type":"lsshop","v":"lsds1","who","p":{"prof","scope","until","cost","unp","more","rows":[{"id","name","n","vendor","cost"}]}}
--     only while the app has the shopping list open ("off":true when it closes)
-- "prof" is the profession's name as the game says it (the room matches its page by that name, in any client language). At a rank's
-- skill cap the step goes out as "grey" with the training as its "alt", and no "n": crafting gives no points until the rank is trained.
-- A gathering profession sends nothing: the room only words crafting steps, and would say "Craft" to a vein.
-- And the same document again every 30 s with no flush of its own (the app keeps it in memory only; the next flush carries it).

local WC = _G.WowCompanion
local API = _G.LevelSmithAPI
if type(WC) ~= "table" or type(WC.send) ~= "function" or type(WC.encode) ~= "function" or type(WC.isPlain) ~= "function" then return end
if type(API) ~= "table" or type(API.RegisterCallback) ~= "function" then
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff9fb4ffLevelSmith: DS Forever|r needs LevelSmith 0.9.2 or later.") end
  return
end

local V = "lsds1"
local MAX_MATS = 6
local MAX_OPTS = 6            -- the guide's own recipe and up to five others
local MAX_SHOP = 40
local RESEND = 30

-- a plain number, string or boolean, else nil (an empty string is nil too)
local function P(v)
  local t = type(v)
  if t ~= "number" and t ~= "string" and t ~= "boolean" then return nil end
  if not WC.isPlain(v) then return nil end
  if t == "string" and v == "" then return nil end
  return v
end
local function PN(v) v = P(v); if type(v) == "number" then return v end end
local function PS(v) v = P(v); if type(v) == "string" then return v end end

local function Who()
  if type(WC.charKey) ~= "function" then return nil end
  local ok, k = pcall(WC.charKey)
  if ok then return PS(k) end
end

-- the profession's name in the game's own language (nil when the game doesn't list it)
local function GameName(line)
  if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" or not PN(line) then return nil end
  local list = { pcall(GetProfessions) }
  for i = 2, 8 do
    if list[1] and list[i] then
      local t = { pcall(GetProfessionInfo, list[i]) }        -- ok, name, icon, skill, cap, abilities, offset, skill line
      if t[1] and PN(t[8]) == line then return PS(t[2]) end
    end
  end
end

-- at a rank's skill cap: what to do before crafting (short: the card has one line for it)
local function CapLine(t)
  local rank = type(t) == "table" and PS(t.rank)
  if not rank then return nil end
  local lvl = t.status == "level" and PN(t.minLevel)
  return "At the skill cap: train " .. rank .. " first" .. (lvl and (" (level " .. lvl .. ")") or "")
end

-- a trainer's spot for the app's map: the zone map's 0..1, and world yards on its continent (nil when the game can't say)
local function Spot(tr)
  local m, x, y = PN(tr.map), PN(tr.x), PN(tr.y)
  if not (m and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, cont, v = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x / 100, y / 100))
  if not ok or type(v) ~= "table" or not PN(cont) then return nil end
  local okXY, wx, wy = pcall(function() return v.x, v.y end)
  if not okXY or not PN(wx) or not PN(wy) then return nil end
  return { c = cont, wx = wx, wy = wy, m = m, x = x / 100, y = y / 100 }
end

-- the recipes the step can be done with: the guide's own first, then LevelSmith's others that give points. Each goes out with the
-- number of its key and KEEPS it while the list changes around it: the app shows a list a moment older than ours, so a number that
-- moved would pick another recipe. More keys than recipes shown, and the longest unseen is reused first; a press on a recipe that
-- left the list since is refused, never passed to the one that took its place.
local OPT_KEYS = 10
local optKeys, optSeen, optNow, optRound = {}, {}, {}, 0       -- key -> recipe; key -> the round it was last sent; recipe -> what a press picks
local function OptKey(id)
  local free
  for k = 1, OPT_KEYS do
    if optKeys[k] == id then optSeen[k] = optRound return k end
    if (optSeen[k] or 0) < optRound and (not free or (optSeen[k] or 0) < (optSeen[free] or 0)) then free = k end
  end
  optKeys[free], optSeen[free] = id, optRound
  return free
end
local function Options(s)
  local out, now = {}, {}
  optRound = optRound + 1
  local function Add(id, name, tag, diff, can, guide)
    id, name = PN(id), PS(name)
    if not id or not name or now[id] or #out >= MAX_OPTS then return end
    now[id] = guide and "guide" or id
    out[#out + 1] = { k = OptKey(id), id = id, name = name, tag = PS(tag), diff = PS(diff), can = PN(can), guide = guide or nil,
                      cur = (id == s.spell) or nil }
  end
  Add(s.guideSpell, s.guideName, nil, s.guideSpell == s.spell and s.difficulty or nil, s.guideSpell == s.spell and s.can or nil, true)
  local function Other(id, name, tag, diff, can) if id ~= s.guideSpell then Add(id, name, tag, diff, can) end end
  if s.spell ~= s.guideSpell then Other(s.spell, s.name, nil, s.difficulty, s.can) end
  for _, c in ipairs(type(s.options) == "table" and s.options or {}) do
    if type(c.o) == "table" and c.o.id ~= s.spell then Other(c.o.id, c.o.name, c.tag, c.o.diff, c.o.can) end
  end
  if #out < 2 then return nil, {} end
  return out, now
end

-- LevelSmith's state -> the document (nil when there is nothing to say)
local function Doc(st)
  if type(st) ~= "table" or st.gather then return nil end
  local p = { prof = GameName(st.line) or PS(st.prof), key = PS(st.key), skill = PN(st.skill), total = PN(st.total),
              done = st.complete and true or false, n = PN(st.stepNo), of = PN(st.stepTotal) }
  if not p.prof then return nil end
  local s = st.step
  if type(s) == "table" and not st.complete then
    p.step = { name = PS(s.name), rid = PN(s.spell), n = PN(s.craftsLeft), from = PN(s.from), to = PN(s.to),
               diff = PS(s.difficulty), learned = s.learned ~= false, get = PS(s.formula), gold = PN(s.gold),
               grey = s.grey and true or nil, alt = s.grey and PS(s.alt) or nil }
    local cap = st.capped and CapLine(st.training)
    if cap then p.step.grey, p.step.alt, p.step.n = true, cap, nil end
    local mats = {}
    for _, m in ipairs(type(s.mats) == "table" and s.mats or {}) do
      if #mats >= MAX_MATS then break end
      local need = PN(m.need)
      if need then mats[#mats + 1] = { id = PN(m.id), name = PS(m.name), need = need, have = PN(m.have) or 0 } end
    end
    p.mats = mats
    p.opts, optNow = Options(s)
    if type(API.AdviceOn) == "function" then p.adv = API.AdviceOn() and true or false end
  end
  local t = st.training
  if type(t) == "table" then
    local tr = type(t.trainer) == "table" and t.trainer or {}
    p.train = { rank = PS(t.rank), st = PS(t.status), at = PN(t.minSkill), cap = PN(t.capSkill), lvl = PN(t.minLevel),
                level = PN(t.level), how = PS(t.how), who = PS(tr.name), zone = PS(tr.zone),
                more = (PN(t.count) or 0) > 1 or nil, pos = Spot(tr) }
  end
  return { type = "lsguide", v = V, who = Who(), p = p }
end

local lastJson
-- quiet = no flush of its own (the periodic repeat)
local function Send(st, quiet)
  local ok, doc = pcall(Doc, st)
  if not ok or not doc then return false end
  local okE, json = pcall(WC.encode, doc)
  if not okE or type(json) ~= "string" then return false end
  if json == lastJson and not quiet then return false end
  lastJson = json
  pcall(WC.send, json)
  -- no flush of our own: each one is ~60 KB of log written (DS Forever's sink), and DS Forever already flushes often (the Professions
  -- room's own documents at every craft, the position stream while moving, the 15 s heartbeat); the card rides along with those
  return true
end

-- THE SHOPPING LIST, only while the app has it open: working it out goes over the whole route, so nothing of it runs otherwise.
local shop = { on = false, last = nil }
local function ShopDoc()
  local st = type(API.GetState) == "function" and API.GetState() or nil
  if type(st) ~= "table" or st.gather then return nil end
  local list, totals, scope = API.Shop()
  if type(list) ~= "table" or type(totals) ~= "table" then return nil end
  local rows, more = {}, 0
  for _, e in ipairs(list) do
    if #rows < MAX_SHOP then
      rows[#rows + 1] = { id = PN(e.id), name = PS(e.name), n = PN(e.missing), vendor = e.vendor and true or nil, cost = PN(e.cost) }
    else more = more + 1 end
  end
  return { type = "lsshop", v = V, who = Who(), p = { prof = GameName(st.line) or PS(st.prof), scope = PS(scope),
           ["until"] = PN(totals.untilSkill), cost = PN(totals.cost), unp = PN(totals.unpriced), more = more > 0 and more or nil, rows = rows } }
end
local function SendShop(quiet)
  if not shop.on then return end
  local ok, doc = pcall(ShopDoc)
  if not ok or not doc then return end
  local okE, json = pcall(WC.encode, doc)
  if not okE or type(json) ~= "string" or (json == shop.last and not quiet) then return end
  shop.last = json
  pcall(WC.send, json)
end
local function OpenShop(on)
  if type(API.Shop) ~= "function" then return false, "needs a newer LevelSmith" end
  shop.on, shop.last = on, nil
  if on then SendShop() return true end
  pcall(WC.send, WC.encode({ type = "lsshop", v = V, who = Who(), p = { off = true } }))
  return true
end
-- bags change in bursts (looting, buying): one look a second at most
if CreateFrame then
  local ev, waiting = CreateFrame("Frame"), false
  pcall(ev.RegisterEvent, ev, "BAG_UPDATE_DELAYED")
  ev:SetScript("OnEvent", function()
    if not shop.on or waiting or not (C_Timer and C_Timer.After) then return end
    waiting = true
    C_Timer.After(1, function() waiting = false; SendShop() end)
  end)
end

-- BUTTONS ON THE BOTTOM SCREEN. The Guide tab's presses arrive here through DS Forever's Professions add-on
-- (WC.professionKeys(owner, keys, fn), Professions.lua p32): each key gets a cell of its own, a press runs fn(key) and its answer goes
-- back to the app. None of them does anything in the game: they change what LevelSmith shows.
local KEYS = { "adv:1", "adv:0", "trainer", "shop:1", "shop:0", "scope:rank", "scope:all" }
for k = 1, OPT_KEYS do KEYS[#KEYS + 1] = "opt:" .. k end
local function Press(key)
  local n = tonumber(key:match("^opt:(%d+)$"))
  if n then
    local id = optKeys[n] and optNow[optKeys[n]]
    if not id or type(API.PickRecipe) ~= "function" then return false, "that recipe is gone" end
    API.PickRecipe(id ~= "guide" and id or nil)
    return true
  elseif key == "adv:1" or key == "adv:0" then
    if type(API.SetAdvice) ~= "function" then return false, "needs a newer LevelSmith" end
    API.SetAdvice(key == "adv:1")
    return true
  elseif key == "trainer" then
    if type(API.NextTrainer) ~= "function" then return false, "needs a newer LevelSmith" end
    API.NextTrainer()
    return true
  elseif key == "shop:1" or key == "shop:0" then
    return OpenShop(key == "shop:1")
  elseif key == "scope:rank" or key == "scope:all" then
    if type(API.SetShopScope) ~= "function" then return false, "needs a newer LevelSmith" end
    API.SetShopScope(key:sub(7))
    SendShop()
    return true
  end
  return false, "unknown key"
end
if type(WC.professionKeys) == "function" and type(API.PickRecipe) == "function" then pcall(WC.professionKeys, "LevelSmith", KEYS, Press) end

-- POLESTAR STEPS ASIDE WHILE A PROFESSION IS OPEN (LevelSmith API 3). DS Forever's hub already hides Polestar on the top screen with
-- its Polestar switch (WC.hub.psSet: alpha 0 and no touches, Polestar's own code and settings untouched). While a guided profession
-- window is open, this asks the hub to hide it, and LevelSmith's panel takes the place where Polestar's guide window sits. When the
-- window closes, the switch goes back to exactly what it was. DS Forever's own hook for this (WC.guideStepAside) is used where it
-- has one: it never touches the player's Polestar switch. Without Polestar (or an older LevelSmith) nothing here happens.
local ps = { on = false, was = nil }
local function PolestarGuide()
  local g = _G.PolestarGuideFrame
  if type(g) == "table" and type(g.GetLeft) == "function" then return g end
end
local function StepAside(open)
  if type(API.SetDockTarget) ~= "function" then return end
  local hub = type(WC.hub) == "table" and WC.hub or nil
  local guide = PolestarGuide()
  local db = _G.LevelSmithDB
  -- LevelSmith's panel switched off, or floating where the player put it: Polestar stays
  if open and type(db) == "table" and (db.hidden or db.mode == "float") then open = false end
  if open and not ps.on and guide then
    ps.on = true
    if type(WC.guideStepAside) == "function" then
      ps.asked = true
      pcall(WC.guideStepAside, "LevelSmith", true)
    elseif hub and type(hub.psSet) == "function" and type(hub.ps) == "table" then
      ps.was = hub.ps.hidden and true or false
      pcall(hub.psSet, true)
    end
    API.SetDockTarget(guide)
  elseif (not open) and ps.on then
    ps.on = false
    API.SetDockTarget(nil)
    if ps.asked then
      ps.asked = nil
      pcall(WC.guideStepAside, "LevelSmith", false)
    elseif hub and type(hub.psSet) == "function" and ps.was ~= nil then pcall(hub.psSet, ps.was) end
    ps.was = nil
  end
end

API.RegisterCallback(function(st)
  if type(API.WindowOpen) == "function" then pcall(StepAside, API.WindowOpen() and true or false) end
  Send(st, false)
  SendShop()
end)

-- A RECIPE PICKED IN LEVELSMITH IS PICKED ON THE BOTTOM SCREEN TOO (LevelSmith API 4). On the Thor the recipe the player crafts is the
-- one chosen in DS Forever's Professions room (its Create acts on that), so a click on LevelSmith's card or route sends
-- {"type":"lspick","rid":<recipe>,"n":<count>}: the room shows that recipe, chosen. A press, sent at once (one flush), never kept.
local picks = 0
if type(API.RegisterPick) == "function" then
  API.RegisterPick(function(id, name)
    local rid = PN(id)
    if not rid then return end
    picks = picks + 1
    -- the craft card's recipe carries how many the step still needs: the room's count box starts there
    local st = type(API.GetState) == "function" and API.GetState() or nil
    local need = (type(st) == "table" and type(st.step) == "table" and st.step.spell == rid) and PN(st.step.craftsLeft) or nil
    local ok, json = pcall(WC.encode, { type = "lspick", v = V, rid = rid, name = PS(name), n = picks, need = need, who = Who() })
    if ok and type(json) == "string" then
      pcall(WC.send, json)
      if type(WC.push) == "function" then pcall(WC.push) end
    end
  end)
end

-- DS Forever keeps the guide on screen (its tracker, Home) while you gather, shop and train with no profession window open
-- (LevelSmith API 5)
if type(API.Watch) == "function" then API.Watch(true) end

if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(RESEND, function()
    local st = type(API.GetState) == "function" and API.GetState() or nil
    if st then Send(st, true) end
    SendShop(true)
  end)
end

-- for the tests and /dump: the document as it would be sent now
LevelSmithDS = { Doc = Doc, Send = Send, version = V, StepAside = StepAside, ps = ps, Press = Press }
