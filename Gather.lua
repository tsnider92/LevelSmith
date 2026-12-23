-- Gathering professions (Mining, Herbalism, Skinning, Fishing): works out the same kind of state the craft card gets, from
-- GatherRoutes.lua and your skill. Also here: keeping the panel on screen with no profession window open, for the profession chosen in
-- the picker (/ls), with "Keep on screen", or with /ls prof mining. Draws nothing (UI.lua does).
local _, LS = ...
local TS = C_TradeSkillUI
local Safe = LS.Safe
local floor, max, min = math.floor, math.max, math.min

function LS.IsGather(key) local P = LS.PROFS[key or LS.prof]; return P and P.gather ~= nil or false end

-- Crafting-only commands and windows: says so and returns true while a gathering profession is followed.
function LS.NoRecipes()
  if not LS.IsGather() then return false end
  LS.Say(LS.PROFNAME .. " is gathered in the world, so there is nothing to craft, buy or check. The card says what to gather and where.")
  return true
end

-- Following a profession with no window open (saved as "gather": only gathering ones could be followed at first). One character's choice, not the account's.
local function Store() return LS.CharDB and LS.CharDB() or LS.DB() end
function LS.TrackKey()
  local k = Store().gather
  if k and LS.PROFS[k] then return k end
end
function LS.SetTrack(key) Store().gather = key end
-- The panel is up only because of that: it floats then, whatever the layout is.
function LS.Tracking()
  return LS.TrackKey() ~= nil and not ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen)
end

-- The followed profession's skill and cap from the character's own profession and skill lists (nil when neither names it).
function LS.ListedSkill()
  local P, skill, cap = LS.P, nil, nil
  if not (skill and skill > 0) and GetProfessions and GetProfessionInfo then
    local list = { pcall(GetProfessions) }
    for i = 2, 7 do                                              -- two primary professions, archaeology, fishing, cooking, first aid
      if list[1] and list[i] then
        local t = { pcall(GetProfessionInfo, list[i]) }          -- ok, name, icon, skill, cap, abilities, offset, skill line
        if t[1] and t[8] == P.skillLine then skill, cap = t[4], t[5] end
      end
    end
  end
  if not (skill and skill > 0) and GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() or 0 do
      local n, header, _, rank, _, _, most = GetSkillLineInfo(i)
      if n == P.name and not header then skill, cap = rank, most end
    end
  end
  if skill and skill > 0 then return skill, cap end
end

-- Your skill and its cap in a gathering profession: the open window, the game's profession info, or the character's skill list.
-- nil when the game doesn't list it (not learned).
function LS.ReadGather()
  local P = LS.P
  local skill, cap
  local info = LS.ProfInfo()
  if info and LS.ProfKey(info) == LS.prof then skill, cap = info.skillLevel, info.maxSkillLevel end
  if not (skill and skill > 0) then
    local p = TS and Safe(TS.GetProfessionInfoBySkillLineID, P.skillLine)
    if type(p) == "table" then skill, cap = p.skillLevel, p.maxSkillLevel end
  end
  if not (skill and skill > 0) then skill, cap = LS.ListedSkill() end
  if not (skill and skill > 0) then LS.PDB().maxSkill = nil return nil, false end
  LS.PDB().maxSkill = (cap and cap > 0) and cap or nil
  return skill, true
end

-- The highest beast level a Skinning skill can skin: 10 up to skill 9, then a level per 10 skill to level 20, then a level per 5.
function LS.SkinLevel(skill)
  if skill < 10 then return 10 end
  if skill < 100 then return 10 + floor(skill / 10) end
  return floor(skill / 5)
end

-- The colour of a node or a smelt at your skill: { id or name, learn, yellow, green, grey }. Second value: a plain word.
local function Colour(t, skill)
  if skill < t[2] then return nil, "at " .. t[2] end
  if not t[5] then return "optimal", "now" end                     -- no colour levels known for it
  if skill < t[3] then return "optimal", "orange" elseif skill < t[4] then return "medium", "yellow"
  elseif skill < t[5] then return "easy", "green" end
  return "trivial", "grey"
