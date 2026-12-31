-- The first minutes: a card at the first login that starts the first guide, a hint in the picker, and one short tip at a time under
-- the panel until the first step is done. For players who are new to LevelSmith only (LevelSmithDB.welcomed says who isn't).
-- What's new: the same card, once after an update, with that version's headline changes (/ls new shows it again).
local _, LS = ...
local T = LS.T
local C = T.C

local WW = 300
local W = T.Box(UIParent, "LevelSmithWelcome")
LS.welcomeFrame = W
W:SetWidth(WW)
W:SetFrameStrata("FULLSCREEN_DIALOG")                                    -- above our own windows, whichever opens next
W:SetClampedToScreen(true)
W:EnableMouse(true)
T.Skin(W, C.bg, C.border, true)
W:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithWelcome") end

W.logo = W:CreateTexture(nil, "ARTWORK")
W.logo:SetSize(20, 20); W.logo:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -11)
W.logo:SetTexture("Interface\\AddOns\\LevelSmith\\Icon\\LevelSmith")
W.title = T.Text(W, 14, C.text); W.title:SetText("Welcome to LevelSmith")
W.title:SetPoint("TOPLEFT", W, "TOPLEFT", 42, -14)
W.close = T.IconButton(W, 20, "close", "Close")
W.close:SetPoint("TOPRIGHT", W, "TOPRIGHT", -10, -11)
T.OnClick(W.close, function() W:Hide() end)
T.CloseOnStrip(W)
W.sub = T.Text(W, 11, C.dim); W.sub:SetWidth(WW - 32)
W.sub:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -36)
-- What's new in this version: shown once to players who already had LevelSmith (new players get the welcome instead).
local NEWS = {
  version = "1.48.0",
  title = "What's new in LevelSmith",
  sub = "New this week:",
  lines = {
    { "The guide holds", "to the plan you shopped for, and tells you why each craft is on it." },
    { "One shopping list", "for all your characters: who needs what, and who already has it." },
    { "At the mailbox", "see what to send to whom, and fill in the name with one click." },
    { "Check prices", "at the auction house: one click, a few seconds, nothing bought." },
    { "Cheaper than usual", "tells you when a material your route needs is a bargain." },
    { "Poisons", "for rogues: what to brew, the cost and the way to the vendor." },
  },
}
LS.NEWS = NEWS
W.rows = {}
local function SetLines(lines)
  for i, l in ipairs(lines) do
    local fs = W.rows[i]
    if not fs then fs = T.Text(W, 11, C.text); fs:SetWidth(WW - 32); W.rows[i] = fs end
    fs:SetText(T.Paint(C.dim, l[1]) .. "   " .. l[2]); fs:Show()
  end
  for i = #lines + 1, #W.rows do W.rows[i]:SetText(""); W.rows[i]:Hide() end
end
W.ok = T.Button(W, 112, 26, "Got it", "primary")
T.OnClick(W.ok, function() W:Hide() end)
W.go = T.Button(W, 150, 26, "Choose a profession", "primary")
T.OnAccent(function() W.ok:Restyle(); W.go:Restyle() end)

local function Layout()
  local y = 36 + (W.sub:GetStringHeight() or 14) + 12
  for _, fs in ipairs(W.rows) do
    if not fs:IsShown() then break end
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -y)
    y = y + (fs:GetStringHeight() or 14) + 8
  end
  W.ok:ClearAllPoints(); W.ok:SetPoint("TOPRIGHT", W, "TOPRIGHT", -16, -(y + 3))
  W.go:ClearAllPoints(); W.go:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -(y + 3))
  W:SetHeight(y + 4 + 24 + 14)
end

-- A new player: gets the tips, and no menu before the first profession is chosen
local function Begin()
  local db = LS.DB()
  if db.welcomed then return end
  db.welcomed, db.newsSeen, db.tips = LS.version or true, NEWS.version, {}
end
function LS.IsNew() local db = LS.DB(); return not db.welcomed or type(db.tips) == "table" and not db.tips.chosen end
local Choose = LS.Choose
function LS.Choose(...)
  Begin()
  local db = LS.DB()
  if type(db.tips) == "table" then db.tips.chosen = true end
  return Choose(...)
end

-- closing either card counts as seen; a new player doesn't need this version's news
W:SetScript("OnHide", function()
  if W.mode == "news" then LS.DB().newsSeen = NEWS.version else Begin() end
end)

-- The furthest profession this character has started and not finished
local function Started()
  local best
  for _, r in pairs(LS.PickerRows()) do
    if r.skill and r.skill < r.total and (not best or r.skill > best.skill or r.skill == best.skill and r.key < best.key) then best = r end
  end
  return best
