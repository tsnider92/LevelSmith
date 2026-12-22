-- Each character sees only its own skills. Run from the repository root: lua5.1 tests/characters.lua
-- Loads every file in LevelSmith.toc against a stand-in for the game, once per login, with saved data written out and read back
-- between logins the way the game does it. It checks the add-on's logic, not how the real client behaves or how anything looks.

-- a frame, texture or font string: every method exists; the few whose results matter are real
local function Widget()
  local w = { shown = true, scripts = {} }
  local M = {
    Show = function(s) s.shown = true end,
    Hide = function(s) s.shown = false end,
    SetShown = function(s, on) s.shown = on and true or false end,
    IsShown = function(s) return s.shown end,
    SetScript = function(s, n, fn) s.scripts[n] = fn end,
    GetScript = function(s, n) return s.scripts[n] end,
    SetText = function(s, t) s.text = t end,
    GetText = function(s) return s.text end,
    CreateTexture = Widget, CreateFontString = Widget, CreateAnimationGroup = Widget, CreateAnimation = Widget,
    GetFont = function() return "font", 12, "" end,
    GetParent = Widget,
  }
  local number = function() return 1 end
  return setmetatable(w, { __index = function(_, k)
    if M[k] then return M[k] end
    if type(k) ~= "string" or not k:find("^%u") then return nil end
    if k:find("^Get") then return number end
    return function() end
  end })
end

local function Copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do
    assert(type(x) ~= "function" and type(x) ~= "userdata", "saved data holds something the game can't save: " .. tostring(k))
    out[k] = Copy(x)
  end
  return out
end

