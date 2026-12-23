-- The card on the game's own screen, for what the bottom screen can't show. DS Forever's Guide tab is a page of a profession the
-- character has LEARNED: one chosen in the picker before that, or a gathering one, has no page there. So the card says what to do first,
-- with the way to the trainer; once a crafting profession is learned it says where its guide is, and is done.
-- It comes up when a profession is chosen, stays until it is closed or done (also over a relog), and is away while the arrow leads.
-- A character that knows no profession yet is offered the picker once, so nothing has to be typed to start.
-- POLESTAR steps aside on the top screen while the card or the arrow is up, through DS Forever's own hook for that
-- (WC.guideStepAside): this session only, and the player's Polestar settings are never touched.
local _, LS = ...
local T = LS.T
local C, Paint = T.C, T.Paint

-- DS Forever keeps the desktop edition's arrow off the top screen by its name. This one only comes up when the player asks for the way.
LS.arrowName, LS.navAuto = "LevelSmithWayArrow", "arrow"

local W, PAD, OFFER_LEVEL = 330, 14, 5                       -- main professions can be learned from level 5
local F = T.Box(UIParent, "LevelSmithStartCard")
LS.startCard = F
F:SetWidth(W); F:SetHeight(140)
F:SetFrameStrata("HIGH"); F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton")
T.Skin(F, C.bg, C.border, true)
F:Hide()
F:SetScript("OnDragStart", function(self) self:StartMoving() end)
F:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local l, t = self:GetLeft(), self:GetTop()
  if l and t then LS.DB().cardLeft, LS.DB().cardTop = l, t end
end)
F.bar = F:CreateTexture(nil, "ARTWORK")
F.bar:SetPoint("TOPLEFT", F, "TOPLEFT", 1, -1); F.bar:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 1, 1); F.bar:SetWidth(3)
F.icon = T.Icon(F, 38); F.icon:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -14)
F.label = T.Text(F, 11, C.gold); F.label:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + 48, -13)
F.title = T.Text(F, 16, C.text); F.title:SetWordWrap(false); F.title:SetWidth(W - PAD * 2 - 76)
F.title:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + 48, -29)
F.body = T.Text(F, 13, C.dim)
F.close = T.IconButton(F, 28, "close", "Close")
F.close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -6, -6)
F.go = T.Button(F, 10, 34, "", "primary")
F.other = T.Button(F, 10, 34, "")
F.change = T.Button(F, 10, 34, "")

local loggedIn, readyKey                                     -- readyKey: a crafting profession just learned or chosen, said once

-- runs fn with the guide's data set to [key]'s, whatever profession the bottom screen is on
local function With(key, fn)
  local was = LS.prof
  LS.SetProfession(key)
  local ok, a, b = pcall(fn)
  LS.SetProfession(was)
  if not ok then error(a, 0) end
  return a, b
end

local function Names(mats)
  local out = {}
  for _, m in ipairs(mats or {}) do
    if m.missing > 0 then out[#out + 1] = T.Commas(m.missing) .. " " .. m.name end
  end
  return table.concat(out, ", ")
end

-- what the card says about a chosen profession: { label, title, body, train = the rank to walk to a trainer for, more, done }
local function Say(key)
  return With(key, function()
    local P, name = LS.P, LS.PROFNAME
    local skill = LS.ReadSkill()
    local t = skill and LS.TrainingStatus(skill) or nil
    if not skill then t = LS.FirstRank("") end
    local who = t and t.trainer and (Paint(C.text, t.trainer.name) .. ", " .. t.trainer.zone)
    local d = { icon = P.icon, accent = P.accent, train = who and (not skill or t.status == "ready") and t.rank or nil, more = t and (t.count or 0) > 1 }
    if not skill then
      d.label, d.title = "START HERE", "Learn " .. name
      d.body = who and ("From " .. who .. ".") or "Ask a guard in a capital city for its trainer."
      local st = LS.state
      if not P.gather and st and st.key == key and st.step then
        local bring = Names(st.step.mats)
        d.body = d.body .. "\n\nThen craft " .. tostring(st.step.name) .. "." .. (bring ~= "" and (" Still to get: " .. bring .. ".") or "")
      end
      return d
    end
    local train = d.train and ("\n\n" .. Paint(C.gold, "Train " .. t.rank .. " now") .. " with " .. who .. ".") or ""
    if P.gather then
      local st = { skill = skill, total = LS.TOTAL, ladder = {}, training = t }
      LS.GatherState(st, skill)
      local s = st.step
      if st.complete or not s then
        d.label, d.title, d.body, d.done = "DONE", name .. " " .. math.floor(skill), "Nothing left to level here.", true
        return d
      end
      local zones = {}
      for i, z in ipairs(s.zones or {}) do if i <= 3 then zones[i] = z.zone end end
      d.label, d.title = "GATHER  " .. math.floor(skill) .. " / " .. LS.TOTAL, s.name
      d.body = "Until skill " .. s.to .. (#zones > 0 and (", in " .. table.concat(zones, ", ")) or "") .. "." .. train
      return d
    end
    d.label, d.title, d.done = "ON THE BOTTOM SCREEN", name .. " guide", true
    d.body = "Open Professions on the bottom screen, choose " .. name .. " and tap " .. Paint(C.text, "Guide") .. ". Or open it here: recipes, shopping list and trainers." .. train
    return d
  end)
end

local function KnowsAny()
  for _, r in pairs(LS.PickerRows()) do if r.skill then return true end end
  return false
end

-- the learned crafting profession that is furthest along, or nil
function LS.KnowsCrafting()
  local best, top
  for k, r in pairs(LS.PickerRows()) do
    if r.skill and not LS.IsGather(k) and (not top or r.skill > top or (r.skill == top and k < best)) then best, top = k, r.skill end
  end
  return best
end
-- a profession whose guide is this card: a gathering one, or one still to learn
function LS.CardFor(key) return LS.PROFS[key or ""] ~= nil and (LS.IsGather(key) or not With(key, LS.ReadSkill)) end

local function Buttons(list, y)
  local n, gap = #list, 6
  local w = math.floor((W - PAD * 2 - gap * (n - 1)) / n)
  for _, b in ipairs({ F.go, F.other, F.change }) do b:Hide() end
  for i, b in ipairs(list) do
    b[1]:SetLabel(b[2]); b[1]:SetWidth(w); b[1].label:SetWidth(w - 8); b[1]:ClearAllPoints()
    b[1]:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + (i - 1) * (w + gap), -y); b[1]:Show()
  end
end

-- Polestar's windows on the top screen, only told when it changes
local aside = false
local function StepAside(on)
  if on == aside then return end
  local WC = _G.WowCompanion
  if type(WC) ~= "table" or type(WC.guideStepAside) ~= "function" then return end
  aside = on
  pcall(WC.guideStepAside, "LevelSmith", on)
end

local function Draw(d)
  F.data = d
  F.bar:SetColorTexture(d.accent[1], d.accent[2], d.accent[3], 1)
  F.icon:SetIcon(d.icon); F.icon:SetBorder(d.accent)
  F.label:SetText(d.label); F.title:SetText(d.title); F.body:SetText(d.body)
  local y = 62 + T.Place(F.body, F, PAD, 62, W - PAD * 2) + 12
  Buttons(d.buttons, y)
  F:SetHeight(y + 34 + PAD)
  F:ClearAllPoints()
  local db = LS.DB()
  if db.cardLeft and db.cardTop then F:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.cardLeft, db.cardTop)
  else F:SetPoint("LEFT", UIParent, "LEFT", 24, 40) end
  F:Show()
