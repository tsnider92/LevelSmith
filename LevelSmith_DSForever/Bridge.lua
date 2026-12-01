-- LevelSmith: DS Forever / Bridge.lua
-- Sends LevelSmith's guide to the DS Forever app as one small document, {"type":"lsguide"}, through DS Forever's own export
-- channel (WowCompanion's WC.send / WC.push). The app draws it as the guide card at the top of its Professions room.
--
-- A SEPARATE ADD-ON: it changes nothing in LevelSmith or in DS Forever's add-ons. It reads LevelSmith's public API
-- (LevelSmithAPI, LevelSmith 0.9.2 and later) and writes through the core's sink. ## OptionalDeps loads both first when they are
-- installed; without DS Forever (a PC) it does nothing and shows no "missing dependency" in the AddOns list.
--
-- SAFETY (DS Forever's rule, Safety.lua): every value sent is a plain Lua value checked with WC.isPlain, and nothing is ever
-- concatenated here; WC.encode guards the document again. A value that is not plain is left out, never sent as text.
--
-- WHAT IT SENDS, only when it changed (the encoded document is the dedupe key):
--   {"type":"lsguide","v":"lsds1","who":"Name-Realm","p":{
--      "prof","key","skill","total","done","n","of",
--      "step":{"name","rid","n","from","to","diff","learned","get","gold"},
--      "mats":[{"id","name","need","have"}, ...]   (at most 6),
--      "train":{"rank","st","at","cap","lvl","level","how","who","zone"}}}
-- and the same document again every 15 s with no flush of its own (the app keeps it in memory only; the next flush carries it).

local WC = _G.WowCompanion
local API = _G.LevelSmithAPI
if type(WC) ~= "table" or type(WC.send) ~= "function" or type(WC.encode) ~= "function" or type(WC.isPlain) ~= "function" then return end
if type(API) ~= "table" or type(API.RegisterCallback) ~= "function" then
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff9fb4ffLevelSmith: DS Forever|r needs LevelSmith 0.9.2 or later.") end
  return
end

local V = "lsds1"
local MAX_MATS = 6
local RESEND = 15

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

-- LevelSmith's state -> the document (nil when there is nothing to say)
local function Doc(st)
  if type(st) ~= "table" then return nil end
  local p = { prof = PS(st.prof), key = PS(st.key), skill = PN(st.skill), total = PN(st.total),
              done = st.complete and true or false, n = PN(st.stepNo), of = PN(st.stepTotal) }
  if not p.prof then return nil end
  local s = st.step
  if type(s) == "table" and not st.complete then
    p.step = { name = PS(s.name), rid = PN(s.spell), n = PN(s.craftsLeft), from = PN(s.from), to = PN(s.to),
               diff = PS(s.difficulty), learned = s.learned ~= false, get = PS(s.formula), gold = PN(s.gold) }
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
  if not quiet and type(WC.push) == "function" then pcall(WC.push) end
  return true
end

API.RegisterCallback(function(st) Send(st, false) end)

if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(RESEND, function()
    local st = type(API.GetState) == "function" and API.GetState() or nil
    if st then Send(st, true) end
  end)
end

-- for the tests and /dump: the document as it would be sent now
LevelSmithDS = { Doc = Doc, Send = Send, version = V }
