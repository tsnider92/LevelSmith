-- /ls getready: sets the screen for a vertical clip of LevelSmith and says live, at the left edge, what to do next. Not for players: it
-- is a small add-on of its own, never part of a LevelSmith release. A Short keeps the middle of a wide screen (as wide as 9/16 of its
-- height): LevelSmith's windows and the arrow go in there, the prompts stay outside. Everything it changes is put back at the end, and
-- also at a /reload, a logout or a disconnect partway.
local TICK, HOLD = 0.1, 3
local MARGIN = 0.94                                           -- how much of the kept strip a window may fill
local ZOOM = 9                                                -- yards behind the character
local CVARS = { UnitNameOwn = "0", UnitNameFriendlyPlayerName = "0", UnitNameEnemyPlayerName = "0", UnitNamePlayerGuild = "0",
  UnitNamePlayerPVPTitle = "0", UnitNameFriendlyPetName = "0", UnitNameFriendlyMinionName = "0", UnitNameFriendlyGuardianName = "0",
  chatBubbles = "0", chatBubblesParty = "0" }
local LSKEYS = { "left", "top", "scale", "mode", "nav", "hidden", "compact", "locked", "alpha", "arrowLeft", "arrowTop" }

local on                                                      -- the clip being recorded: { clip, i, ... }
local bought, looted                               -- counted by events while a clip runs

local function Num(v, or_) v = tonumber(v); return v or or_ end
local function Shown(name) local f = _G[name]; return type(f) == "table" and f.IsShown and f:IsShown() and true or false end
local function High() return UIParent:GetHeight() end
local function Strip() return High() * 9 / 16 end             -- the width the clip keeps
local function State() return LevelSmithAPI and LevelSmithAPI.GetState and LevelSmithAPI.GetState() or nil end
local function ArrowName()                                    -- where LevelSmith's arrow leads now, nil without an arrow
  local a = _G.LevelSmithArrow
  if not (a and a:IsShown()) then return nil end
  local ok, s = pcall(function() return a.sub:GetText() end)
  return ok and type(s) == "string" and s ~= "" and s or "?"
end
local function Map() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end
local function Moving()
  local ok, m = pcall(function() return (GetUnitSpeed("player") or 0) > 0 end)
  return ok and m or false
end
local function Ls(cmd) SlashCmdList.LEVELSMITH(cmd) end

