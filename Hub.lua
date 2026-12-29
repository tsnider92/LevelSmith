-- The menu at the left of LevelSmith's windows (desktop only): professions, next, shopping, gear, costs and settings are one click
-- apart, and the next page opens where the last one was. Each page is still its own window under the hood; the menu moves along.
local _, LS = ...
local T = LS.T
local C = T.C

local RW, BH, TOP = 78, 43, 56
local ITEMS = {
  { key = "picker",   label = "Professions", icon = "INV_Misc_Book_09",      frame = LS.pickerFrame,  tip = "Choose the profession you want to level." },
  { key = "moves",    label = "Best move",   icon = "INV_Misc_Map_01",       frame = LS.movesFrame,   tip = "What to do now: craft, sell, train, or switch character, from what you have." },
  { key = "next",     label = "Next",        icon = "INV_Hammer_20",         frame = LS.optionsFrame, recipes = true, tip = "What to craft, farm and sell for your next points." },
  { key = "route",    label = "Route",       icon = "INV_Misc_Note_01",      frame = LS.routeFrame,   recipes = true, tip = "Every step ahead, what it costs you and the skill your gold reaches." },
  { key = "shop",     label = "Shopping",    icon = "INV_Misc_Bag_08",       frame = LS.shopFrame,    recipes = true, tip = "The recipes to learn and the materials to buy, by skill range." },
  { key = "pair",     label = "Pair",        icon = "Trade_Mining",          frame = LS.pairFrame,    tip = "Two professions side by side: what to gather for the one you craft with." },
  { key = "gear",     label = "Gear",        icon = "INV_Chest_Chain_05",    frame = LS.gearFrame,    tip = "Gear and enchants your professions can make for you and your alts." },
  { key = "alts",     label = "Alts",        icon = "INV_Letter_15",         frame = LS.altsFrame,    tip = "Gear to make here and send to your other characters, and what they can make for this one." },
  { key = "planner",  label = "Costs",       icon = "INV_Misc_Coin_02",      frame = LS.plannerFrame, tip = "What leveling each profession to 300 would cost you at today's prices." },
  { key = "settings", label = "Settings",    icon = "INV_Misc_Gear_01",      frame = LS.settings,     tip = "Look, layout, size and navigation." },
}
local MINH = TOP + #ITEMS * BH + 12

local R = T.Box(UIParent, "LevelSmithMenu")
LS.menu = R
R:SetSize(RW, MINH)
R:EnableMouse(true)
R:Hide()
T.Skin(R, C.bg, C.border, true)
R.logo = R:CreateTexture(nil, "ARTWORK"); R.logo:SetSize(34, 34); R.logo:SetPoint("TOP", R, "TOP", 0, -12)
R.logo:SetTexture("Interface\\AddOns\\LevelSmith\\Art\\LevelSmith")

R.items = {}
local function Active()
  local w = R.on
  for _, it in ipairs(ITEMS) do if it.frame == w then return it.key end end
end
local function Paint(b)
  local on = b.key == R.active
  local c = b.off and C.faint or ((on or b.hover) and C.text or C.dim)
  b.label:SetTextColor(c[1], c[2], c[3], 1)
  b.bg:SetColorTexture(1, 1, 1, on and 0.08 or (b.hover and not b.off and 0.05 or 0))
  b.line:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1); b.line:SetShown(on)
  b.icon:SetDesaturated(b.off and true or false)
  b.icon:SetAlpha((on or b.hover) and 1 or 0.75)
end
function LS.MenuUpdate()
  if not R:IsVisible() then return end
  R.active = Active()
  for _, b in ipairs(R.items) do b.off = b.recipes and LS.IsGather(); Paint(b) end
end

for i, it in ipairs(ITEMS) do
  local b = CreateFrame("Button", nil, R)
  b:SetSize(RW - 2, BH)
  b:SetPoint("TOPLEFT", R, "TOPLEFT", 1, -(TOP + (i - 1) * BH))
  b.key, b.recipes = it.key, it.recipes
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(1, 1, 1, 0)
  b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0); b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0); b.line:SetWidth(3)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(22, 22); b.icon:SetPoint("TOP", b, "TOP", 0, -5)
  b.icon:SetTexture("Interface\\Icons\\" .. it.icon); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.label = T.Text(b, 10, C.dim); b.label:SetJustifyH("CENTER"); b.label:SetWordWrap(false); b.label:SetWidth(RW - 6)
  b.label:SetPoint("TOP", b, "TOP", 0, -30); b.label:SetText(it.label)
  b:SetScript("OnEnter", function(self)
    self.hover = true; Paint(self)
    T.ShowTip(self, "ANCHOR_LEFT", it.label, self.off and "Gathering has nothing to craft or buy. Choose a crafting profession for this page." or it.tip)
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; Paint(self); T.HideTip() end)
  b:SetScript("OnClick", function(self) if self.off then return end; T.Click(); LS.OpenPage(self.key) end)
  R.items[i] = b
end

-- Opens a page where the last one is.
function LS.OpenPage(key)
  local from = R:IsVisible() and R.on
  if from and R.active == key then return end
  local l, t
  if from then l, t = from:GetLeft(), from:GetTop() end
  local to
  if key == "picker" then to = LS.pickerFrame; LS.TogglePicker(true)
  elseif key == "planner" then to = LS.plannerFrame; if not to:IsShown() then LS.TogglePlanner() end
  elseif key == "route" then to = LS.routeFrame; LS.ToggleRoute(true)
  elseif key == "pair" then to = LS.pairFrame; LS.TogglePair(true)
  elseif key == "moves" then to = LS.movesFrame; LS.ToggleMoves(true)
  elseif key == "gear" then to = LS.gearFrame; LS.ToggleGear(true)
  elseif key == "alts" then to = LS.altsFrame; LS.ToggleAlts(true)
  elseif key == "settings" then to = LS.settings; LS.CloseWindows(to); LS.ToggleSettings(true)
  else to = key == "shop" and LS.shopFrame or LS.optionsFrame; LS.ShowMore(key) end
  if l and t then to:ClearAllPoints(); to:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t) end
  LS.MenuUpdate()
end

local function Attach(w)
  if w == LS.settings and not w.page then return end               -- beside the panel: a small window of its own
  if LS.IsNew() then return end                                   -- first a profession, then everything else
  R.on = w
  R:SetParent(w)
  R:SetFrameStrata(w:GetFrameStrata()); R:SetFrameLevel(w:GetFrameLevel() or 1)
  R:ClearAllPoints()
  R:SetPoint("TOPRIGHT", w, "TOPLEFT", 1, 0); R:SetPoint("BOTTOMRIGHT", w, "BOTTOMLEFT", 1, 0)
  R:Show()
  LS.MenuUpdate()
end

local seen = {}
for _, it in ipairs(ITEMS) do
  local w = it.frame
  if not seen[w] then
    seen[w] = true
    if w ~= LS.settings then w:SetClampRectInsets(-RW, 0, 0, 0) end   -- the menu stays on the screen too
    w:HookScript("OnShow", Attach)
    -- a page is never shorter than the menu beside it
    local set = w.SetHeight
    function w:SetHeight(h) set(self, (self ~= LS.settings or self.page) and math.max(h, MINH) or h) end
    if w:GetHeight() > 0 then w:SetHeight(w:GetHeight()) end
  end
end
LS.RegisterCallback(LS.MenuUpdate)
T.OnAccent(LS.MenuUpdate)
