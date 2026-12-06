-- First-run welcome: a short card beside the panel the first time it appears, saying what each part does. Shown once per account;
-- closing it in any way (Got it, the X, Esc) counts as seen. /ls welcome shows it again.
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
  { "CRAFT NOW", "what to make next, how many, and the materials you still need after your bags and bank. Click the recipe to show it." },
  { "TRAINING", "lights up when your next rank is ready. Go there walks you to the trainer." },
  { "ROUTE", "checked against your own game when you open a profession, so you know the steps fit your realm." },
  { "Options", "every recipe you know that still gives points, by cost per point or profit. Pick one, or let LevelSmith use the cheapest." },
  { "Shopping list", "everything left to buy for the route, at real prices: Auctionator's, and what vendors you visit ask." },
  { "Planner", "what each profession costs to 300 at today's prices, cheapest first (Settings or /ls plan)." },
  { "Settings", "the sliders icon at the top. Right-click the panel for the compact view." },
}
W.rows = {}
for i, l in ipairs(LINES) do
  local fs = T.Text(W, 11, C.text); fs:SetWidth(WW - 32)
  fs:SetText(T.Paint(C.dim, l[1]) .. "   " .. l[2])
  W.rows[i] = fs
end
W.ok = T.Button(W, 96, 24, "Got it", "primary")
T.OnClick(W.ok, function() W:Hide() end)
T.OnAccent(function() W.ok:Restyle() end)

local function Layout()
  local y = 36 + (W.sub:GetStringHeight() or 14) + 12
  for _, fs in ipairs(W.rows) do
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", W, "TOPLEFT", 16, -y)
    y = y + (fs:GetStringHeight() or 14) + 8
  end
  W.ok:ClearAllPoints(); W.ok:SetPoint("TOPRIGHT", W, "TOPRIGHT", -16, -(y + 4))
  W:SetHeight(y + 4 + 24 + 14)
end

W:SetScript("OnHide", function() LS.DB().welcomed = LS.version or true end)

function LS.ShowWelcome()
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

-- Called after the panel is shown: once per account.
function LS.MaybeWelcome()
  if LS.DB().welcomed or W:IsShown() then return end
  LS.ShowWelcome()
end