end
LS.GatherColour = Colour

-- Is a tracking spell (Find Minerals, Find Herbs) off? Only true when the game lists it and says it isn't active.
local function TrackingOff(spell, name)
  local M = C_Minimap
  if not (spell and M and M.GetNumTrackingTypes and M.GetTrackingInfo) then return false end
  for i = 1, Safe(M.GetNumTrackingTypes) or 0 do
    local t = { pcall(M.GetTrackingInfo, i) }
    if t[1] then
      local info = t[2]
      if type(info) == "table" then
        if info.spellID == spell or info.name == name then return info.active == false end
      elseif info == name then return not t[4] end                 -- name, texture, active, ...
    end
  end
  return false
end

-- The smallest lure that stops fish getting away, or the strongest one you can use.
local function Lure(P, skill, sure)
  if skill >= sure then return nil end
  local best
  for _, l in ipairs(P.lures) do
    if skill >= l[3] then
      best = l
      if skill + l[2] >= sure then break end
    end
  end
  return best
end

local function Side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f and f:lower()
end

-- The step's zones for your faction, each with your own best proven spot there, if you have one.
local function Zones(s, skill)
  local side, out, spots = Side(), {}, {}
  local ids = s.loot or {}
  for _, t in ipairs(s.targets or {}) do if skill >= t[2] then ids[#ids + 1] = t[1] end end
  for _, id in ipairs(ids) do
    for _, sp in ipairs(LS.LearnedSpots and LS.LearnedSpots(id) or {}) do
      if sp.x and sp.zone and (not spots[sp.zone] or sp.n > spots[sp.zone].n) then sp.id = id; spots[sp.zone] = sp end
    end
  end
  local here = GetZoneText and GetZoneText()
  for _, z in ipairs(s.zones) do
    if not z.side or side ~= "alliance" and side ~= "horde" or z.side == side then
      out[#out + 1] = { zone = z.zone, text = z.text, one = z.one, here = here == z.zone or nil, spot = spots[z.zone], levels = LS.ZONE_LV and LS.ZONE_LV[z.zone] }
    end
  end
  return out
end

-- The training card for a profession this character hasn't learned.
function LS.FirstRank(desc)
  local t = { rank = "Apprentice", status = "ready", minSkill = 1, capSkill = 1, minLevel = 1, level = 1, desc = desc }
  t.trainer, t.pick, t.count = LS.PickTrainer("Apprentice")
  return t
end

-- Fills st for a gathering profession. skill = nil when it isn't learned.
function LS.GatherState(st, skill)
  local P = LS.P
  st.gather, st.unlearned = P.gather, skill == nil or nil
  skill = skill or 1
  if st.unlearned then
    st.training = LS.FirstRank("The game doesn't list " .. P.name .. " for this character. Learn it from a trainer to start.")
    st.training.verb = P.gather
  elseif st.training then
    st.training.verb = P.gather
  end
  local idx
  for i, s in ipairs(P.route) do if skill < s[2] then idx = i break end end
  if not idx then st.complete = true; st.stepNo = st.stepTotal return st end
  st.stepNo = idx
  local s = P.route[idx]
  local t = st.training
  local step = { index = idx, name = s.name, from = s[1], to = s[2], points = s[2] - floor(skill), mats = {}, note = s.note, difficulty = "optimal", learned = true,
                 zones = Zones(s, skill), targets = {}, train = t and not st.unlearned and s.train or nil }
  st.step = step
  -- no points at the rank's cap until the next one is trained
  if t and not st.unlearned and skill >= t.capSkill then step.capped = true end
  local best
  for _, g in ipairs(s.targets or {}) do
    local diff, word = Colour(g, skill)
    step.targets[#step.targets + 1] = { id = g[1], name = g.name or LS.ItemName(g[1]), diff = diff, word = word }
    if diff and (not best or LS.GAIN[diff] and (LS.GAIN[best] or 0) < LS.GAIN[diff]) then best = diff end
  end
  if best then step.difficulty, step.chip = best, true end
  if P.lures then
    local want = Lure(P, skill, s.sure)
    for _, l in ipairs(P.lures) do
      if skill >= l[3] then
        step.targets[#step.targets + 1] = { id = l[1], name = LS.ItemName(l[1]) .. " +" .. l[2], have = LS.Have(l[1]), best = (want == l) or nil }
      end
    end
    if want then
      local reach = skill + want[2]
      step.advice = "Fish get away here below " .. s.sure .. " skill. Put " .. LS.ItemName(want[1]) .. " on your pole (+" .. want[2] .. " for 10 minutes)"
        .. (reach >= s.sure and " and none do." or ": fewer do.")
    end
  end
  if P.key == "skinning" then step.advice = "At " .. floor(skill) .. " you can skin beasts up to level " .. LS.SkinLevel(floor(skill)) .. "." end
  if P.smelt and not step.capped then
    step.smelt = {}
    for _, b in ipairs(P.smelt) do
      local diff, word = Colour(b, skill)
      if diff and diff ~= "trivial" then step.smelt[#step.smelt + 1] = { name = b[1], diff = diff, word = word } end
    end
  end
  if P.tool and not st.unlearned and skill < 75 and LS.Have(P.tool) == 0 then step.tool = LS.ItemName(P.tool) end
  if not st.unlearned and TrackingOff(P.track, P.trackName) then step.trackOff = P.trackName end

  for i = max(1, min(idx - 1, #P.route - 2)), min(#P.route, idx + 3) do
    local r = P.route[i]
    local zones = {}
    for _, z in ipairs(Zones(r, skill)) do zones[#zones + 1] = z.zone end
    st.ladder[#st.ladder + 1] = { range = r[1] .. "-" .. r[2], from = r[1], to = r[2], name = r.name, train = r.train and true or nil,
      status = (i < idx) and "done" or ((i == idx) and "now" or "next"),
      tip = "Skill " .. r[1] .. " to " .. r[2] .. ". Where: " .. table.concat(zones, ", ") .. "." .. (r.train and (" " .. r.train) or "") }
  end
  return st
end

-- Walk to your own proven spot in a zone on the card.
function LS.GoZone(z)
  local s = z and z.spot
  if not s then
    if z then LS.Say("no spot of yours in " .. z.zone .. " yet. Gather there a few times and a click takes you back to where it went best.") end
    return false
  end
  LS.NavTo({ name = LS.ItemName(s.id), zone = s.zone .. ((s.sub and s.sub ~= "") and (", " .. s.sub) or ""), map = s.map, x = s.x * 100, y = s.y * 100,
             title = LS.ItemName(s.id) .. " (LevelSmith)" })
  return true
end

-- Show a profession's guide and keep it on screen, learned or not. False and the other profession's name when that one's window is
-- open: the guide follows the open window, and the chosen one shows when it closes.
function LS.Choose(key)
  LS.SetTrack(key)
  LS.CharDB().active = key
  LS.DB().hidden = false
  local open = ((LS.OpenWindowFrame and LS.OpenWindowFrame()) or LS.windowOpen) and LS.ProfKey(LS.ProfInfo())
  if open and open ~= key then LS.Refresh() return false, LS.PROFS[open].name end
  LS.SetProfession(key)
  LS.Refresh()
  return true
end

-- Follow a profession on screen, or stop (nil).
function LS.Track(key)
  LS.SetTrack(key)
  if key then
    LS.DB().hidden = false
    LS.Say("following " .. LS.PROFS[key].name .. ". The panel stays on screen; its X closes it.")
  end
  LS.Refresh()
end

-- What changes the card while you gather, beside skill and bags (Main.lua listens to those).
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "MINIMAP_UPDATE_TRACKING" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() if LS.TrackKey() and LS.frame and LS.frame:IsShown() then LS.Refresh() end end)