end

local function Fill(mode)
  W.mode = mode
  local start = mode == "start"
  W.go:SetShown(start)
  W.ok:SetStyle(start and "normal" or "primary")
  if not start then
    W.title:SetText(NEWS.title .. " " .. NEWS.version); W.sub:SetText(NEWS.sub); SetLines(NEWS.lines)
    W.ok:SetLabel("Got it")
    return
  end
  local r = Started()
  W.key = r and r.key
  W.title:SetText("Welcome to LevelSmith")
  W.sub:SetText("Level a profession to 300, one clear step at a time: where to learn it, what to get and what to make.")
  SetLines({})
  W.go:SetLabel(r and "Continue " .. r.name or "Choose a profession")
  W.ok:SetLabel(r and "Choose another" or "Later")
end
T.OnClick(W.go, function()
  local key = W.key
  W:Hide()
  if not (key and LS.Choose(key)) then LS.TogglePicker(true) end
end)
T.OnClick(W.ok, function()
  local other, later = W.mode == "start" and W.key, W.mode == "start" and not W.key
  W:Hide()
  if other then LS.TogglePicker(true) end
  if later then LS.Say("Click LevelSmith's icon on the minimap when you want to start.") end
end)
LS.pickerFrame:HookScript("OnShow", function() if W:IsShown() then W:Hide() end end)

function LS.ShowNews()
  if W:IsShown() then W:Hide() end
  Fill("news")
  LS.PlaceCard()
end

function LS.ShowWelcome()
  if W:IsShown() then W:Hide() end
  Fill("start")
  LS.PlaceCard()
end

function LS.PlaceCard()
  Layout()
  W:ClearAllPoints()
  local f = LS.frame
  local right = f and f:IsShown() and f.GetRight and f:GetRight()
  local sw = UIParent and UIParent:GetWidth() or 1920
  local gap = T.OUT * 2 + 4
  if right and right + gap + 46 + WW <= sw then
    W:SetPoint("TOPLEFT", f, "TOPRIGHT", gap + 46, 0)
  elseif f and f:IsShown() and f.GetLeft and (f:GetLeft() or 0) >= WW + gap then
    W:SetPoint("TOPRIGHT", f, "TOPLEFT", -gap, 0)
  else
    W:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
  end
  W:Show()
end

-- At login: the start card, once per account, a few seconds in and never in a fight.
function LS.OfferStart()
  if LS.DB().welcomed then return end
  C_Timer.After(4, function()
    if LS.DB().welcomed or W:IsShown() or LS.pickerFrame:IsShown() then return end
    if InCombatLockdown and InCombatLockdown() then return LS.OfferStart() end
    LS.ShowWelcome()
  end)
end

-- The picker, for a character without a main profession: two that go well with its class
local MAIL, LEATHER, CLOTH = { "blacksmithing", "mining" }, { "leatherworking", "skinning" }, { "tailoring", "enchanting" }
local SUITS = { WARRIOR = MAIL, PALADIN = MAIL, HUNTER = LEATHER, ROGUE = LEATHER, DRUID = LEATHER, SHAMAN = LEATHER,
                PRIEST = CLOTH, MAGE = CLOTH, WARLOCK = CLOTH }
local EXTRA = { cooking = true, firstaid = true, fishing = true }
local PickerUpdate = LS.PickerUpdate
function LS.PickerUpdate()
  PickerUpdate()
  local P = LS.pickerFrame
  if not P:IsShown() then return end
  P.compare:SetShown(not LS.IsNew())
  local _, class = UnitClass("player")
  local suits = SUITS[class]
  for key, b in pairs(P.tiles) do
    if type(key) == "string" and not EXTRA[key] and b.row and (b.row.skill or b.row.following) then suits = nil end
  end
  if not suits then return end
  for _, key in ipairs(suits) do P.tiles[key].info:SetText(T.Paint(C.good, "Suits your class")) end
  P.note:SetText("Not sure? The two marked in green go well with your class.")
end

