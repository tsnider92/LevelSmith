-- LevelSmith's text in the game's language (desktop edition only; DS LevelSmith doesn't load this file or Locales/).
-- The guide and its windows write English. Here every text is translated on its way to the screen: texts made with T.Text, our own
-- tooltips and the lines we add to the game's. So no other file has to know about languages, and a text without a translation simply
-- stays English. Settings can switch it off.
--   Locales/<language>.lua   the texts: ["{#1} crafts left"] = "noch {1}x herstellen". {1} stands for anything, {#1} for a number.
--                            A name in [square brackets] in a translation is replaced by the game's own name for it.
--   Locales/Names.lua        the game's own names of items, recipes and zones, made by tools/build_names.py from the game's data.
-- A text is looked up whole, then in pieces: lines, parts set apart by dots or wide gaps, sentences, and stretches of one colour.
local _, LS = ...
local T = LS.T
local L = { missed = {} }
LS.L10N = L

local SAME = { esMX = "esES" }
local code = GetLocale and GetLocale() or "enUS"
code = SAME[code] or code
local text = LS.LOCALES and LS.LOCALES[code]
LS.LOCALES = nil                                              -- the other languages aren't needed any more
L.code = text and code or nil
L.language = text and text["@language"] or nil

local names = {}                                              -- English name -> the game's name in this language
do
  local col = ({ deDE = 1, frFR = 2, esES = 3, ptBR = 4, ruRU = 5, koKR = 6, zhCN = 7, zhTW = 8 })[code]   -- as in LANGS, tools/build_names.py
  if text and col and LS.NAMES then
    local want = "^([^|]*)" .. ("|[^|]*"):rep(col - 1) .. "|([^|]*)"
    for line in LS.NAMES:gmatch("[^\n]+") do
      local en, v = line:match(want)
      if v and v ~= "" then names[en] = v end
    end
  end
  LS.NAMES = nil
end

-- exact texts, and patterns by their first two letters ("" = starts with a placeholder)
local exact, patterns = {}, {}
local function Named(v) return (v:gsub("%[(.-)%]", function(n) return names[n] or n end)) end
for k, v in pairs(text or {}) do
  v = Named(v)
  if not k:find("{#?%d}") then
    exact[k] = v
    if k:sub(-1) == ":" then exact[k:sub(1, -2)] = exact[k:sub(1, -2)] or v:gsub("%s*:$", ""):gsub("：$", "") end   -- "Prices:" with something after it
  else
    local order, plain = {}, 0
    local p = k:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("{(#?)(%d)}", function(num, n)
      order[#order + 1] = tonumber(n)
      return num ~= "" and "([%d,%.]+)" or "(.-)"
    end)
    for _ in k:gsub("{#?%d}", ""):gmatch(".") do plain = plain + 1 end
    local first = k:sub(1, 2):find("{") and "" or k:sub(1, 2)
    patterns[first] = patterns[first] or {}
    table.insert(patterns[first], { p = "^" .. p .. "$", to = v, order = order, plain = plain, key = k })
  end
end
local open = patterns[""] or {}                               -- these can fit any text, so every list has them; the most particular one first
patterns[""] = nil
local function Sort(list)
  table.sort(list, function(a, b) if a.plain ~= b.plain then return a.plain > b.plain end return a.key < b.key end)
end
for _, list in pairs(patterns) do
  for _, e in ipairs(open) do list[#list + 1] = e end
  Sort(list)
end
Sort(open)

local Tr
-- a piece of a text that can stand alone: not cut through a sentence, a wider gap or a bracket
local function Piece(g)
  if g:find("[%.%?!:] ") or g:find("   ", 1, true) or g:find(" · ", 1, true) or g:find("\n", 1, true) then return false end
  local deep = 0
  for c in g:gmatch("[%(%)]") do
    deep = deep + (c == "(" and 1 or -1)
    if deep < 0 then return false end
  end
  return deep == 0
end
local function Match(s)
  for _, e in ipairs(patterns[s:sub(1, 2)] or open) do
    local got = { s:match(e.p) }
    if got[1] then
      local ok = true
      for _, g in ipairs(got) do if not Piece(g) then ok = false end end
      if ok then
        local by = {}
        for i, n in ipairs(e.order) do by[n] = Tr(got[i], true) end
        return (e.to:gsub("{(%d)}", function(n) return by[tonumber(n)] or "" end))
      end
    end
  end
end
local function Whole(s)
  local out = exact[s] or names[s]
  if out then return out end
  local word, stop = s:match("^(.-)([%.:%)]+)$")              -- a name at the end of a sentence
  out = word and (exact[word] or names[word])
  if out then return out .. stop end
  out = Match(s)
  if out or not s:find("[^%.]%.$") then return out end
  out = Match(s:sub(1, -2))
  return out and out .. "."
end

-- splits s at every match of a pattern, translates the pieces and keeps what was between them
local function Split(s, sep, part)
  local out, at, any = {}, 1, false
  while true do
    local a, b = s:find(sep, at)
    if not a or b < a then break end
    out[#out + 1] = Tr(s:sub(at, a - 1), part); out[#out + 1] = s:sub(a, b)
    at, any = b + 1, true
  end
  if not any then return nil end
  out[#out + 1] = Tr(s:sub(at), part)
  return table.concat(out)
end
-- the first sentence and the rest; a colon only ends one when nothing else does
local function Sentences(s)
  for _, stop in ipairs({ "[%.%?!]", ":" }) do
    local a = s:find(stop .. " +[|\"]?[%u%d]") or s:find(stop .. " +|c%x%x%x%x%x%x%x%x%u")
    if a then
      local gap = s:match("^ +", a + 1)
      return Tr(s:sub(1, a), true) .. gap .. Tr(s:sub(a + 1 + #gap), true)
    end
  end
end
-- a list with commas; those inside brackets belong to their piece
local function List(s)
  local at, from = 1, 1
  local out = {}
  while true do
    local a = s:find(", ", from, true)
    if not a then break end
    if Piece(s:sub(at, a - 1)) then out[#out + 1] = Tr(s:sub(at, a - 1), true); at = a + 2 end
    from = a + 2
  end
  if #out == 0 then return nil end
  out[#out + 1] = Tr(s:sub(at), true)
  return table.concat(out, ", ")
end

function Tr(s, part)
  if s == "" or not s:find("%a%a") then return s end
  -- what surrounds the words: spaces, and the colour of the whole piece
  local lead, body, tail = "", s, ""
  while true do
    local x = body:match("^%s+") or body:match("^|c%x%x%x%x%x%x%x%x") or body:match("^|r")
    if not x then break end
    lead, body = lead .. x, body:sub(#x + 1)
  end
  while true do
    local x = body:match("%s+$") or body:match("|r$") or body:match("|c%x%x%x%x%x%x%x%x$")
    if not x then break end
    tail, body = x .. tail, body:sub(1, #body - #x)
  end
  if not body:find("%a%a") then return s end
  local out = body:find("^%+[%d%.]+ [^,]+, %+%d") and Split(body, ", ", true)      -- "+6 Stamina, +7 Intellect": each on its own
    or Whole(body)
    or Split(body, "\n", true) or Split(body, "   +", true) or Split(body, " +· +", true)
    or Sentences(body)
  if not out and L.units then L.units[body] = (L.units[body] or 0) + 1 end   -- for tools/check: what a translator would need
  out = out or Split(body, "|c%x%x%x%x%x%x%x%x", true) or Split(body, "|r", true) or List(body)
  if not out then L.missed[body] = (L.missed[body] or 0) + 1; out = body end
  return lead .. out .. tail
end

-- The last touch on a finished text. Korean: which of two endings a word takes hangs on its last sound, so "양모을(를)" becomes "양모를".
-- Behind Latin letters both stay. Chinese: no space after a full stop.
local Polish = {}
do
  local ENDS = { ["을(를)"] = { "을", "를" }, ["이(가)"] = { "이", "가" }, ["은(는)"] = { "은", "는" }, ["과(와)"] = { "과", "와" },
    ["(으)로"] = { "으로", "로" }, ["(이)라고"] = { "이라고", "라고" } }
  local DIGIT = { [0] = 21, 8, 0, 16, 0, 0, 1, 8, 8, 0 }       -- the closing sound of each digit's name (0 = none, 8 = L)
  local function Close(before)                                -- the closing sound of the last letter, or nil when it can't be told
    local a, b, c = before:match("([\234-\237])([\128-\191])([\128-\191])$")
    if a then
      local n = (a:byte() - 224) * 4096 + (b:byte() - 128) * 64 + c:byte() - 128 - 44032
      return n >= 0 and n < 11172 and n % 28 or nil
    end
    return DIGIT[tonumber(before:match("%d$") or "")]
  end
  function Polish.koKR(s)
    if not s:find("(", 1, true) then return s end
    for both, one in pairs(ENDS) do
      local from = 1
      while true do
        local a, b = s:find(both, from, true)
        if not a then break end
        local close = Close((s:sub(1, a - 1):gsub("|r$", "")))
        local pick = close and ((close == 0 or (close == 8 and both == "(으)로")) and one[2] or one[1]) or both
        s = s:sub(1, a - 1) .. pick .. s:sub(b + 1)
        from = a + #pick
      end
    end
    return s
  end
  function Polish.zhCN(s) return (s:gsub("。 (%S)", "。%1")) end
  Polish.zhTW = Polish.zhCN
end

-- Money ("12g 5s") isn't words; texts repeat a lot, so the last ones are kept
local cache, kept = {}, 0
function L.Tr(s)
  if not L.code or L.off or type(s) ~= "string" then return s end
  local c = cache[s]
  if c then return c end
  local ok, out = pcall(Tr, s)
  if not ok then out = s end
  if ok and Polish[L.code] then out = Polish[L.code](out) end
  if kept > 1500 then cache, kept = {}, 0 end
  cache[s] = out; kept = kept + 1
  return out
end
function LS.Tip() return L.code and L.Tip(GameTooltip) or GameTooltip end   -- the game's tooltip, for lines of ours
function L.Switch() end
if not L.code then return end

-- Texts on our windows
local all = setmetatable({}, { __mode = "k" })
local Text, ShowTip, Say = T.Text, T.ShowTip, LS.Say
function T.Text(...)
  local fs = Text(...)
  local set = fs.SetText
  all[fs] = set
  fs.SetText = function(self, s) self.english = s; set(self, L.Tr(s)) end
  return fs
end
function T.ShowTip(owner, anchor, title, ...)
  local lines = { ... }
  for i = 1, select("#", ...) do lines[i] = L.Tr(lines[i]) end
  return ShowTip(owner, anchor, L.Tr(title), unpack(lines, 1, select("#", ...)))
end
function LS.Say(msg) return Say(L.Tr(tostring(msg))) end

-- A tooltip whose lines are translated as they are added; everything else goes to the real one
function L.Tip(tt)
  if not tt then return tt end
  return setmetatable({
    AddLine = function(_, s, ...) return tt:AddLine(L.Tr(s), ...) end,
    AddDoubleLine = function(_, a, b, ...) return tt:AddDoubleLine(L.Tr(a), L.Tr(b), ...) end,
    SetText = function(_, s, ...) return tt:SetText(L.Tr(s), ...) end,
  }, { __index = function(_, k)
    local v = tt[k]
    if type(v) ~= "function" then return v end
    return function(_, ...) return v(tt, ...) end
  end })
end

-- Called at the end of loading: the shared files' own tooltips
function L.Tooltips()
  for _, r in ipairs(LS.plannerFrame.rows) do                 -- these write to the game's tooltip themselves: translated right after
    local enter = r:GetScript("OnEnter")
    r:SetScript("OnEnter", function(self)
      enter(self)
      for i = 1, (GameTooltip and self.plan and GameTooltip:NumLines()) or 0 do
        local fs = _G["GameTooltipTextLeft" .. i]
        local s = fs and fs:GetText()
        if s then fs:SetText(L.Tr(s)) end
      end
      if GameTooltip and self.plan then GameTooltip:Show() end
    end)
  end
  for _, name in ipairs({ "AddMaterialLines", "AddDisenchantLines", "AddFarmTip" }) do
    local fn = LS[name]
    if fn then LS[name] = function(tt, ...) return fn(tt and L.Tip(tt), ...) end end
  end
end

-- The guides know a profession by its ID, or else by its English name: here also by its name in this language. Main.lua calls this last.
function L.Professions()
  local key = LS.ProfKey
  function LS.ProfKey(info)
    local k = key(info)
    if k or not info or not info.professionName or info.professionName == "" then return k end
    for id, P in pairs(LS.PROFS) do if names[P.name] == info.professionName then return id end end
  end
end

-- English or the game's language, at once on every text
function L.Switch(off)
  L.off = off and true or nil
  cache, kept = {}, 0
  for fs, set in pairs(all) do if fs.english then set(fs, L.Tr(fs.english)) end end
end
