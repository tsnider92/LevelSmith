-- The DS Forever edition (DSForever/) and what its companion, LevelSmith_DSForever/Bridge.lua, sends. Run from the repository root: lua5.1 tests/dsforever.lua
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
  who.edition = "DSForever"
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
      Eq(s.grey, true, name); Eq(s.n, nil, name .. " count"); Eq(s.alt:match("^(.- first): %u.+, .+$"), "At the skill cap: train " .. rank .. " first", name .. " with its trainer: " .. s.alt)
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
  S.Open(nil)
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
  S.Open(nil); 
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
  S.LS.SetTrack("mining"); S.Refresh()                      -- however it came to be followed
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
  S.Open(nil)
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

-- desktop's own versions of files the DS edition has too count as those files
local OWN = { StateDesktop = "State", AdvisorDesktop = "Advisor" }
local function Files(toc)
  local out = {}
  for line in io.lines(toc) do local n = line:match("^([%w_]+)%.lua%s*$"); n = OWN[n] or n; if n then out[n] = true; out[#out + 1] = n end end
  return out
end

Test("the DS Forever edition has the guide's files and none of the desktop's screens", function()
  local desktop, ds = Files("LevelSmith.toc"), Files("DSForever/LevelSmith.toc")
  local screens = { Client = true, Fixes = true, RouteChoices = true, RoutePage = true, Buy = true, Prices = true, Quiet = true, Report = true, UI = true, Settings = true, Pages = true, Shop = true, Options = true, More = true, Welcome = true, MapIcon = true, Main = true, Locale = true, Learn = true, Looks = true, Styles = true, Road = true, MapView = true, Hub = true, Pair = true, Alts = true, Moves = true, Way = true, Travel = true, Journey = true, Path = true, Shortest = true, ArrowLooks = true, Walk = true, WalkMaps = true, EnchantRoute = true, SmithRoute = true, Gear = true, Patterns = true, Study = true, Vendors = true, Errand = true, Trainer = true, FarmLoops = true, FarmRun = true, Wares = true, Cheaper = true, Earn = true, Specialize = true, Scan = true, Poisons = true, ShopAll = true, Mail = true, Plan = true, StepColors = true }
  for _, n in ipairs(desktop) do Eq(ds[n] or false, not screens[n], n .. ".lua in the DS Forever edition") end
  for _, n in ipairs(ds) do assert(desktop[n] or n == "DSForever" or n == "StartCard" or n == "Guide", n .. ".lua is in the DS Forever edition only") end
end)

Test("no desktop panel, and Polestar is left alone", function()
  local touched
  local S = Bridge({ live = { [197] = { 60, 75 } } }, { guideStepAside = function() touched = true end,
    hub = { ps = {}, psSet = function() touched = true end } })
  S.G.PolestarGuideFrame = { GetLeft = function() return 1 end }
  S.Open(197); S.Open(nil)
  for _, n in ipairs({ "LevelSmithFrame", "LevelSmithWelcome", "LevelSmithShopFrame", "LevelSmithOptionsFrame" }) do Eq(S.G[n], nil, n) end
  Eq(touched, nil)
end)

Test("every /ls command and key binding works without the desktop's windows", function()
  local S = Bridge({ live = { [197] = { 60, 75 } } })
  for _, open in ipairs({ 197, false }) do
    S.Open(open or nil)
    for name in pairs(S.LS.Cmd) do
      local out = S.Slash(name)
      assert(not out:find("snag", 1, true), "/ls " .. name .. ": " .. out)
    end
    for _, what in ipairs({ "craft", "open", "go", "toggle", "shop" }) do S.G.LevelSmith_Binding(what) end
  end
  assert(S.Slash("what is this"):find("/ls shop", 1, true), "help")
end)

Test("a profession chosen in the picker, before it is learned", function()
  local S = Bridge({ live = {}, level = 5 })
  S.Slash("")
  Eq(S.LS.pickerFrame:IsShown(), true)
  S.LS.Choose("alchemy")
  local p = S.Last().p
  Eq(p.prof, "Alchemy"); Eq(p.step.grey, true); Eq(p.step.alt, "Learn Alchemy from a trainer first"); Eq(p.step.n, nil)
  Eq(p.train.rank, "Apprentice"); assert(p.train.who)
  S.who.live = { [171] = { 1, 75 } }; S.Refresh()
  p = S.Last().p
  Eq(p.step.grey, nil, "learned"); assert(p.step.n > 0)
end)

Test("buttons: choose a profession opens the picker, and never closes it", function()
  local S = Buttons({ live = { [197] = { 60, 75 } } })
  S.Open(197)
  Eq(S.LS.pickerFrame:IsShown(), false)
  Eq(S.Press("picker"), true); Eq(S.LS.pickerFrame:IsShown(), true)
  Eq(S.Press("picker"), true); Eq(S.LS.pickerFrame:IsShown(), true)
end)

Test("a gathering profession in the picker: on the card, and the bottom screen keeps its guide", function()
  for _, live in ipairs({ { [197] = { 60, 75 } }, { [197] = { 60, 75 }, [186] = { 80, 150 } } }) do
    local S = Bridge({ live = live })
    S.Open(197); S.Open(nil)
    S.LS.Cmd.picker(); S.LS.Choose("mining"); S.Refresh()
    Eq(S.LS.TrackKey(), nil)
    local card = S.LS.startCard
    Eq(card:IsShown(), true); Eq(card.label:GetText(), live[186] and "GATHER  80 / 300" or "START HERE")
    S.LS.CharDB().card = nil; S.LS.CardUpdate(); Eq(card:IsShown(), false)
    S.Slash("prof mining"); Eq(S.LS.TrackKey(), nil); Eq(card:IsShown(), true)
    Eq(S.LS.state.key, "tailoring"); Eq(S.LS.prof, "tailoring"); Eq(S.Last().p.prof, "Tailoring")
  end
end)

Test("saved progress carries over from the edition with the panel", function()
  local S = Bridge({ live = { [197] = { 60, 75 } } })
  local desktop = Login({ live = { [197] = { 60, 75 } } })
  desktop.Open(197); desktop.LS.PDB().trainer = { Expert = 2 }; desktop.LS.SetTrack("mining")
  S.G.LevelSmithDB = desktop.G.LevelSmithDB
  S.Open(197)
  Eq(S.LS.PDB().trainer.Expert, 2); Eq(S.LS.PDB().skill, 60); Eq(S.Last().p.skill, 60)
end)

local function Click(b) b.scripts.OnClick(b, "LeftButton") end
local function Card(S) local c = S.LS.startCard return c:IsShown() and c.title:GetText() or nil end
-- another profession's window was looked at before, and the game's profession book is showing
local function Book(S, line)
  S.G.ProfessionsFrame = { IsShown = function() return true end, BookPage = { IsShown = function() return true end } }
  S.Open(line); S.LS.windowOpen = false; S.Refresh()
end

Test("Tyler's report: a level 7 with no Alchemy picks it, then types /ls again", function()
  for _, book in ipairs({ false, true }) do
    local S = Bridge({ live = book and { [185] = { 5, 75 } } or {}, level = 7 })
    if book then Book(S, 185) end
    local picker = S.LS.pickerFrame
    for _ = 1, 2 do
      for _, pick in ipairs({ { "alchemy", "Learn Alchemy" }, { "tailoring", "Learn Tailoring" }, { "mining", "Learn Mining" }, { "alchemy", "Learn Alchemy" } }) do
        S.Slash(""); Eq(picker:IsShown(), true, "/ls")
        S.Slash(""); Eq(picker:IsShown(), true, "/ls typed again")
        Click(picker.tiles[pick[1]]); assert(not S.LS.lastError, S.LS.lastError)
        Eq(picker:IsShown(), false, "picked"); Eq(Card(S), pick[2]); S.Refresh(); Eq(Card(S), pick[2])
      end
    end
  end
end)

Test("the card: the way to the trainer, another one, and what comes after learning", function()
  local S = Bridge({ live = {}, level = 7 })
  local c = S.LS.startCard
  S.LS.Choose("alchemy")
  local first = S.LS.state.training.trainer.name
  assert(c.body:GetText():find(first, 1, true), c.body:GetText())
  Click(c.other); local second = S.LS.state.training.trainer.name
  assert(second ~= first); assert(c.body:GetText():find(second, 1, true))
  Click(c.go); Eq(S.LS.navTarget.name, second); Eq(S.LS.nav.provider, "arrow"); Eq(Card(S), nil, "away while the arrow leads")
  Eq(S.G.LevelSmithArrow, nil, "DS Forever hides that name"); Eq(S.G.LevelSmithWayArrow:IsShown(), true)
  S.LS.NavStop(); Eq(Card(S), "Learn Alchemy")
  S.who.live = { [171] = { 1, 75 } }; S.Refresh()
  Eq(Card(S), "Alchemy guide"); assert(c.body:GetText():find("Guide", 1, true)); Eq(S.LS.CharDB().card, nil)
  S.Refresh(); Eq(Card(S), "Alchemy guide")
  Click(c.go); Eq(Card(S), nil); S.Refresh(); Eq(Card(S), nil)
end)

Test("the card stays closed once closed, and a choice brings it back", function()
  local S = Bridge({ live = {}, level = 7 })
  S.LS.Choose("alchemy"); Click(S.LS.startCard.close); S.Refresh(); Eq(Card(S), nil)
  S.LS.Choose("cooking"); Eq(Card(S), "Learn Cooking")
end)

Test("a new character is offered the picker without typing; nobody else is", function()
  local function At(who) local S = Bridge(who); S.LS.startCard.Login(); return S end
  local S = At({ live = {}, level = 7 })
  Eq(Card(S), "Learn a profession?"); Click(S.LS.startCard.go); Eq(S.LS.pickerFrame:IsShown(), true)
  Click(S.LS.startCard.close); S.Refresh(); Eq(Card(S), nil)
  Eq(Card(At({ live = {}, level = 4 })), nil); Eq(Card(At({ live = { [197] = { 60, 75 } }, level = 7 })), nil)
end)

Test("Polestar steps aside only while the card or the arrow is up, by DS Forever's own hook", function()
  local on, calls = nil, 0
  local S = Bridge({ live = {}, level = 7 }, { guideStepAside = function(owner, v) Eq(owner, "LevelSmith"); on = v; calls = calls + 1; return true end })
  S.LS.startCard.Login(); Eq(calls, 0, "the offer leaves it")
  S.LS.Choose("alchemy"); Eq(on, true); S.Refresh(); Eq(calls, 1)
  Click(S.LS.startCard.go); Eq(on, true); S.LS.NavStop(); Eq(on, true); Eq(calls, 1)
  Click(S.LS.startCard.close); Eq(on, false)
end)

Test("every button of the picker, the card and the cost comparison does something here", function()
  local S = Bridge({ live = { [197] = { 60, 75 } } })
  S.Slash(""); Eq(S.LS.pickerFrame.cog:IsShown(), false, "no settings window here")
  local n = 0
  for _, w in ipairs(S.frames) do
    if w.scripts.OnClick and w ~= S.LS.pickerFrame.cog then S.Slash(""); S.Slash("plan"); Click(w); n = n + 1; S.Refresh() end
  end
  assert(n > 15, n)
end)

print(("%d tests, %d failed"):format(count, failed))
os.exit(failed == 0 and 0 or 1)
