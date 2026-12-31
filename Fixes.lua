-- Fixes to functions in files that both editions load (desktop only). DS LevelSmith has to stay as it is, so nothing is changed in the
-- shared file: here the function is replaced or wrapped after it has loaded. When a fix reaches the shared file too, it can go from here.
-- State.lua and Advisor.lua needed more than that, so desktop has its own StateDesktop.lua and AdvisorDesktop.lua.
local _, LS = ...

-- Gather.lua: the game's answer can have a seventh profession, which was never looked at.
local ListedSkill = LS.ListedSkill
function LS.ListedSkill()
  local P = LS.P
  if GetProfessions and GetProfessionInfo then
    local list = { pcall(GetProfessions) }
    for i = 2, 8 do
      if list[1] and list[i] then
        local ok, _, _, skill, cap, _, _, line = pcall(GetProfessionInfo, list[i])
        if ok and line == P.skillLine and type(skill) == "number" and skill > 0 then return skill, cap end
      end
    end
  end
  return ListedSkill()
end

-- Commands.lua: /ls advice chat offered recipes at a skill cap, where nothing gives a point until you train.
local PrintOptions = LS.PrintOptions
if PrintOptions then
  function LS.PrintOptions()
    local st = LS.state
    local t = st and st.capped and st.training
    if t and not LS.IsGather() then
      LS.Say("Train " .. t.rank .. " first. No recipe gives points at " .. t.capSkill .. " until you do.")
      return
    end
    return PrintOptions()
  end
end
