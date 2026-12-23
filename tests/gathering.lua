-- Gathering routes: the data and what the panel makes of it. Run from the repository root: lua5.1 tests/gathering.lua
-- Loads every file in LevelSmith.toc against a stand-in for the game. It checks the add-on's logic, not how the real client
-- behaves or how anything looks.

local function Widget()
  local w = { shown = true, scripts = {}, w = 100, h = 14 }
  local M = {
    Show = function(s) s.shown = true end, Hide = function(s) s.shown = false end,
    SetShown = function(s, on) s.shown = on and true or false end,
    IsShown = function(s) return s.shown end, IsVisible = function(s) return s.shown end,
    SetScript = function(s, n, fn) s.scripts[n] = fn end, HookScript = function(s, n, fn) s.scripts[n] = fn end,
    GetScript = function(s, n) return s.scripts[n] end,
    SetText = function(s, t) s.text = t end, GetText = function(s) return s.text end,
    SetWidth = function(s, n) s.w = n end, SetHeight = function(s, n) s.h = n end, SetSize = function(s, a, b) s.w, s.h = a, b end,
    GetWidth = function(s) return s.w end, GetHeight = function(s) return s.h end, GetStringHeight = function() return 14 end,
    CreateTexture = Widget, CreateFontString = Widget, CreateAnimationGroup = Widget, CreateAnimation = Widget, GetParent = Widget,
    GetFont = function() return "font", 12, "" end, GetFrameStrata = function() return "HIGH" end,
  }
  return setmetatable(w, { __index = function(_, k)
    if M[k] then return M[k] end
    if type(k) ~= "string" or not k:find("^%u") then return nil end
    if k:find("^Get") then return function() return 1 end end
    return function() end
  end })
end
local function Eq(got, want, what)
  if got ~= want then error((what or "value") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- who = { edition = "DSForever" (default: the desktop one), side, level, live = { [skill line] = { skill, cap } }, items = { [id] = n }, zone }
local function Login(who)
  local G = setmetatable({}, { __index = _G })
  G._G = G
  local S = { G = G, who = who, frames = {} }
  local printed = {}
  G.print = function(...) local t = { ... }; for i = 1, #t do t[i] = tostring(t[i]) end; printed[#printed + 1] = table.concat(t, " ") end
  G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, t) printed[#printed + 1] = t end }
  G.UIParent, G.GameTooltip = Widget(), Widget()
  G.UIParent.h = 2000
  G.CreateFrame = function(_, name) local w = Widget(); if name then G[name] = w end S.frames[#S.frames + 1] = w return w end
  G.SlashCmdList, G.UISpecialFrames = {}, {}
  G.C_Timer = { After = function() end, NewTicker = function() return Widget() end }
  G.GetTime = function() return 100 end
  G.UnitLevel = function() return who.level or 60 end
  G.UnitFactionGroup = function() return who.side or "Alliance" end
  G.UnitClass = function() return "Mage", "MAGE" end
  G.UnitName, G.GetRealmName, G.UnitGUID = function() return "Me" end, function() return "Realm" end, function() return "Player-1-A" end
  G.GetZoneText = function() return who.zone or "Nowhere" end
  G.C_Item = { GetItemCount = function(id) return who.items and who.items[id] or 0 end }
  local window
  G.C_TradeSkillUI = {
    GetBaseProfessionInfo = function()
      local p = window and who.live[window]
      return p and { professionID = window, skillLevel = p[1], maxSkillLevel = p[2] } or nil
    end,
    GetProfessionInfoBySkillLineID = function(line)
      local p = who.live and who.live[line]
      return p and not who.oldApi and { skillLevel = p[1], maxSkillLevel = p[2] } or { skillLevel = 0, maxSkillLevel = 0 }
    end,
  }
  local LS = {}
  S.LS = LS
  local own = who.edition and who.edition .. "/" or ""        -- an edition's own files first, as tools/build_dsforever.sh does
  for line in io.lines(own .. "LevelSmith.toc") do
    local file = line:match("^([%w_]+%.lua)%s*$")
    if file then
      local chunk = own ~= "" and loadfile(own .. file) or assert(loadfile(file))
      setfenv(chunk, G)
      chunk("LevelSmith", LS)
    end
  end
  function S.Refresh() LS.Refresh(); assert(not LS.lastError, LS.lastError) return LS.state end
  function S.Slash(cmd) printed = {}; G.SlashCmdList.LEVELSMITH(cmd); assert(not LS.lastError, LS.lastError) return table.concat(printed, "\n") end
  function S.Open(line) window = line; LS.windowOpen = line ~= nil; return S.Refresh() end
  function S.At(line, skill, cap) who.live = { [line] = { skill, cap } }; return S.Refresh() end
  S.Refresh()
  return S
end

local failed, count = 0, 0
local function Test(name, fn)
  count = count + 1
  local ok, err = pcall(fn)
  if not ok then failed = failed + 1 end
  print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or ("\n      " .. tostring(err))))
