-- Skill caps, with crafting and gathering professions together. Run from the repository root: lua5.1 tests/caps.lua
-- Uses the stand-in for the game in tests/gathering.lua; it checks the add-on's logic, not the real client.
local src = assert(io.open("tests/gathering.lua")):read("*a")
local head = assert(src:match("^(.-)\nlocal KEYS = "), "tests/gathering.lua has changed: its stand-in for the game isn't where it was")
local Login = assert(loadstring(head .. "\nreturn Login"))()

local count, failed = 0, 0
local function Check(what, ok, got)
  count = count + 1
  if not ok then failed = failed + 1; print("FAIL  " .. what .. ": got " .. tostring(got)) end
end

local CRAFTS = { alchemy = true, blacksmithing = true, cooking = true, enchanting = true, engineering = true, firstaid = true,
                 leatherworking = true, tailoring = true }
for key in pairs(CRAFTS) do
  for _, side in ipairs({ "Alliance", "Horde" }) do
    for _, cap in ipairs({ 75, 150, 225 }) do
      local s = Login({ side = side })
      local line = s.LS.PROFS[key].id
      local function At(skill, max) s.who.live = { [line] = { skill, max } }; return s.Open(line) end
      local name = key .. " " .. side .. " " .. cap
      local st = At(cap, cap)
      Check(name .. " is this profession", st.key == key, st.key)
      Check(name .. " at the cap", st.capped == true, st.capped)
      Check(name .. " button", s.LS.frame.btnOpen.train == true, s.LS.frame.btnOpen.train)
      local out = s.Slash("status")
      Check(name .. " status", out:find("train first, then craft ", 1, true), out)
      Check(name .. " one below", not At(cap - 1, cap).capped, true)
      Check(name .. " once trained", not At(cap, cap + 75).capped, true)
    end
  end
end

local s = Login({}); s.who.live = { [186] = { 75, 75 } }; s.Slash("prof mining")
local out = s.Slash("status")
Check("mining status at the cap", out:find("Mining 75/300: train first, then gather ", 1, true), out)
s.At(186, 60, 75); out = s.Slash("status")
Check("mining status below the cap", out:find("Mining 60/300: gather ", 1, true), out)

-- "Next trainer": the choice survives refreshes and goes round the whole list
s = Login({ side = "Horde", level = 10, live = { [171] = { 75, 75 } } }); s.Open(171)
local function Trainer() return s.LS.state.training.trainer.name end
local first, seen, kinds = Trainer(), {}, 0
local n = s.LS.state.training.count
Check("alchemy has trainers to choose from", n > 2, n)
for _ = 1, n do
  s.LS.NextTrainer("Journeyman"); s.Refresh()
  local name = Trainer(); s.Refresh()
  Check("trainer kept after a refresh", Trainer() == name, Trainer())
  Check("Go there uses the chosen trainer", s.LS.PickTrainer("Journeyman").name == name, s.LS.PickTrainer("Journeyman").name)
  if not seen[name] then seen[name] = true; kinds = kinds + 1 end
end
Check("every trainer can be reached", kinds == n, kinds)
Check("back to the first after a full round", Trainer() == first, Trainer())

print(("%d checks, %d failed"):format(count, failed))
os.exit(failed == 0 and 0 or 1)