end

-- Shows, updates or puts away the card (after every refresh).
function LS.CardUpdate()
  if not loggedIn then return end
  LS.NavCheck()
  local c = LS.CharDB()
  -- chosen in the picker before there was a card
  if not c.card and not c.cardOff and not readyKey then
    local k = LS.TrackKey()
    if k and not LS.IsGather(k) and not With(k, LS.ReadSkill) then c.card = k end
  end
  local key = LS.PROFS[c.card or ""] and c.card or readyKey
  local window = LS.guideWindow:IsShown()                    -- Guide.lua: says the same and more
  local leading = LS.nav.target ~= nil or window
  if key then
    local d = Say(key)
    if d.done and c.card then c.card, readyKey = nil, key end    -- said once: not again at the next login
    if leading then F:Hide() else
      d.buttons = {}
      if d.train then d.buttons[1] = { F.go, "Show the way" } end
      if d.train and d.more then d.buttons[#d.buttons + 1] = { F.other, "Other trainer" } end
      if d.done and not d.train then
        if LS.IsGather(key) then d.buttons[1] = { F.go, "Got it" }
        else d.guide = true; d.buttons[1] = { F.go, "Open the guide" }; d.buttons[2] = { F.other, "Got it" } end
      end
      d.buttons[#d.buttons + 1] = { F.change, "Change" }
      d.key = key
      Draw(d)
    end
  elseif not c.cardOff and not leading and (UnitLevel and UnitLevel("player") or 1) >= OFFER_LEVEL and not KnowsAny() then
    Draw({ label = "LEVELSMITH", title = "Learn a profession?", icon = "Interface\\AddOns\\LevelSmith\\Art\\LevelSmith", accent = T.accent,
           body = "Pick one and LevelSmith guides you from the first trainer to 300.", buttons = { { F.go, "Choose a profession" } } })
  else
    F:Hide()
  end
  StepAside(leading or (key ~= nil and F:IsShown()))
end

-- A profession was chosen: its card, whatever was closed before.
function LS.ShowCard(key)
  local c = LS.CharDB()
  c.card, c.last, c.cardOff, readyKey = key, key, nil, nil
  loggedIn = true
  if LS.nav.target then LS.NavStop() end                     -- the way to somewhere else
  if LS.guideWindow:IsShown() then                           -- chosen from the guide window: it goes on there, or here
    if not LS.CardFor(key) then c.card = nil; return LS.OpenGuide("step") end
    LS.guideWindow:Hide()
  end
  LS.CardUpdate()
end

local function Close()
  local c = LS.CharDB()
  c.card, c.cardOff, readyKey = nil, true, nil
  LS.CardUpdate()
end
LS.CloseCard = Close
T.OnClick(F.close, Close)
T.OnClick(F.change, function() LS.TogglePicker(true) end)
T.OnClick(F.other, function()
  local d = F.data
  if d and d.guide then return Close() end                   -- Got it
  if not (d and d.key and d.train) then return end
  With(d.key, function() LS.NextTrainer(d.train) end)
  LS.Refresh()
end)
T.OnClick(F.go, function()
  local d = F.data
  if not (d and d.key) then return LS.TogglePicker(true) end
  if not d.train then
    Close()
    if d.guide then LS.OpenGuide("step") end
    return
  end
  local t, name = With(d.key, function() return LS.PickTrainer(d.train), LS.PROFNAME end)
  if not t then return end
  LS.NavTo({ name = t.name, zone = t.zone, map = t.map, x = t.x, y = t.y, warn = t.warn, title = "Learn " .. d.train .. " " .. name .. ": " .. t.name }, d.train, d.key)
end)

-- the character's professions arrive a moment after entering the world: no offer before that
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
function F.Login() loggedIn = true; LS.CardUpdate() end
ev:SetScript("OnEvent", function() C_Timer.After(4, F.Login) end)