-- Tips: one line under the panel for the step the player is at. Each goes away once its step is done; the X ends them all.
local TIPS = {
  learn  = "Press Go there. An arrow and a line on your map lead you to the trainer.",
  walk   = "Follow the arrow, then talk to the trainer and learn the profession. This panel moves on by itself.",
  window = "You've learned it. Now open its window once with the button on the panel.",
  recipe = "You need this recipe first. The card says where it comes from.",
  mats   = "Click a material and the arrow leads you to someone who sells it. Farm leads you to places to gather it.",
  craft  = "You have what you need. Open the window and press Craft.",
  gather = "Gather what the card lists. The places below it fit your skill.",
  more   = "First step done. The tabs on the right have your shopping list, gear you can make and more ways to earn points.",
}
local B = T.Box(LS.frame, "LevelSmithTip")
LS.tipFrame = B
B.bare = true
T.Skin(B, C.bg, C.border, true)
B:EnableMouse(true)
B.text = T.Text(B, 11, C.text)
B.close = T.IconButton(B, 16, "close", "Close", "No more tips.")
B.close:SetPoint("TOPRIGHT", B, "TOPRIGHT", -6, -6)
T.OnClick(B.close, function() if B.key == "ask" then LS.DB().ask = false else LS.DB().tips = false end B:Hide() end)
B.tell = T.Button(B, 120, 22, "Tell us")
T.OnClick(B.tell, function() LS.DB().ask = false; B:Hide(); LS.ShowReport(true) end)
B.tell:Hide()
B:Hide()

-- Once per player, when a profession gets to 75, 150 or 225 while they play: how did the route work? Never with quiet chat.
-- LevelSmithDB.ask: the skill reached while the question is open, false once it was answered or closed.
local was = {}
local function Asking(st)
  local db, skill = LS.DB(), st.skill
  if db.ask == false or db.quiet or not st.key or type(skill) ~= "number" then return nil end
  local before = was[st.key]
  was[st.key] = skill
  if before and not db.ask then
    for _, n in ipairs({ 75, 150, 225 }) do if before < n and skill >= n and skill < n + 5 then db.ask = n end end
  end
  return db.ask
end

local function Stage(st, tips)
  if st.complete then return end
  if st.unlearned then return LS.navTarget and "walk" or "learn" end
  if st.gather then return "gather" end
  if st.capped or not st.step then return end
  local now = tostring(st.key) .. ":" .. tostring(st.stepNo)
  tips.first = tips.first or now
  if tips.first ~= now then return "more" end
  if st.peek then return "window" end
  if st.learn then return "recipe" end
  for _, m in ipairs(st.step.mats) do if m.missing > 0 then return "mats" end end
  return "craft"
end

local function TipUpdate(st)
  local tips, f = LS.DB().tips, LS.frame
  local key = type(tips) == "table" and st and Stage(st, tips)
  if key == "more" and tips.over then key = nil end
  local reached = st and Asking(st)
  if not key and reached then key = "ask" end
  if not key then B:Hide() return end
  if B.key ~= key or not B:IsShown() then
    B.key = key
    B:SetWidth(f:GetWidth())
    B.text:SetText(TIPS[key] or ("Skill %d reached. Did the route work for you?"):format(reached))
    B.close.tipText = key == "ask" and "Don't ask again." or "No more tips."
    local h = T.Place(B.text, B, 14, 10, f:GetWidth() - 14 - 28) + 20
    B.tell:SetShown(key == "ask")
    if key == "ask" then B.tell:ClearAllPoints(); B.tell:SetPoint("TOPLEFT", B, "TOPLEFT", 14, -(h - 4)); h = h + 26 end
    B:SetHeight(h)
  end
  local top, side = T.STRIP + 4, T.OUT + 4                      -- the guide's edge, its strip and its tabs reach past it
  local h, w, s = B:GetHeight() + top + 4, B:GetWidth() + side + 46, f:GetScale() or 1
  B:ClearAllPoints()
  if (f:GetBottom() or 0) >= h then B:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -side)
  elseif UIParent:GetHeight() / s - (f:GetTop() or 0) >= h then B:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, top)
  elseif UIParent:GetWidth() / s - (f:GetRight() or 0) >= w then B:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", side + 46, 0)
  else B:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", -side, 0) end
  B:Show()
end
-- the last tip stays until the panel closes
LS.frame:HookScript("OnHide", function()
  local tips = LS.DB().tips
  if B.key == "more" and type(tips) == "table" then tips.over = true end
  if B.key == "ask" and LS.DB().ask then LS.DB().ask = false end
end)

-- Called after the panel is shown: a new player's tips, or once per version its news.
function LS.MaybeWelcome()
  local db = LS.DB()
  if not db.welcomed then
    if W:IsShown() then W:Hide() end
    Begin()
  end
  if type(db.tips) == "table" then db.tips.chosen = true end
  TipUpdate(LS.state)
  -- what's new: once per version, at most once a week, and not at all with quiet chat (/ls new shows it any time)
  local now = GetServerTime and GetServerTime() or time and time() or 0
  if W:IsShown() or db.newsSeen == NEWS.version or db.quiet or now - (db.newsAt or 0) < 7 * 86400 then return end
  db.newsAt = now
  LS.ShowNews()
end
