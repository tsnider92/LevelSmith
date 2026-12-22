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
--      "train":{"rank","st","at","cap","lvl","level","how","who","zone"}}}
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
  end
  local t = st.training
  if type(t) == "table" then
    local tr = type(t.trainer) == "table" and t.trainer or {}
    p.train = { rank = PS(t.rank), st = PS(t.status), at = PN(t.minSkill), cap = PN(t.capSkill), lvl = PN(t.minLevel),
                level = PN(t.level), how = PS(t.how), who = PS(tr.name), zone = PS(tr.zone) }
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
  end)
end

-- for the tests and /dump: the document as it would be sent now
LevelSmithDS = { Doc = Doc, Send = Send, version = V, StepAside = StepAside, ps = ps }
