-- The profession picker (/ls) and the guide it starts. Run from the repository root: lua5.1 tests/picker.lua
-- Uses the stand-in for the game in tests/gathering.lua; it checks the add-on's logic, not the real client.
local src = assert(io.open("tests/gathering.lua")):read("*a")
local head = assert(src:match("^(.-)\nlocal KEYS = "), "tests/gathering.lua has changed: its stand-in for the game isn't where it was")
local Login = assert(loadstring(head .. "\nreturn Login"))()

local count, failed = 0, 0
local function Check(what, ok, got)
  count = count + 1
  if not ok then failed = failed + 1; print("FAIL  " .. what .. ": got " .. tostring(got)) end
end
local function Is(what, got, want) Check(what, got == want, got) end
local function Click(b) b.scripts.OnClick(b) end

local CRAFTS = { alchemy = true, blacksmithing = true, cooking = true, enchanting = true, engineering = true, firstaid = true,
                 leatherworking = true, tailoring = true }

-- a new character: every tile starts its guide, which begins at a trainer of the character's own faction
for _, side in ipairs({ "Alliance", "Horde" }) do
  for key in pairs(CRAFTS) do
    local s = Login({ side = side, level = 5, live = {} })
    local LS, P = s.LS, s.LS.PROFS[key]
    local at = side .. " " .. key
    s.Slash("")
    Is(at .. ": /ls opens the picker", LS.pickerFrame:IsShown(), true)
    local says = LS.pickerFrame.tiles[key].info.text                       -- the stand-in is a mage: two suit its class
    Check(at .. ": tile", says:find((key == "tailoring" or key == "enchanting") and "Suits your class" or "Not learned", 1, true), says)
    Click(LS.pickerFrame.tiles[key])
    local st = s.Refresh()
    Is(at .. ": picker closes", LS.pickerFrame:IsShown(), false)
    Is(at .. ": guide on screen", LS.frame:IsShown(), true)
    Is(at .. ": its guide", st.key, key)
    Is(at .. ": not learned", st.unlearned, true)
    Is(at .. ": card", LS.ui.training.label.text, "START HERE")
    local t = st.training
    Is(at .. ": first rank", t.rank, "Apprentice")
    Check(at .. ": trainer for this side", t.trainer and (t.trainer.side == "both" or t.trainer.side == side:lower()), t.trainer and t.trainer.name)
    Check(at .. ": says what to bring", LS.ui.training.after[2].text:find("Bring", 1, true), LS.ui.training.after[2].text)
    Click(LS.ui.training.go)
    Is(at .. ": Go there", LS.navTarget and LS.navTarget.name, t.trainer.name)
    -- trained: the first craft
    s.who.live[P.id] = { 1, 75 }; st = s.Refresh()
    Is(at .. ": learned", st.unlearned, nil)
    Is(at .. ": its window first", LS.ui.card.label.text, "OPEN YOUR WINDOW FIRST")
    Is(at .. ": still on screen", LS.frame:IsShown(), true)
  end
end

