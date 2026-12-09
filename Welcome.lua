-- First-run welcome: a short card beside the panel the first time it appears, saying what each part does. Shown once per account;
-- closing it in any way (Got it, the X, Esc) counts as seen. /ls welcome shows it again.
-- What's new: the same card, once after an update, with that version's headline changes (/ls new shows it again).
local _, LS = ...
local T = LS.T
local C = T.C

local WW = 300
local W = T.Box(UIParent, "LevelSmithWelcome")
LS.welcomeFrame = W
W:SetWidth(WW)
W:SetFrameStrata("DIALOG")
W:SetClampedToScreen(true)
W:EnableMouse(true)
T.Skin(W, C.bg, C.border, true)
W:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithWelcome") end

W.title = T.Text(W, 14, C.text); W.title:SetText("Welcome to LevelSmith")
W.title:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -14)
W.close = T.IconButton(W, 20, "close", "Close")
W.close:SetPoint("TOPRIGHT", W, "TOPRIGHT", -10, -11)
T.OnClick(W.close, function() W:Hide() end)
W.sub = T.Text(W, 11, C.dim); W.sub:SetWidth(WW - 32)
W.sub:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -36)
W.sub:SetText("Your profession, 1 to 300, one step at a time. Here's the panel in 30 seconds:")

local LINES = {
  { "CRAFT NOW", "what to make next, how many, the materials you still need after your bags and bank, and other recipes that give points. Click the recipe to show it." },
  { "TRAINING", "lights up when your next rank is ready. Go there walks you to the trainer." },
  { "ROUTE", "checked against your own game when you open a profession, so you know the steps fit your realm." },
  { "What next", "your best next point (sure points from your own materials, never green), every recipe that gives points, what to sell, and upgrades you can make." },
  { "Shopping list", "everything left to buy for the route, at real prices: Auctionator's, and what vendors you visit ask." },
  { "Planner", "what each profession costs to 300 at today's prices, cheapest first (Settings or /ls plan)." },
  { "Settings", "the sliders icon at the top. Right-click the panel for the compact view." },
}
-- What's new in this version: shown once to players who already had LevelSmith (new players get the welcome instead).
local NEWS = {
  version = "1.13.0",
  title = "New in LevelSmith",
  sub = "A few things to try on your next craft:",
  lines = {
    { "Farm instead of buying", "What next lists the materials you can farm yourself (your level and gathering skills), how, where, and what it saves. The card names the best one for its step, and the shopping list marks them farm." },
    { "Gear you can make", "with your profession window open, What next lists crafted gear that beats what you wear (armor counts now). The card's Upgrade line names the best one, and + marks recipes that are upgrades." },
    { "Other options", "under the materials on the craft card: other recipes that give points, with whether you can make them now or what they cost. Click one to craft it instead." },
    { "Sell or disenchant", "hover green, blue or purple gear: what it disenchants into, what that's worth at auction prices, and whether to sell, disenchant or vendor it." },
    { "What next", "lists every recipe that still gives points, with what each earns or costs. Show all opens the full list right in the window." },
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
SetLines(LINES)
W.ok = T.Button(W, 96, 24, "Got it", "primary")
T.OnClick(W.ok, function() W:Hide() end)
T.OnAccent(function() W.ok:Restyle() end)

local function Layout()
  local y = 36 + (W.sub:GetStringHeight() or 14) + 12
  for _, fs in ipairs(W.rows) do
    if not fs:IsShown() then break end
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -y)
    y = y + (fs:GetStringHeight() or 14) + 8
  end
  W.ok:ClearAllPoints(); W.ok:SetPoint("TOPRIGHT", W, "TOPRIGHT", -16, -(y + 4))
  W:SetHeight(y + 4 + 24 + 14)
end

-- closing either card counts as seen; a new player who saw the welcome doesn't need this version's news
W:SetScript("OnHide", function()
  local db = LS.DB()
  if W.mode == "news" then db.newsSeen = NEWS.version
  else db.welcomed = LS.version or true; db.newsSeen = NEWS.version end
end)

local function Fill(mode)
  W.mode = mode
  if mode == "news" then
    W.title:SetText(NEWS.title .. " " .. NEWS.version); W.sub:SetText(NEWS.sub); SetLines(NEWS.lines)
  else
    W.title:SetText("Welcome to LevelSmith")
    W.sub:SetText("Your profession, 1 to 300, one step at a time. Here's the panel in 30 seconds:")
    SetLines(LINES)
  end
end

function LS.ShowNews()
  if W:IsShown() then W:Hide() end
  Fill("news")
  LS.PlaceCard()
end

function LS.ShowWelcome()
  if W:IsShown() then W:Hide() end
  Fill("welcome")
  LS.PlaceCard()
end

function LS.PlaceCard()
  Layout()
  W:ClearAllPoints()
  local f = LS.frame
  local right = f and f:IsShown() and f.GetRight and f:GetRight()
  local sw = UIParent and UIParent:GetWidth() or 1920
  if right and right + 8 + WW <= sw then
    W:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
  elseif f and f:IsShown() and f.GetLeft and (f:GetLeft() or 0) >= WW + 8 then
    W:SetPoint("TOPRIGHT", f, "TOPLEFT", -8, 0)
  else
    W:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
  end
  W:Show()
end

-- Called after the panel is shown: the welcome once per account, then each version's news once.
function LS.MaybeWelcome()
  if W:IsShown() then return end
  local db = LS.DB()
  if not db.welcomed then LS.ShowWelcome()
  elseif db.newsSeen ~= NEWS.version then LS.ShowNews() end
end