local function Eq(got, want, what)
  if got ~= want then error((what or "value") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- Log in as `who` with `saved` as the saved-variables file. who.live = { [skill line] = { skill, cap } } is what the game reports.
local function Login(who, saved)
  local G = setmetatable({}, { __index = _G })
  G._G = G
  local events, printed = {}, {}
  G.print = function(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    printed[#printed + 1] = table.concat(t, " ")
  end
  G.UIParent, G.GameTooltip = Widget(), Widget()
  G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, t) printed[#printed + 1] = t end }
  G.CreateFrame = function(_, name)
    local w = Widget()
    if name then G[name] = w end
    events[#events + 1] = w
    return w
  end
  G.SlashCmdList, G.UISpecialFrames = {}, {}
  G.C_Timer = { After = function() end, NewTicker = function() return Widget() end }
  G.GetTime = function() return 100 end
  G.UnitLevel = function() return 60 end
  G.UnitFactionGroup = function() return "Alliance" end
  G.UnitClass = function() return who.class, who.class end
  G.GetRealmName = function() return who.realm end
  G.UnitName = function() return who.name end
  G.UnitGUID = function() if not G.early then return who.guid end end
  local window                                             -- the skill line of the profession window that is open
  G.C_TradeSkillUI = {
    GetBaseProfessionInfo = function()
      local p = window and who.live[window]
      return p and { professionID = window, skillLevel = p[1], maxSkillLevel = p[2] } or nil
    end,
    GetProfessionInfoBySkillLineID = function(line)
      local p = who.live and who.live[line]
      return p and { skillLevel = p[1], maxSkillLevel = p[2] } or { skillLevel = 0, maxSkillLevel = 0 }
    end,
  }

  local LS = {}
  G.early = who.guidLate                                   -- the character isn't known yet while the files load
  for line in io.lines("LevelSmith.toc") do
    local file = line:match("^([%w_]+%.lua)%s*$")
    if file then
      local chunk = assert(loadfile(file))
      setfenv(chunk, G)
      chunk("LevelSmith", LS)
    end
  end
  G.LevelSmithDB = Copy(saved)                             -- the game puts saved data in place after the files have run
  G.early = nil
  for _, f in ipairs(events) do
    if f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_ENTERING_WORLD") end
  end
  LS.Refresh()
  assert(not LS.lastError, LS.lastError)

  local S = { LS = LS, G = G }
  function S.Plan(key) for _, r in ipairs(LS.Plan()) do if r.key == key then return r end end end
  function S.Slash(cmd)
    printed = {}
    G.SlashCmdList.LEVELSMITH(cmd)
    assert(not LS.lastError, LS.lastError)
    return table.concat(printed, "\n")
  end
  -- open a profession's window and close it again
  function S.Visit(key)
    window = LS.PROFS[key].skillLine
    LS.windowOpen = true; LS.Refresh()
    Eq(LS.prof, key, "profession of the open window")
    LS.windowOpen, window = false, nil; LS.Refresh()
    assert(not LS.lastError, LS.lastError)
  end
  function S.Logout() return Copy(G.LevelSmithDB) end
  return S
end

local failed, count = 0, 0
local function Test(name, fn)
  count = count + 1
  local ok, err = pcall(fn)
  if not ok then failed = failed + 1 end
  print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or ("\n      " .. tostring(err))))
end

local TAILORING = 197
local function Main(live) return { name = "Main", realm = "Realm", class = "MAGE", guid = "Player-1-0000000A", live = live } end
local function Alt(live) return { name = "Alt", realm = "Realm", class = "WARRIOR", guid = "Player-1-0000000B", live = live } end

-- what 1.17.2 saved: one skill per profession, with no word on whose it was, beside settings every character shares
local function Old()
  return {
    p = { tailoring = { skill = 210, maxSkill = 225, names = { [205] = "Old Name" }, pick = { rid = 1, step = 3 } },
          alchemy = { skill = 80, maxSkill = 150 } },
    active = "tailoring", mode = "float", scale = 1.2, alpha = 0.8, locked = true, nav = "arrow", deTips = false, matTips = false,
    shopScope = "rank", smart = true, welcomed = "1.0.0", newsSeen = "1.17.0", left = 10, top = 500,
    vendor = { [2320] = 9 }, ids = { ["tailoring:x"] = 5 }, farm2 = { [2589] = { mobs = { n = 3 } } },
  }
end

Test("an alt without Tailoring isn't shown the main's skill", function()
  local m = Login(Main({ [TAILORING] = { 210, 225 } }), nil)
  m.Visit("tailoring")
  Eq(m.Plan("tailoring").skill, 210)
  local a = Login(Alt(), m.Logout())
  local row = a.Plan("tailoring")
  Eq(row.known, false, "known"); Eq(row.skill, 1, "skill")
  assert(a.Slash("status"):find("Tailoring: not seen yet"), "/ls status shows a skill")
  a.Slash("prof tailoring")
  Eq(a.LS.state.skill, 1, "craft card skill"); Eq(a.LS.state.maxSkill, nil, "craft card cap")
end)

Test("each character keeps its own last seen skill when the game doesn't report it", function()
  local m = Login(Main({ [TAILORING] = { 210, 225 } }), nil); m.Visit("tailoring")
  local a = Login(Alt({ [TAILORING] = { 40, 75 } }), m.Logout()); a.Visit("tailoring")
  m = Login(Main(), a.Logout())
  Eq(m.Plan("tailoring").skill, 210, "main"); Eq(m.LS.state.skill, 210, "main's card")
  a = Login(Alt(), m.Logout())
  Eq(a.Plan("tailoring").skill, 40, "alt")
  Eq(a.LS.PDB("tailoring").maxSkill, 75, "alt's cap")
end)

Test("the followed profession is each character's own", function()
  local m = Login(Main(), nil); m.Slash("prof tailoring")
  local a = Login(Alt(), m.Logout()); a.Slash("prof alchemy")
  Eq(Login(Main(), a.Logout()).LS.prof, "tailoring")
end)

Test("same name, different character: a remade character starts clean", function()
  local m = Login(Main({ [TAILORING] = { 210, 225 } }), nil); m.Visit("tailoring")
  local new = Main(); new.guid = "Player-1-0000000C"
  Eq(Login(new, m.Logout()).Plan("tailoring").known, false)
end)

Test("1.17.2 saved data: nobody is given the old skill, whoever logs in first", function()
  for _, who in ipairs({ Main(), Alt() }) do
    local s = Login(who, Old())
    Eq(s.Plan("tailoring").known, false, who.name .. " tailoring"); Eq(s.Plan("alchemy").known, false, who.name .. " alchemy")
    Eq(s.LS.prof, "tailoring", "followed profession")
    Eq(s.Logout().p, nil, "old skills")
  end
  Eq(Login(Main({ [TAILORING] = { 210, 225 } }), Old()).Plan("tailoring").skill, 210, "skill the game reports")
end)

Test("1.17.2 saved data: settings, prices, recipe ids and farming are kept", function()
  local old, new = Old(), Login(Alt(), Old()).Logout()
  local function Same(a, b, at)
    if type(a) ~= "table" then Eq(b, a, at) return end
    Eq(type(b), "table", at)
    for k, v in pairs(a) do Same(v, b[k], at .. "." .. tostring(k)) end
  end
  for k, v in pairs(old) do if k ~= "p" then Same(v, new[k], k) end end
end)

Test("going back to 1.17.2 and updating again loads cleanly", function()
  local m = Login(Main({ [TAILORING] = { 210, 225 } }), nil); m.Visit("tailoring")
  local db = m.Logout()
  db.p = { tailoring = { skill = 99 } }
  local s = Login(Main(), db)
  Eq(s.Plan("tailoring").skill, 210); Eq(s.Logout().p, nil)
end)

Test("damaged or empty saved data loads", function()
  for _, db in ipairs({ {}, { p = {} }, { p = 5 }, { p = { tailoring = 3 } }, { chars = 7 }, { chars = { ["Player-1-0000000A"] = 1 } },
                        { chars = { ["Player-1-0000000A"] = { p = 4 } } }, { chars = { ["Player-1-0000000A"] = { p = { tailoring = 4 } } } } }) do
    Eq(Login(Main(), db).Plan("tailoring").known, false)
  end
end)

Test("saved per character, with who it is", function()
  local who = Main({ [TAILORING] = { 210, 225 } }); who.guidLate = true
  local s = Login(who, nil); s.Visit("tailoring")
  local chars = s.Logout().chars
  local c = chars[who.guid]
  Eq(c.name, "Main"); Eq(c.realm, "Realm"); Eq(c.class, "MAGE"); Eq(c.p.tailoring.skill, 210)
  local n = 0
  for _ in pairs(chars) do n = n + 1 end
  Eq(n, 1, "characters saved")
end)

print(("%d tests, %d failed"):format(count, failed))
os.exit(failed == 0 and 0 or 1)
