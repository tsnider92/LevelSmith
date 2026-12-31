-- "Something wrong?" (desktop only): a box with what we need to know to fix a problem, ready to copy, and where to send it.
-- It never holds a character, realm or guild name. An add-on can't open a web page or copy by itself, so the text is selected for you.
local _, LS = ...
local T = LS.T
local C = T.C
local URL = "https://www.curseforge.com/wow/addons/levelsmith/comments"
local W, BOXH = 440, 150

local function Has(name)
  local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  local ok, on = pcall(f or function() end, name)
  return ok and on and true or false
end
-- Take the names of the player's character, realm and guild out of a text (an error can quote one)
local function Clean(s)
  local first, last
  if UnitName then first, last = UnitName("player") end
  local names = { first, GetRealmName and GetRealmName(), GetGuildInfo and (GetGuildInfo("player")), last }
  for i = 1, 4 do
    local n = names[i]
    if type(n) == "string" and #n > 2 then s = s:gsub(n:gsub("%p", "%%%0"), "[name]") end
  end
  return s
end

function LS.ReportText()
  local out = {}
  local function add(k, v) if v ~= nil and v ~= "" then out[#out + 1] = k .. ": " .. tostring(v) end end
  local ver, build = "?", "?"
  if GetBuildInfo then ver, build = GetBuildInfo() end
  add("LevelSmith", LS.version)
  add("Game", tostring(ver) .. " (" .. tostring(build) .. "), " .. (GetLocale and GetLocale() or "?"))
  add("Character", "level " .. tostring(UnitLevel and UnitLevel("player")) .. " " .. tostring(UnitClass and select(2, UnitClass("player")))
    .. ", " .. tostring(UnitFactionGroup and UnitFactionGroup("player")))
  local ok = pcall(function()
    if not LS.prof then add("Profession", "none") return end
    local st = LS.state
    add("Profession", LS.PROFS[LS.prof].key or LS.prof)
    add("Skill", tostring(LS.ReadSkill()) .. " of " .. tostring(LS.PDB().maxSkill))
    local s = st and st.step
    if s then add("Step", tostring(s.index) .. " (" .. tostring(s.from) .. "-" .. tostring(s.to) .. "), spell " .. tostring(s.spell) .. ", " .. tostring(s.name)) end
  end)
  if not ok then add("Profession", "can't be read") end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  add("Zone", map)
  local db = LS.DB()
  add("Layout", tostring(LS.Mode and LS.Mode()) .. ", scale " .. tostring(db.scale or "default"))
  local others = {}
  for _, n in ipairs({ "Auctionator", "TradeSkillMaster", "TomTom", "OpenMap", "ShortestPathForever", "ElvUI" }) do if Has(n) then others[#others + 1] = n end end
  add("Other add-ons", #others > 0 and table.concat(others, ", ") or "none we know")
  local err = LS.lastError and tostring(LS.lastError) or "none"
  if #err > 900 then err = err:sub(1, 900) .. "..." end
  add("Last error", Clean(err))
  return table.concat(out, "\n")
end

local F = T.Box(UIParent, "LevelSmithReport")
LS.reportFrame = F
F:SetWidth(W); F:SetPoint("CENTER", UIParent, "CENTER", 0, 60); F:SetFrameStrata("FULLSCREEN_DIALOG"); F:SetClampedToScreen(true)
F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
T.Skin(F, C.bg, C.border, true)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithReport") end
F.title = T.Text(F, 15, C.text); F.title:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -13); F.title:SetText("Something wrong?")
F.close = T.IconButton(F, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -10, -11)
T.OnClick(F.close, function() F:Hide() end)
T.CloseOnStrip(F)

-- A box whose text can be selected and copied, but not changed
local function CopyBox(height, multi)
  local box = T.Box(F)
  box:SetSize(W - 32, height); T.Skin(box, C.raised, C.border)
  local e = CreateFrame("EditBox", nil, box)
  e:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -6); e:SetSize(W - 48, height - 12)
  e:SetMultiLine(multi and true or false); e:SetAutoFocus(false); e:SetFontObject("GameFontHighlightSmall")
  T.SetFont(e, 11)
  e:SetScript("OnEscapePressed", function() F:Hide() end)
  e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  e:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  e:SetScript("OnTextChanged", function(self, user) if user then self:SetText(self.fixed or ""); self:HighlightText() end end)
  function box:Fill(s) e.fixed = s; e:SetText(s); if e.SetCursorPosition then e:SetCursorPosition(0) end end
  function box:Pick() e:SetFocus(); e:HighlightText() end
  box.edit = e
  if box.SetClipsChildren then box:SetClipsChildren(true) end
  return box
end
F.one = T.Text(F, 11, C.dim); F.one:SetWidth(W - 32)
F.one:SetText("Copy this with Ctrl+C. It has no character or realm name.")
F.text = CopyBox(BOXH, true)
F.two = T.Text(F, 11, C.dim); F.two:SetWidth(W - 32)
F.url = CopyBox(26)
F.pickText = T.Button(F, 150, 24, "Select the details", "primary")
T.OnClick(F.pickText, function() F.text:Pick() end)
F.pickUrl = T.Button(F, 150, 24, "Select the address")
T.OnClick(F.pickUrl, function() F.url:Pick() end)
T.OnAccent(function() F.pickText:Restyle() end)

-- ask = just the address, for a player who was asked how the route worked
function LS.ShowReport(ask)
  ask = ask == true
  if F:IsShown() then F:Hide() return end
  if not ask then F.text:Fill(LS.ReportText()) end
  F.url:Fill(URL)
  F.title:SetText(ask and "How was the route?" or "Something wrong?")
  F.two:SetText(ask and "Copy this address with Ctrl+C, open it in your browser and leave a comment: what worked, and what didn't?"
    or "Paste it in a comment on our CurseForge page, and say what you did and what went wrong.")
  for _, w in ipairs({ F.one, F.text, F.pickText }) do w:SetShown(not ask) end
  local y = 42
  local function put(w, h) w:ClearAllPoints(); w:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y); y = y + h end
  if not ask then put(F.one, (F.one:GetStringHeight() or 12) + 6); put(F.text, BOXH + 12) end
  put(F.two, (F.two:GetStringHeight() or 12) + 6); put(F.url, 26 + 12)
  F.pickText:ClearAllPoints(); F.pickText:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y)
  F.pickUrl:ClearAllPoints(); F.pickUrl:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -y)
  F:SetHeight(y + 24 + 16)
  F:Show()
  if ask then F.url:Pick() else F.text:Pick() end
end
LS.Cmd.report = function() LS.ShowReport() end

-- Errors: say it once each in chat, with the way to this box. Core.lua's own line points to a command and "me"; ours replaces it.
local told = {}
function LS.TellError(err)
  local line = tostring(err or "?"):match("^[^\n]*")
  if told[line] then return end
  told[line] = true
  LS.Speak()
  LS.Say("something went wrong here. Please help us fix it: type /ls report.")
end
LS.errorTold = true
local Snag = LS.OnSnag
function LS.OnSnag(...)
  LS.TellError(LS.lastError)
  if Snag then return Snag(...) end
end