-- the tiles show each profession's skill, the one followed, and a rank that can be learned
local s = Login({ level = 20, live = { [171] = { 60, 75 }, [182] = { 300, 300 } } })
s.Slash("")
local tiles = s.LS.pickerFrame.tiles
Is("twelve tiles", #tiles, 12)
Check("skill", tiles.alchemy.info.text:find("Skill 60", 1, true), tiles.alchemy.info.text)
Check("train now", tiles.alchemy.info.text:find("train now", 1, true), tiles.alchemy.info.text)
Check("finished", tiles.herbalism.info.text:find("Finished", 1, true), tiles.herbalism.info.text)
s.Slash(""); Is("/ls again closes it", s.LS.pickerFrame:IsShown(), false)
s.LS.Choose("alchemy"); s.Slash("")
Is("followed tile", tiles.alchemy.row.following, true)
Is("one followed", tiles.herbalism.row.following, nil)

-- the panel's X puts the guide away; the picker brings one back; a finished one says so
s.LS.Hide(); s.Refresh(); Is("closed", s.LS.frame:IsShown(), false)
Click(tiles.herbalism); Is("a finished guide still shows", s.LS.frame:IsShown(), true)

-- an open profession window keeps the guide until it closes
s = Login({ live = { [171] = { 60, 75 }, [197] = { 30, 75 } } })
s.Open(197); s.Slash(""); Click(s.LS.pickerFrame.tiles.alchemy)
Is("the window's guide stays", s.LS.state.key, "tailoring")
Is("the picker stays to say why", s.LS.pickerFrame:IsShown(), true)
Check("says which window", s.LS.pickerFrame.note.text:find("Close your Tailoring window", 1, true), s.LS.pickerFrame.note.text)
s.Open(nil); Is("then the chosen one", s.LS.state.key, "alchemy")

-- WoW Forever's profession book (K) is a page of the profession window: with it showing, no profession is open
s = Login({ live = {} })
local book, shown = { shown = true, scripts = {} }, true
function book.IsShown() return book.shown end
function book.HookScript(b, n, fn) b.scripts[n] = fn end
s.G.ProfessionsFrame = { BookPage = book, IsShown = function() return shown end, GetFrameStrata = function() return "HIGH" end,
                         GetFrameLevel = function() return 1 end, HookScript = function() end }
s.LS.HookWindows()
s.Slash(""); Click(s.LS.pickerFrame.tiles.alchemy)
Is("book open: the picker closes", s.LS.pickerFrame:IsShown(), false)
Is("book open: the guide shows", s.LS.frame:IsShown(), true)
Is("book open: the chosen guide", s.LS.state.key, "alchemy")
Is("book open: not learned", s.LS.state.unlearned, true)
Is("book open: card", s.LS.ui.training.label.text, "START HERE")
s.who.live = { [171] = { 60, 75 }, [197] = { 30, 75 } }; book.shown = false
Is("a profession opened from the book", s.Open(197).key, "tailoring")
book.shown = true; book.scripts.OnShow(); Is("back to the book: the chosen guide again", s.Refresh().key, "alchemy")
s.Slash(""); Click(s.LS.pickerFrame.tiles.tailoring)
Is("the book doesn't refuse a choice", s.LS.state.key, "tailoring")
Is("and the picker closes", s.LS.pickerFrame:IsShown(), false)

-- a window whose skill can't be read doesn't mean the profession isn't learned
s = Login({ live = {} }); s.LS.Choose("alchemy"); s.LS.windowOpen = true
Is("unreadable window", s.Refresh().unlearned, nil)

-- the first button opens the profession where the game lets add-ons do that
s = Login({ live = { [171] = { 60, 75 } } })
local opened
s.G.C_TradeSkillUI.OpenTradeSkill = function(line) opened = line; return true end
s.LS.Choose("alchemy"); Is("button", s.LS.frame.btnOpen.label.text, "Open Alchemy")
Click(s.LS.frame.btnOpen); Is("opens it", opened, 171)

-- the nearest trainer on your continent comes first (here world yards are the map's percent; every map but Stormwind's is far away)
s = Login({ live = {} })
local function V(x, y) return { GetXY = function() return x, y end } end
s.G.CreateVector2D = V
s.G.C_Map = { GetBestMapForUnit = function() return 1438 end, GetPlayerMapPosition = function() return V(0.5, 0.5) end,
  GetWorldPosFromMapPos = function(map, v) local x, y = v:GetXY(); return map == 1453 and 0 or 1, V(map + x, y) end }
s.LS.Choose("alchemy")
Is("nearest trainer", s.LS.state.training.trainer.name, "Cyndra Kindwhisper")

print(("%d checks, %d failed"):format(count, failed))
os.exit(failed == 0 and 0 or 1)