-- Putting things away and back ----------------------------------------------------------------------------------------
local function GetC(n) local ok, v = pcall(C_CVar and C_CVar.GetCVar or GetCVar, n); return ok and v or nil end
local function SetC(n, v) pcall(C_CVar and C_CVar.SetCVar or SetCVar, n, v) end
local faded = {}
local function ChatAlpha(a)
  local names = { "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton" }
  for i = 1, 10 do
    for _, s in ipairs({ "", "Tab", "ButtonFrame" }) do names[#names + 1] = "ChatFrame" .. i .. s end
  end
  for _, n in ipairs(names) do
    local f = _G[n]
    if type(f) == "table" and f.SetAlpha then
      if a == 0 then
        if faded[n] == nil then faded[n] = f:GetAlpha() end
        if f:GetAlpha() > 0 then f:SetAlpha(0) end
      elseif faded[n] then f:SetAlpha(faded[n]) end
    end
  end
  if a ~= 0 then faded = {} end
end

local function Camera(yards)
  if not (GetCameraZoom and CameraZoomIn and CameraZoomOut) then return end
  local ok, d = pcall(function() return GetCameraZoom() - yards end)
  if not ok or math.abs(d) < 0.3 then return end
  if d > 0 then pcall(CameraZoomIn, d) else pcall(CameraZoomOut, -d) end
end

local placed = {}                                             -- windows with a size and place of our own: { frame = { scale, points } }
local function Place(name, scale, point, x, y)                -- x, y: in screen units, whatever the window's scale is
  local f = _G[name]
  if type(f) ~= "table" or not f.SetPoint then return end
  if not placed[name] then
    local p = { scale = f:GetScale() }
    for i = 1, f:GetNumPoints() do p[i] = { f:GetPoint(i) } end
    placed[name] = p
  end
  f:SetScale(scale)
  f:ClearAllPoints()
  f:SetPoint(point, UIParent, point, x / scale, y / scale)
end
local function PutBack()
  for name, p in pairs(placed) do
    local f = _G[name]
    f:SetScale(p.scale)
    if #p > 0 then
      f:ClearAllPoints()
      for _, q in ipairs(p) do f:SetPoint(unpack(q, 1, 5)) end
    end
  end
  placed = {}
end

local function Fit(width, most) return math.min(Strip() * MARGIN / width, most * High() / 768) end
-- where: "film" = the guide in the kept strip, "aside" = to the right of it, so that the walk can be seen
local function Stage(where)
  local db, W, H = LevelSmithDB, UIParent:GetWidth(), High()
  local f = _G.LevelSmithFrame
  if db and f then
    local s = where == "film" and Fit(f:GetWidth(), 1.25) or math.min(H / 768, ((W - Strip()) / 2 - 24) / f:GetWidth())
    db.scale = s / (f.fit or 1)
    db.left = where == "film" and (W - f:GetWidth() * s) / 2 or (W + Strip()) / 2 + 12
    db.top = H * 0.7
    LevelSmithAPI.Refresh()
  end
  on.where = where
end
local function Windows()                                      -- the others take their place when they open
  local H = High()
  local p, a, c, m = _G.LevelSmithPickerFrame, _G.LevelSmithArrow, _G.LevelSmithChoice, _G.LevelSmithBuy
  if p and p:IsShown() then Place("LevelSmithPickerFrame", Fit(p:GetWidth(), 1.25), "CENTER", 0, H * 0.04) end
  if a and a:IsShown() then Place("LevelSmithArrow", 1.1 * H / 768, "TOP", 0, -H * 0.06) end
  if c and c:IsShown() then Place("LevelSmithChoice", Fit(c:GetWidth(), 1.2), "CENTER", 0, H * 0.06) end
  if _G.LevelSmithMenu and LevelSmithMenu:IsShown() then LevelSmithMenu:Hide() end   -- hangs out of the strip; it comes back with the next window
  if m and m:IsShown() then Place("LevelSmithBuy", Fit(m:GetWidth(), 1.1), "CENTER", 0, 0) end
end

local function Save()
  local s = { cvars = {}, ls = {} }
  for n in pairs(CVARS) do s.cvars[n] = GetC(n) end
  for _, k in ipairs(LSKEYS) do local v = LevelSmithDB[k]; s.ls[k] = { v } end
  s.zoom = GetCameraZoom and Num(GetCameraZoom()) or nil
  LevelSmithGetReadyDB.saved = s
end
local function Restore(leaving)
  local s = LevelSmithGetReadyDB and LevelSmithGetReadyDB.saved
  if not s then return end
  LevelSmithGetReadyDB.saved = nil
  for n, v in pairs(s.cvars) do SetC(n, v) end
  if LevelSmithDB then for _, k in ipairs(LSKEYS) do if s.ls[k] then LevelSmithDB[k] = s.ls[k][1] end end end
  if leaving then return end
  ChatAlpha(1); PutBack()
  if s.zoom then Camera(s.zoom) end
  if LevelSmithAPI then LevelSmithAPI.Refresh() end
end

-- The prompt ----------------------------------------------------------------------------------------------------------
local P = CreateFrame("Frame", "LevelSmithGetReady", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
P:SetSize(310, 250); P:SetFrameStrata("FULLSCREEN_DIALOG"); P:SetFrameLevel(900); P:EnableMouse(true); P:Hide()
P.bg = P:CreateTexture(nil, "BACKGROUND"); P.bg:SetAllPoints(); P.bg:SetColorTexture(0.04, 0.05, 0.07, 0.96)
P.bar = P:CreateTexture(nil, "ARTWORK"); P.bar:SetPoint("TOPLEFT"); P.bar:SetPoint("TOPRIGHT"); P.bar:SetHeight(8)
local function Text(size, r, g, b)
  local t = P:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
  t:SetTextColor(r, g, b); t:SetJustifyH("LEFT"); t:SetWidth(278)
  return t
end
P.top = Text(12, 0.65, 0.68, 0.75); P.top:SetPoint("TOPLEFT", 16, -20)
P.big = Text(23, 1, 1, 1); P.big:SetPoint("TOPLEFT", P.top, "BOTTOMLEFT", 0, -8)
P.sub = Text(14, 0.82, 0.84, 0.88); P.sub:SetPoint("TOPLEFT", P.big, "BOTTOMLEFT", 0, -8)
P.next = Text(12, 0.55, 0.58, 0.65); P.next:SetPoint("TOPLEFT", P.sub, "BOTTOMLEFT", 0, -12)
local function Button(w)
  local b = CreateFrame("Button", nil, P)
  b:SetSize(w, 30)
  b.bg = b:CreateTexture(nil, "ARTWORK"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.18, 0.2, 0.26, 1)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, ""); b.text:SetTextColor(1, 1, 1); b.text:SetPoint("CENTER")
  b:Hide()
  return b
end
P.go = Button(278); P.go.bg:SetColorTexture(0.16, 0.5, 0.28, 1)
P.stop, P.again, P.skip = Button(88), Button(88), Button(88)
P.stop.text:SetText("Finish"); P.again.text:SetText("Start over"); P.skip.text:SetText("Skip step")
P.stop:SetPoint("BOTTOMLEFT", 16, 14); P.again:SetPoint("LEFT", P.stop, "RIGHT", 7, 0); P.skip:SetPoint("LEFT", P.again, "RIGHT", 7, 0)
P.go:SetPoint("BOTTOMLEFT", 16, 52)
P.picks = {}

local COLOR = { ["do"] = { 0.25, 0.75, 1 }, hold = { 1, 0.75, 0.2 }, good = { 0.3, 0.85, 0.45 }, bad = { 1, 0.3, 0.3 } }
local function Say(kind, top, big, sub, nxt)
  local c = COLOR[kind]
  P.bar:SetColorTexture(c[1], c[2], c[3], 1)
  P.top:SetText(top or ""); P.big:SetText(big or ""); P.sub:SetText(sub or ""); P.next:SetText(nxt and ("Next: " .. nxt) or "")
  local h = 20 + P.top:GetStringHeight() + 8 + P.big:GetStringHeight() + 8 + P.sub:GetStringHeight() + 12 + P.next:GetStringHeight() + 12
  P:SetHeight(h + 52 + (P.go:IsShown() and 38 or 0))
end
local function PlacePrompt()                                  -- outside the kept strip, as large as the room there allows
  local room = (UIParent:GetWidth() - Strip()) / 2 - 16
  local s = math.min(room / P:GetWidth(), 1.3 * High() / 768)
  P:SetScale(s); P:ClearAllPoints(); P:SetPoint("LEFT", UIParent, "LEFT", 8 / s, High() * 0.08 / s)
end

-- The steps -----------------------------------------------------------------------------------------------------------
-- say, sub: what to do; done(on): it happened; hold: seconds to wait after that (still = and don't move); button: what a click says;
-- enter(on): when the step starts; wrong(on): something is off, in words
local function MapOpen() return Shown("WorldMapFrame") end
local REC = { say = "Start recording", sub = "Press Shift + Command + 5, choose the full screen and click Record. Then click the button below.",
  button = "I'm recording", short = "start recording" }
local STILL = { say = "Hold still", still = HOLD, short = "hold still" }
local OPENMAP = { say = "Open your map", sub = "Press M. Leave the mouse alone.", done = MapOpen, short = "open your map" }
local LOOKMAP = { say = "Leave the map open", hold = HOLD, short = "leave it open for 3 seconds",
  enter = function() Stage("aside") end, wrong = function() return not MapOpen() and "Open the map again (M)." or nil end }
local CLOSEMAP = { say = "Close the map", sub = "Press M.", done = function() return not MapOpen() end, short = "close the map" }
local END = { say = "Stop recording", sub = "Click the stop button at the top of your Mac's screen. Then click below, and everything goes back to how it was.",
  button = "Done", good = true, short = "stop recording" }
local function Run(secs)
  return { say = "Run along the arrow", sub = "Hold the right mouse button to turn the camera slowly.", run = secs, short = "run along the arrow" }
end

local function KnowsBlacksmithing()
  local ok, yes = pcall(function()
    local list = { GetProfessions() }
    for i = 1, 6 do if list[i] then local _, _, _, _, _, _, line = GetProfessionInfo(list[i]); if line == 164 then return true end end end
    return false
  end)
  return ok and yes or false
end
local WANT = "Groum Stonebeard"
local function CheckTrainer(o)                                -- the guide's own choice, worked out here and now before anything is filmed
  o.checkAt = GetTime()
  Stage("aside")
  Ls("prof blacksmithing")
end
local function Trainer() local st = State(); return st and st.training and st.training.trainer and st.training.trainer.name or nil end
local SPOT = { say = "Stand in Ironforge's gateway", sub = "Face into the city. Your map has to say Ironforge, not Dun Morogh.", short = "stand in the gateway",
  done = function() return Map() == 1455 and not Moving() end,
  wrong = function() return KnowsBlacksmithing() and "This character already knows Blacksmithing. Use one that doesn't." or nil end }
local CHECK = { say = "Checking the trainer", sub = "A few seconds. Stay where you are.", short = "a quick check", enter = CheckTrainer, quiet = true,
  done = function(o) return GetTime() - o.checkAt > 4 and Trainer() == WANT end,
  wrong = function(o)
    local t = GetTime() - o.checkAt > 12 and Trainer()
    if t == false or t == WANT then return nil end
    return "LevelSmith leads to " .. (t or "nobody") .. " from here, not to " .. WANT .. ". Move further into the gateway and click Start over."
  end,
  leave = function() Ls("hide") end }
local AIM = { say = "Set your camera", sub = "Hold the right mouse button and turn until you look straight into the city, a little from above.",
  button = "Looks good", short = "set your camera" }
local PICK = { say = "Click Blacksmithing", sub = "Move the mouse slowly. Wait a second before you click.", short = "click Blacksmithing",
  enter = function() Stage("film"); if not Shown("LevelSmithPickerFrame") then LevelSmithAPI.OpenPicker() end end,
  done = function() return not Shown("LevelSmithPickerFrame") and Shown("LevelSmithFrame") end }
local WAIT = { say = "Wait a second", hold = 1.5, short = "wait a second" }
local GO = { say = "Click Go there", sub = "It's the big button on the card. Move the mouse slowly.", short = "click Go there",
  done = function() return ArrowName() ~= nil end }
local function Led()                                          -- the arrow has to lead to the trainer the clip is about
  local n = ArrowName()
  return n and n ~= "?" and not n:find(WANT, 1, true) and "The arrow says " .. n .. ", not " .. WANT .. ". Stop recording and tell Claude." or nil
end
local FIRSTMAP = {}; for k, v in pairs(OPENMAP) do FIRSTMAP[k] = v end; FIRSTMAP.wrong = Led

local CLIPS = {
  { name = "Test take", about = "25 seconds, Ironforge",
    SPOT, CHECK, AIM, REC, STILL, PICK, WAIT, GO, FIRSTMAP, LOOKMAP, CLOSEMAP, Run(10), STILL, END },
  { name = "Where's the trainer?", about = "The whole run to the Great Forge",
    SPOT, CHECK, AIM, REC, STILL, PICK, WAIT, GO, FIRSTMAP, LOOKMAP, CLOSEMAP,
    { say = "Run to the trainer", sub = "Follow the arrow all the way. Don't stop.", short = "run to the trainer", done = function() return ArrowName() == nil end },
    { say = "Talk to " .. WANT, sub = "Right-click the trainer.", short = "talk to the trainer", enter = function(o) o.atTrainer = nil end,
      done = function(o) return o.atTrainer or Shown("ClassTrainerFrame") or KnowsBlacksmithing() end },
    { say = "Learn Blacksmithing", sub = "Move the mouse slowly, then click Train.", short = "learn Blacksmithing",
      done = function() return KnowsBlacksmithing() end },
    { say = "Close the trainer's window", sub = "LevelSmith now shows your first craft.", short = "close the window",
      enter = function() Stage("film") end, done = function() return not Shown("ClassTrainerFrame") end },
    STILL, END },
  { name = "Where do I buy this?", about = "Alt-click a material, then buy it",
    { say = "Open a profession window", sub = "Pick a recipe with a material that a vendor sells, such as Empty Vial. Be in a town, a short walk from the vendor.",
      short = "open a profession window", done = function() return LevelSmithAPI.WindowOpen and LevelSmithAPI.WindowOpen() end },
    REC, STILL,
    { say = "Alt-click the material", sub = "Point at it for a second first, so the tooltip shows.", short = "Alt-click the material",
      done = function() return ArrowName() ~= nil end },
    { say = "Close the window", sub = "Press Escape.", short = "close the window", done = function() return not LevelSmithAPI.WindowOpen() end },
    { say = "Run to the vendor", sub = "Follow the arrow and open the vendor.", short = "run to the vendor", enter = function() Stage("aside") end,
      done = function() return Shown("MerchantFrame") end },
    { say = "Buy it", sub = "Move the mouse slowly.", short = "buy it", enter = function() bought = false end, done = function() return bought end },
    { say = "Close the vendor", sub = "Press Escape.", short = "close the vendor", done = function() return not Shown("MerchantFrame") end },
    STILL, END },
  { name = "Where do I farm this?", about = "Press Farm, then gather two",
    { say = "Show a material you can farm", sub = "Open your profession window, so LevelSmith shows a material with a Farm button. Be in or near the zone.",
      short = "show the material", done = function() return Shown("LevelSmithFrame") end, enter = function() Stage("film") end },
    REC, STILL,
    { say = "Click Farm", sub = "It's next to the material.", short = "click Farm", done = function() return ArrowName() ~= nil end },
    { say = "Close the profession window", sub = "Press Escape.", short = "close the window", done = function() return not LevelSmithAPI.WindowOpen() end },
    OPENMAP, LOOKMAP, CLOSEMAP,
    { say = "Gather two things", sub = "Follow the loop. This moves on after the second one.", short = "gather two things", enter = function() looted = 0 end,
      done = function() return (looted or 0) >= 2 end },
    STILL, END },
}

local Next
local function Enter()
  local s = on.clip[on.i]
  on.t, on.still, on.ran, on.told = 0, 0, 0, nil
  if s.button then P.go.text:SetText(s.button); P.go:Show() else P.go:Hide() end
  if s.enter then s.enter(on) end
end
local function Stop()
  on = nil
  Restore()
  P:Hide()
end
function Next()
  local s = on.clip[on.i]
  if s.leave then s.leave(on) end
  on.i = on.i + 1
  if on.i > #on.clip then Stop() return end
  Enter()
end

local function Tick(dt)
  local s = on.clip[on.i]
  ChatAlpha(0); Windows()
  on.t = on.t + dt
  local n, nxt = "Step " .. on.i .. " of " .. #on.clip .. "   " .. on.clip.name, on.clip[on.i + 1] and on.clip[on.i + 1].short
  local bad = s.wrong and s.wrong(on)
  if bad then on.t = 0; Say("bad", n, "Something's off", bad, nil) return end
  if s.still then
    on.still = Moving() and 0 or on.still + dt
    if on.still >= s.still then Next() return end
    Say("hold", n, s.say .. "  " .. math.ceil(s.still - on.still), "Hands off the mouse.", nxt)
  elseif s.hold then
    if on.t >= s.hold then Next() return end
    Say("hold", n, s.say .. "  " .. math.ceil(s.hold - on.t), s.sub, nxt)
  elseif s.run then
    if Moving() then on.ran = on.ran + dt end
    if on.ran >= s.run or on.ran > 1 and not ArrowName() then Next() return end
    Say("do", n, s.say .. "  " .. math.ceil(s.run - on.ran), s.sub, nxt)
  else
    if s.done and s.done(on) then Next() return end
    Say(s.good and "good" or s.quiet and "hold" or "do", n, s.say, s.sub, nxt)
  end
end
P:SetScript("OnUpdate", function(self, dt)
  self.t = (self.t or 0) + dt
  if self.t < TICK then return end
  local d = self.t; self.t = 0
  if on then
    local ok, err = pcall(Tick, d)
    if not ok then LevelSmithGetReadyDB.error = tostring(err); Say("bad", "", "The helper hit an error", tostring(err) .. "\n\nSend Claude a picture of this.", nil) end
  end
end)

local function Begin(i)                                       -- after a fresh /reload
  local clip = CLIPS[i]
  if not clip then return end
  Save()
  on = { clip = clip, i = 1 }
  bought, looted = false, 0
  for n, v in pairs(CVARS) do if GetC(n) ~= nil then SetC(n, v) end end
  local db = LevelSmithDB
  db.mode, db.nav, db.hidden, db.compact, db.locked, db.alpha = "dock", "arrow", false, false, false, 1
  if clip[1] ~= SPOT then db.mode = "float" end               -- beside the profession window it would leave the strip
  if CloseAllBags then pcall(CloseAllBags) end
  if SetView then pcall(SetView, 2) end                       -- behind the character
  C_Timer.After(1, function() if on then Camera(ZOOM) end end)
  Stage(clip[1] == SPOT and "aside" or "film")
  for _, b in ipairs(P.picks) do b:Hide() end
  P.stop:Show(); P.again:Show(); P.skip:Show()
  PlacePrompt(); P:Show(); Enter()
end

local function Choose(i)                                      -- a click: the reload makes LevelSmith forget the trainers it chose earlier
  LevelSmithGetReadyDB.start = i
  ReloadUI()
end
local function Menu()
  P.go:Hide(); P.stop:Show(); P.again:Hide(); P.skip:Hide()
  for i, c in ipairs(CLIPS) do
    local b = P.picks[i]
    if not b then
      b = Button(278); P.picks[i] = b
      b:SetPoint("BOTTOMLEFT", 16, 52 + (#CLIPS - i) * 36)
      b.text:SetText(c.name)
      b:SetScript("OnClick", function() Choose(i) end)
    end
    b:Show()
  end
  PlacePrompt(); P:Show()
  Say("do", "Get ready to record", "Which clip?", "The screen reloads once, then the steps start here.", nil)
  P:SetHeight(P:GetHeight() + #CLIPS * 36)
end

P.go:SetScript("OnClick", function() if on then Next() end end)
P.skip:SetScript("OnClick", function() if on then Next() end end)
P.stop:SetScript("OnClick", function() if on then Stop() else P:Hide() end end)
P.again:SetScript("OnClick", function()
  if not on then return end
  for i, c in ipairs(CLIPS) do if c == on.clip then Choose(i) return end end
end)

local slash = SlashCmdList.LEVELSMITH
SlashCmdList.LEVELSMITH = function(msg, ...)
  if (msg or ""):lower():match("^%s*get%s*ready%s*$") then
    if on then Stop()
    elseif InCombatLockdown and InCombatLockdown() then print("|cff9fb4ff[LevelSmith]|r leave combat first, then type /ls getready.")
    else Menu() end
    return
  end
  return slash(msg, ...)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "TRAINER_SHOW", "PLAYER_MONEY", "LOOT_OPENED" }) do pcall(ev.RegisterEvent, ev, e) end
local money
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then
    LevelSmithGetReadyDB = LevelSmithGetReadyDB or {}
    Restore(true)                                             -- left over from a crash
  elseif e == "PLAYER_ENTERING_WORLD" then
    local i = LevelSmithGetReadyDB and LevelSmithGetReadyDB.start
    if not i then return end
    LevelSmithGetReadyDB.start = nil
    C_Timer.After(2, function() Begin(i) end)
  elseif e == "PLAYER_LOGOUT" then Restore(true)
  elseif not on then return
  elseif e == "TRAINER_SHOW" then on.atTrainer = true
  elseif e == "PLAYER_MONEY" then
    local now = GetMoney()
    if money and now < money and Shown("MerchantFrame") then bought = true end
    money = now
  elseif e == "LOOT_OPENED" then looted = (looted or 0) + 1 end
end)
