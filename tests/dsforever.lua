-- The DS Forever companion: what LevelSmith_DSForever/Bridge.lua sends. Run from the repository root: lua5.1 tests/dsforever.lua
-- Uses the stand-in for the game in tests/gathering.lua and one for DS Forever's core; it checks the add-on's logic, not the real
-- client or the app.
local src = assert(io.open("tests/gathering.lua")):read("*a")
local head = assert(src:match("^(.-)\nlocal KEYS = "), "tests/gathering.lua has changed: its stand-in for the game isn't where it was")
local Login = assert(loadstring(head .. "\nreturn Login"))()

local failed, count = 0, 0
local function Eq(got, want, what)
  if got ~= want then error((what or "value") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end
local function Test(name, fn)
  count = count + 1
  local ok, err = pcall(fn)
  if not ok then failed = failed + 1 end
  print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or ("\n      " .. tostring(err))))
end

-- every document sent, in order (WC.encode hands the table on, spelled out so equal documents compare equal)
local function Bridge(who, core)
  local S = Login(who)
  S.sent = {}
  local docs = {}
  local function Spell(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for _, k in ipairs(keys) do local x = v[k]; if x == nil then x = v[tonumber(k)] end; out[#out + 1] = k .. "=" .. Spell(x) end
    return "{" .. table.concat(out, ",") .. "}"
  end
  local WC = core or {}
  WC.isPlain = function() return true end
  WC.encode = function(t) local s = Spell(t); docs[s] = t; return s end
  WC.send = function(s) S.sent[#S.sent + 1] = docs[s] end
  WC.charKey = function() return "Me-Realm" end
  S.G.WowCompanion = WC
  local chunk = assert(loadfile("LevelSmith_DSForever/Bridge.lua"))
  setfenv(chunk, S.G)
  chunk("LevelSmith_DSForever", {})
  function S.Last() return S.sent[#S.sent] end
  return S
end

Test("a step below the cap is sent as it is", function()
  local S = Bridge({ live = { [197] = { 60, 75 } } })
  S.Open(197)
  local p = S.Last().p
  Eq(p.prof, "Tailoring"); Eq(p.skill, 60); Eq(p.step.grey, nil); assert(p.step.n > 0)
end)

Test("at a skill cap every crafting profession says to train first", function()
  for key, line in pairs({ alchemy = 171, blacksmithing = 164, cooking = 185, enchanting = 333, engineering = 202, firstaid = 129,
                           leatherworking = 165, tailoring = 197 }) do
    for cap, rank in pairs({ [75] = "Journeyman", [150] = "Expert", [225] = "Artisan" }) do
      local S = Bridge({ live = { [line] = { cap, cap } } })
      S.Open(line)
      local s, name = S.Last().p.step, key .. " " .. cap
      Eq(s.grey, true, name); Eq(s.n, nil, name .. " count"); Eq(s.alt, "At the skill cap: train " .. rank .. " first", name)
      S.who.live = { [line] = { cap, cap + 75 } }
      S.Refresh()
      s = S.Last().p.step
      Eq(s.grey, nil, name .. " trained"); assert(s.n > 0, name .. " trained: no count")
    end
  end
end)

Test("at a cap and too low a level, it says which level", function()
  local S = Bridge({ level = 12, live = { [197] = { 150, 150 } } })
  S.Open(197)
  Eq(S.Last().p.step.alt, "At the skill cap: train Expert first (level 20)")
end)

Test("with the window closed, materials and training keep up, and nothing is sent when nothing changed", function()
  local S = Bridge({ items = {}, live = { [197] = { 75, 75 } } })
  local st = S.Open(197)
  local id = st.step.mats[1].id
  S.Open(nil); S.LS.frame:Hide(); S.Refresh()
  local n = #S.sent
  S.Refresh()
  Eq(#S.sent, n, "nothing changed")
  S.who.items[id] = 3; S.Refresh()
  Eq(#S.sent, n + 1, "a material came in"); Eq(S.Last().p.mats[1].have, 3)
  S.who.live = { [197] = { 75, 150 } }; S.Refresh()
  Eq(#S.sent, n + 2, "trained"); Eq(S.Last().p.step.grey, nil); Eq(S.Last().p.train, nil)
end)

Test("without a companion watching, a closed window still costs nothing", function()
  local S = Login({ items = {}, live = { [197] = { 60, 75 } } })
  local st = S.Open(197)
  S.Open(nil); S.LS.frame:Hide()
  local calls = 0
  S.LS.RegisterCallback(function() calls = calls + 1 end)
  S.who.items[st.step.mats[1].id] = 3; S.Refresh()
  Eq(calls, 0)
end)

Test("the profession goes out under the game's own name for it", function()
  local S = Bridge({ live = { [197] = { 60, 75 } } })
  S.G.GetProfessions = function() return 4, nil, nil, nil, 9 end
  S.G.GetProfessionInfo = function(i)
    if i == 4 then return "Alchimie", 1, 1, 75, 0, 0, 171 end
    return "Couture", 1, 60, 75, 0, 0, 197
  end
  S.Open(197)
  Eq(S.Last().p.prof, "Couture")
end)

Test("a gathering profession is not sent as something to craft", function()
  local S = Bridge({ live = { [186] = { 60, 75 } } })
  local n = #S.sent
  S.Slash("prof mining")
  assert(S.LS.state.gather, "mining is followed")
  Eq(#S.sent, n)
end)

-- DS Forever with buttons: Press(key) as its Professions add-on would run it; the game with recipes of its own
local function Buttons(who)
  local pressed
  local S = Bridge(who, { professionKeys = function(owner, keys, fn)
    Eq(owner, "LevelSmith")
    local known = {}
    for _, k in ipairs(keys) do known[k] = true end
    pressed = function(k) assert(known[k], k .. " has no cell"); return fn(k) end
  end })
  S.Press = pressed
  return S
end

Test("buttons: another recipe for the step, and back to the guide's own", function()
  local S = Buttons({ live = { [197] = { 60, 75 } } })
  local guide = S.Open(197).step.spell
  S.G.Enum = { TradeskillRelativeDifficulty = { Optimal = 0, Medium = 1, Easy = 2, Trivial = 3 } }
  local names = { [guide] = "Guide Recipe", [901] = "Orange One", [902] = "Yellow One" }
  local T = S.G.C_TradeSkillUI
  T.GetAllRecipeIDs = function() return { guide, 901, 902 } end
  T.GetRecipeInfo = function(id) return names[id] and { name = names[id], learned = true, relativeDifficulty = id == 902 and 1 or 0 } end
  S.LS.AdviceReset(); S.Refresh()
  local o = S.Last().p.opts
  Eq(#o, 3); Eq(o[1].guide, true); Eq(o[1].cur, true); assert(o[2].tag, "says why")
  local at
  for _, x in ipairs(o) do if x.id == 902 then at = x.k end end
  Eq(S.Press("opt:" .. at), true)
  Eq(S.Last().p.step.rid, 902); Eq(S.Last().p.step.name, "Yellow One")
  o = S.Last().p.opts
  Eq(o[1].id, guide, "the guide's own stays first"); Eq(o[1].cur, nil); Eq(o[2].id, 902); Eq(o[2].cur, true)
  Eq(o[2].k, at, "it keeps its key when it moves up the list")
  Eq(S.Press("opt:" .. o[1].k), true)
  Eq(S.Last().p.step.rid, guide)
  Eq((S.Press("opt:10")), false, "a key never used")
end)

Test("buttons: a press on an older list never picks another recipe", function()
  local S = Buttons({ live = { [197] = { 60, 75 } } })
  local guide = S.Open(197).step.spell
  S.G.Enum = { TradeskillRelativeDifficulty = { Optimal = 0, Medium = 1, Easy = 2, Trivial = 3 } }
  local T, known = S.G.C_TradeSkillUI, { guide, 901, 902 }
  T.GetAllRecipeIDs = function() return known end
  T.GetRecipeInfo = function(id) return { name = "Recipe " .. id, learned = true, relativeDifficulty = 0 } end
  local function List() S.LS.AdviceReset(); S.Refresh(); return S.Last().p.opts end
  local key, seen = {}, {}
  for _, x in ipairs(List()) do key[x.id] = x.k end
  known = { guide, 903, 902 }
  for _, x in ipairs(List()) do
    if key[x.id] then Eq(x.k, key[x.id], "the same key") end
    assert(not seen[x.k], "one key each"); seen[x.k] = true
    assert(x.k ~= key[901], "the lost recipe's key is not handed on")
  end
  local ok, why = S.Press("opt:" .. key[901])
  Eq(ok, false); Eq(why, "that recipe is gone")
  Eq(S.LS.state.step.spell, guide, "nothing changed")
  for i = 1, 30 do known = { guide, 1000 + i, 2000 + i, 3000 + i }; Eq(#List(), 4) end
end)

Test("buttons: another trainer stays chosen, and comes with its place on the map", function()
  local S = Buttons({ live = { [197] = { 75, 75 } } })
  S.G.CreateVector2D = function(x, y) return { x = x, y = y } end
  S.G.C_Map = { GetWorldPosFromMapPos = function(_, v) return 0, { x = v.x * 1000, y = v.y * 1000 } end }
  S.Open(197); S.Refresh()
  local t = S.Last().p.train
  Eq(t.more, true); Eq(t.pos.c, 0); Eq(t.pos.wx, t.pos.x * 1000)
  Eq(S.Press("trainer"), true)
  local other = S.Last().p.train.who
  assert(other ~= t.who, "the same trainer: " .. tostring(other))
  S.Refresh(); S.Refresh()
  Eq(S.LS.state.training.trainer.name, other, "after a refresh")
  S.Open(nil); S.LS.frame:Hide(); S.Refresh()
  S.Press("trainer")
  assert(S.Last().p.train.who ~= other, "with the window closed too")
end)

Test("buttons: the shopping list comes only while it is open", function()
  local S = Buttons({ items = {}, live = { [197] = { 60, 75 } } })
  S.Open(197)
  for _, d in ipairs(S.sent) do Eq(d.type, "lsguide") end
  Eq(S.Press("shop:1"), true)
  local d = S.Last()
  Eq(d.type, "lsshop"); Eq(d.p.prof, "Tailoring"); Eq(d.p["until"], 300); assert(#d.p.rows > 5 and #d.p.rows <= 40)
  assert(d.p.rows[1].name and d.p.rows[1].n > 0)
  S.Press("scope:rank"); Eq(S.Last().p["until"], 75); Eq(S.Last().p.scope, "rank")
  S.Press("shop:0"); Eq(S.Last().p.off, true)
  local n = #S.sent
  S.who.items[2589] = 5; S.Refresh()
  for i = n + 1, #S.sent do Eq(S.sent[i].type, "lsguide") end
end)

Test("buttons: following LevelSmith's advice, on and off", function()
  local S = Buttons({ live = { [197] = { 60, 75 } } })
  S.Open(197)
  Eq(S.Last().p.adv, false)
  S.Press("adv:1"); Eq(S.Last().p.adv, true); Eq(S.LS.SmartOn(), true)
  S.Press("adv:0"); Eq(S.Last().p.adv, false)
end)

Test("Polestar: DS Forever's own hook is used, and the player's switch left alone", function()
  local asks, switched = {}, 0
  local S = Bridge({ live = { [197] = { 60, 75 } } }, {
    guideStepAside = function(who, on) asks[#asks + 1] = who .. "=" .. tostring(on) end,
    hub = { ps = {}, psSet = function() switched = switched + 1 end } })
  S.G.PolestarGuideFrame = { GetLeft = function() return 1 end }
  S.Open(197); S.Open(nil)
  Eq(table.concat(asks, " "), "LevelSmith=true LevelSmith=false"); Eq(switched, 0)
end)

Test("Polestar: an older DS Forever still gets its switch put back", function()
  local calls = {}
  local S = Bridge({ live = { [197] = { 60, 75 } } }, { hub = { ps = {}, psSet = function(on) calls[#calls + 1] = tostring(on) end } })
  S.G.PolestarGuideFrame = { GetLeft = function() return 1 end }
  S.Open(197); S.Open(nil)
  Eq(table.concat(calls, " "), "true false")
end)

print(("%d tests, %d failed"):format(count, failed))
os.exit(failed == 0 and 0 or 1)