end

local KEYS = { mining = 186, herbalism = 182, skinning = 393, fishing = 356 }
local function Cap(skill) return skill < 75 and 75 or skill < 150 and 150 or skill < 225 and 225 or 300 end

Test("every route runs from 1 to 300 with no gap, and has zones for both factions", function()
  local LS = Login({}).LS
  for key in pairs(KEYS) do
    local at = 1
    for i, s in ipairs(LS.PROFS[key].route) do
      Eq(s[1], at, key .. " step " .. i .. " start"); assert(s[2] > s[1], key .. " step " .. i)
      at = s[2]
      for _, side in ipairs({ "alliance", "horde" }) do
        local n = 0
        for _, z in ipairs(s.zones) do if not z.side or z.side == side then n = n + 1 end end
        assert(n >= 1 and n <= 4, key .. " step " .. i .. " has " .. n .. " zones for " .. side)
      end
      for _, t in ipairs(s.targets or {}) do assert(LS.ITEM[t[1]], "no name for " .. t[1]); assert(LS.FARM[t[1]], "no farming entry for " .. t[1]) end
      assert(#(s.targets or {}) <= 5, key .. " step " .. i .. " has more targets than rows")
      -- what the step is named for can be gathered, or can soon, from its first point
      if s.targets then assert(s.targets[1][2] <= s[1], key .. " step " .. i .. " starts before its first target") end
    end
    Eq(at, 300, key .. " end")
  end
end)

Test("node and herb skills agree with the farming list, and colours are in order", function()
  local LS = Login({}).LS
  for key in pairs(KEYS) do for _, s in ipairs(LS.PROFS[key].route) do for _, t in ipairs(s.targets or {}) do
    if t.name ~= "Rich Thorium Vein" then Eq(LS.FARM[t[1]].skill, t[2], LS.ITEM[t[1]]) end   -- same ore as the small vein
    if t[5] then assert(t[2] < t[3] and t[3] < t[4] and t[4] < t[5], LS.ITEM[t[1]] .. " colours") end
  end end end
end)

Test("trainers: every rank has one per faction, with a position on the map", function()
  local LS = Login({}).LS
  for key in pairs(KEYS) do for _, rank in ipairs({ "Apprentice", "Journeyman", "Expert", "Artisan" }) do
    for _, side in ipairs({ "alliance", "horde" }) do
      local n = 0
      for _, t in ipairs(LS.PROFS[key].trainers[rank]) do
        assert(t.map and t.x > 0 and t.x < 100 and t.y > 0 and t.y < 100, t.name)
        if t.side == side or t.side == "both" then n = n + 1 end
      end
      assert(n > 0, key .. " " .. rank .. " " .. side)
    end
  end end
end)

Test("every skill from 1 to 300 draws, both factions, full and compact", function()
  for _, side in ipairs({ "Alliance", "Horde" }) do
    local s = Login({ side = side })
    for key, line in pairs(KEYS) do
      s.who.live = { [line] = { 1, 75 } }
      s.Slash("prof " .. key)
      for skill = 1, 300 do
        for _, compact in ipairs({ false, true }) do
          s.LS.DB().compact = compact
          local st = s.At(line, skill, Cap(skill))
          Eq(st.key, key); Eq(st.skill, skill)
          assert(skill == 300 and st.complete or st.step.to > skill, key .. " " .. skill)
        end
        -- and at the cap of the rank before, untrained
        if skill == 75 or skill == 150 or skill == 225 then Eq(s.At(line, skill, skill).step.capped, true, key .. " capped at " .. skill) end
      end
    end
  end
end)

Test("training: ready at the right skill, gone once trained, and what the card says at the cap", function()
  local s = Login({}); s.who.live = { [186] = { 49, 75 } }; s.Slash("prof mining")
  Eq(s.LS.state.training.status, "soon")
  Eq(s.At(186, 50, 75).training.status, "ready"); Eq(s.LS.state.training.rank, "Journeyman")
  Eq(s.LS.ui.card.label.text, "MINE NOW")
  Eq(s.At(186, 75, 75).step.capped, true); Eq(s.LS.ui.card.label.text, "TRAIN FIRST")
  Eq(s.At(186, 75, 150).training, nil); Eq(s.LS.state.step.capped, nil)
  Eq(s.At(186, 200, 225).training.rank, "Artisan")
end)

Test("fishing ranks: level, book and quest", function()
  local s = Login({ level = 30 }); s.who.live = { [356] = { 125, 150 } }; s.Slash("prof fishing")
  local t = s.LS.state.training
  Eq(t.rank, "Expert"); Eq(t.trainer.name, "Old Man Heming"); Eq(t.status, "ready")
  t = s.At(356, 225, 225).training
  Eq(t.trainer.name, "Nat Pagle"); Eq(t.status, "level"); Eq(t.minLevel, 35)
end)

Test("the beast level a skill can skin", function()
  local LS = Login({}).LS
  for skill, level in pairs({ [1] = 10, [9] = 10, [10] = 11, [50] = 15, [90] = 19, [100] = 20, [104] = 20, [105] = 21, [200] = 40, [255] = 51, [300] = 60 }) do
    Eq(LS.SkinLevel(skill), level, "skill " .. skill)
  end
end)

Test("lures: the smallest that stops fish getting away, none when none is needed", function()
  local s = Login({}); s.who.live = { [356] = { 1, 75 } }; s.Slash("prof fishing")
  assert(s.LS.state.step.advice:find("Shiny Bauble"), "skill 1")
  Eq(s.At(356, 30, 75).step.advice, nil, "skill 30")
  assert(s.At(356, 150, 225).step.advice:find("Bright Baubles.*none do"), "skill 150")
  assert(s.At(356, 180, 225).step.advice:find("Nightcrawlers"), "skill 180")
  Eq(s.At(356, 299, 300).step.advice:find("Shiny Bauble") ~= nil, true, "skill 299")
end)

Test("smelting: only what gives points", function()
  local s = Login({}); s.who.live = { [186] = { 70, 75 } }; s.Slash("prof mining")
  local names = {}
  for _, b in ipairs(s.LS.state.step.smelt) do names[#names + 1] = b.name end
  Eq(table.concat(names, ","), "Tin Bar,Bronze Bar")
end)

Test("not learned: start at a trainer, and never another character's skill", function()
  local s = Login({}); s.LS.DB().p = { mining = { skill = 200, maxSkill = 225 } }
  s.Slash("prof mining")
  local st = s.LS.state
  Eq(st.unlearned, true); Eq(st.skill, 1); Eq(st.training.rank, "Apprentice"); assert(st.training.trainer)
end)

Test("reads the skill from the character's skill list when the profession calls don't have it", function()
  local s = Login({ oldApi = true })
  s.G.GetNumSkillLines = function() return 1 end
  s.G.GetSkillLineInfo = function() return "Mining", nil, nil, 120, 0, 0, 150 end
  s.Slash("prof mining")
  Eq(s.LS.state.skill, 120); Eq(s.LS.state.maxSkill, 150)
end)

Test("stays on screen with no window, gives way to a crafting window, comes back, and closes", function()
  local s = Login({ live = { [186] = { 10, 75 }, [197] = { 30, 75 } } })
  local f = s.LS.frame
  Eq(f:IsShown(), false, "hidden before")
  s.Slash("prof mining"); Eq(f:IsShown(), true, "following")
  s.Open(197); Eq(s.LS.prof, "tailoring"); Eq(s.LS.ui.card.label.text:find("CRAFT NOW") ~= nil, true); Eq(s.LS.ui.card.mlabel.text, "MATERIALS")
  s.Open(nil); Eq(s.LS.prof, "mining"); Eq(f:IsShown(), true, "back")
  s.LS.Hide(); s.Refresh(); Eq(f:IsShown(), false, "closed"); Eq(s.LS.TrackKey(), nil)
end)

Test("a crafting profession takes over from a followed one", function()
  local s = Login({ live = { [186] = { 10, 75 } } })
  s.Slash("prof mining"); s.Slash("prof tailoring")
  Eq(s.LS.TrackKey(), "tailoring"); Eq(s.LS.state.key, "tailoring"); Eq(s.LS.frame:IsShown(), true)
end)

Test("the Mining window shows the Mining guide; crafting commands explain instead of failing", function()
  local s = Login({ live = { [186] = { 10, 75 } } })
  s.Open(186); Eq(s.LS.prof, "mining"); Eq(s.LS.frame:IsShown(), true)
  for _, c in ipairs({ "check", "craft", "open", "shop", "shop chat", "shop auc", "more", "advice", "advice chat" }) do
    assert(s.Slash(c):find("nothing to craft"), "/ls " .. c)
  end
end)

Test("planner, status and material needs", function()
  local s = Login({ live = { [186] = { 100, 150 }, [197] = { 30, 75 } } })
  Eq(#s.LS.Plan(), 8, "planner rows")
  s.Slash("plan")
  local out = s.Slash("status")
  assert(out:find("Mining 100/300: gather Tin Vein"), out); assert(out:find("Fishing: not seen yet"), out)
  s.LS.MaterialNeeds(true)
end)

Test("your own spot in a listed zone is offered", function()
  local s = Login({ live = { [186] = { 10, 75 } }, zone = "Dun Morogh" })
  s.LS.DB().farm2 = { [2770] = { [1429] = { zone = "Elwynn Forest", n = 12, k = 6, x = 0.4, y = 0.6, src = { nodes = 12 } } } }
  s.Slash("prof mining")
  local z = s.LS.state.step.zones
  Eq(z[1].zone, "Elwynn Forest"); Eq(z[1].spot.n, 12); Eq(z[2].here, true)
  local to
  s.LS.NavTo = function(t) to = t end
  Eq(s.LS.GoZone(z[1]), true); Eq(to.map, 1429); Eq(to.x, 40); Eq(s.LS.GoZone(z[2]), false)
end)

Test("tracking reminder only when the game says it is off", function()
  local s = Login({ live = { [186] = { 10, 75 } } })
  s.Slash("prof mining"); Eq(s.LS.state.step.trackOff, nil)
  local on = false
  s.G.C_Minimap = { GetNumTrackingTypes = function() return 1 end, GetTrackingInfo = function() return { name = "Find Minerals", spellID = 2580, active = on } end }
  Eq(s.Refresh().step.trackOff, "Find Minerals"); on = true; Eq(s.Refresh().step.trackOff, nil)
end)

print(("%d tests, %d failed"):format(count, failed))
os.exit(failed == 0 and 0 or 1)
