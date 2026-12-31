-- The tabs beside LevelSmith's windows (desktop only): guide, professions, shopping, gear and settings are one click apart, and the pages
-- that belong together are words along the top of the window. Each page is still its own window under the hood: it takes the place of the
-- one before it, the guide included, which comes back when you close the page.
local _, LS = ...
local T = LS.T
local C = T.C
local max = math.max
local f = LS.frame

local TW, TH, GAP, TOP = 46, 50, 7, 34
local PAGES = {
  { key = "guide",    label = "Guide",       frame = f,               tip = "What to craft now, what it needs and where to go next." },
  { key = "moves",    label = "Best move",   frame = LS.movesFrame,   tip = "What to do now: craft, sell, train, or switch character, from what you have." },
  { key = "next",     label = "Next",        frame = LS.optionsFrame, recipes = true, tip = "What to craft, farm and sell for your next points." },
  { key = "route",    label = "Route",       frame = LS.routeFrame,   recipes = true, tip = "Every step ahead, what it costs you and the skill your gold reaches." },
  { key = "picker",   label = "Professions", frame = LS.pickerFrame,  tip = "Choose the profession you want to level." },
  { key = "pair",     label = "Pair",        frame = LS.pairFrame,    tip = "Two professions side by side: what to gather for the one you craft with." },
  { key = "planner",  label = "Costs",       frame = LS.plannerFrame, tip = "What leveling each profession to 300 would cost you at today's prices." },
  { key = "paths",    label = "Specialize",  frame = LS.pathsFrame,   tip = "The paths of blacksmiths, leatherworkers and engineers: what each makes and what it asks for." },
  { key = "poisons",  label = "Poisons",     frame = LS.poisonsFrame, rogue = true, tip = "What to brew for your next points in Poisons, what it takes and who sells it." },
  { key = "shop",     label = "Shopping",    frame = LS.shopFrame,    recipes = true, tip = "The recipes to learn and the materials to buy, by skill range." },
  { key = "earn",     label = "Earn gold",   frame = LS.earnFrame,    tip = "What to make or gather and sell, by what it brings you at today's prices." },
  { key = "gear",     label = "Gear",        frame = LS.gearFrame,    tip = "Gear and enchants your professions can make for you and your alts." },
  { key = "alts",     label = "Alts",        frame = LS.altsFrame,    tip = "Gear to make here and send to your other characters, and what they can make for this one." },
  { key = "settings", label = "Settings",    frame = LS.settings,     tip = "Style, layout, size and navigation." },
}
local PAGE = {}
for _, p in ipairs(PAGES) do PAGE[p.key] = p end
local TABS = {
  { icon = "INV_Hammer_20",      "guide", "moves", "next", "route" },
  { icon = "INV_Misc_Book_09",   "picker", "pair", "planner", "paths", "poisons" },
  { icon = "INV_Misc_Bag_08",    "shop", "earn" },
  { icon = "INV_Chest_Chain_05", "gear", "alts" },
  { icon = "INV_Misc_Gear_01",   "settings" },
}
local MINH = TOP + #TABS * (TH + GAP) + 10

local R = T.Box(UIParent, "LevelSmithMenu")
LS.menu = R
R:SetSize(TW, #TABS * (TH + GAP) - GAP)
R.surface = "dark"
R:Hide()
R.items, R.tabs = {}, {}

local function Active()
  for _, p in ipairs(PAGES) do if p.frame == R.on then return p.key end end
end
local function Off(key) return PAGE[key].recipes and LS.IsGather() and not (key == "shop" and LS.ShopForAll()) or false end
local GATHER = "Gathering has nothing to craft or buy. Choose a crafting profession for this page."

-- the words on the window's top strip
local words = CreateFrame("Frame", nil, R)
words.surface = "dark"
for i, p in ipairs(PAGES) do
  local b = CreateFrame("Button", nil, words)
  b.key = p.key
  b.label = T.Text(b, 13, C.dim); b.label:SetWordWrap(false); b.label:SetPoint("CENTER", b, "CENTER", 0, 0); b.label:SetText(p.label)
  b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetHeight(2)
  b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 8, 2); b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -8, 2)
  function b:Paint()
    self.off = Off(self.key)
    local on = R.active == self.key
    T.Color(self.label, on and C.head or self.off and C.faint or self.hover and C.text or C.dim)
    self:SetAlpha(self.off and 0.5 or 1)
    local a = T.accent
    self.line:SetColorTexture(a[1], a[2], a[3], 1); self.line:SetShown(on)
  end
  b:SetScript("OnEnter", function(self) self.hover = true; self:Paint(); T.ShowTip(self, "ANCHOR_TOP", p.label, self.off and GATHER or p.tip) end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); T.HideTip() end)
  b:SetScript("OnClick", function(self) if Off(self.key) then return end; T.Click(); LS.OpenPage(self.key) end)
  R.items[i] = b
end

-- the tabs on the right edge
for i, g in ipairs(TABS) do
  local b = CreateFrame("Button", nil, R)
  b:SetSize(TW, TH); b:SetPoint("TOPLEFT", R, "TOPLEFT", 0, -(i - 1) * (TH + GAP))
  b.group = g
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(30, 30); b.icon:SetPoint("CENTER", b, "CENTER", -3, 0)
  b.icon:SetTexture("Interface\\Icons\\" .. g.icon); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  function b:Paint()
    local on = false
    for _, k in ipairs(g) do if k == R.active then on = true end end
    self.on, self.off = on, Off(g[1])
    if T.IsPlain() then
      local c = on and T.Mix(C.panel, T.accent, 0.35) or self.hover and C.hover or C.panel
      self.bg:SetTexCoord(0, 1, 0, 1); self.bg:SetColorTexture(c[1], c[2], c[3], 1)
    else T.Art(self.bg, on and "common-sidetab-selected-c60-2x" or "common-sidetab-c60-2x") end
    self.bg:SetDesaturated(LS.style == "forge" and not on)
    self.icon:SetDesaturated(self.off)
    local v = self.off and 0.45 or (on or self.hover) and 1 or 0.8
    self.icon:SetVertexColor(v, v, v, 1)
  end
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    local p = PAGE[g[1]]
    T.ShowTip(self, "ANCHOR_RIGHT", p.label, self.off and GATHER or p.tip)
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); T.HideTip() end)
  b:SetScript("OnClick", function(self) if Off(g[1]) then return end; T.Click(); LS.OpenPage(g[1]) end)
  R.tabs[i] = b
end

function LS.MenuUpdate()
  if not R:IsVisible() then return end
  R.active = Active()
  for _, b in ipairs(R.tabs) do b:Paint() end
  local group
  for _, g in ipairs(TABS) do for _, k in ipairs(g) do if k == R.active then group = g end end end
  local x = 0
  for _, b in ipairs(R.items) do
    local mine = false
    if group then for _, k in ipairs(group) do if k == b.key and (not PAGE[k].rogue or LS.IsRogue()) then mine = true end end end
    b:SetShown(mine)
    if mine then
      local w = (b.label:GetStringWidth() or 40) + 20
      b:SetSize(w, T.STRIP); b:ClearAllPoints(); b:SetPoint("LEFT", words, "LEFT", x, 0)
      x = x + w
      b:Paint()
    end
  end
  words:SetSize(max(1, x), T.STRIP)
  local w = R.on
  if w and w.cover then w.named = x > 0; w.cover.name:SetShown(not w.named) end
end

local function Leave(w) if w and w.cover then w.named = nil; w.cover.name:Show() end end
local function Attach(w)
  if R.on ~= w then Leave(R.on) end
  R.on = w
  R:SetParent(w)
  R:SetFrameStrata(w:GetFrameStrata()); R:SetFrameLevel(w:GetFrameLevel() or 1)
  words:SetFrameLevel((w.grip:GetFrameLevel() or 1) + 2)
  for _, b in ipairs(R.items) do b:SetFrameLevel((words:GetFrameLevel() or 1) + 1) end
  R:ClearAllPoints(); R:SetPoint("TOPLEFT", w, "TOPRIGHT", T.OUT - 1, -TOP)
  words:ClearAllPoints(); words:SetPoint("CENTER", w.grip, "CENTER", 0, 0)
  R:Show()
  LS.MenuUpdate()
end
-- Where the tabs belong now: at the page that is open, else at the guide. First a profession, then everything else; and the small view
-- stays small.
function LS.MenuPlace()
  local on
  for _, p in ipairs(PAGES) do if p.frame ~= f and p.frame:IsShown() then on = p.frame end end
  if not on and f.layoutMode and f.layoutMode ~= "compact" then on = f end
  if on and not LS.IsNew() then Attach(on) else Leave(R.on); R.on = nil; R:Hide() end
end

-- The guide gives its place to a page (LS.covered) and takes it back when the page closes or is dragged away.
local function Uncover()
  if not LS.covered then return end
  LS.covered = nil
  LS.lastSig = nil
  LS.DoRefresh()
end

-- Opens a page where the last one is.
function LS.OpenPage(key)
  if key == "guide" then
    local was = LS.covered
    LS.CloseWindows(); LS.settings:Hide()
    if not was and not f:IsShown() and LS.prof then LS.Choose(LS.prof) end      -- docked, and no window open
    LS.MenuPlace()
    return
  end
  local from = R:IsVisible() and R.on
  if from and PAGE[key].frame == from then return end
  local l, t
  if from and from ~= f then l, t = from:GetLeft(), from:GetTop() end
  LS.moving = LS.covered or true                               -- pages closing now make way for the next one
  local to = PAGE[key].frame
  if key == "picker" then LS.TogglePicker(true)
  elseif key == "planner" then if not to:IsShown() then LS.TogglePlanner() end
  elseif key == "route" then LS.ToggleRoute(true)
  elseif key == "pair" then LS.TogglePair(true)
  elseif key == "moves" then LS.ToggleMoves(true)
  elseif key == "gear" then LS.ToggleGear(true)
  elseif key == "paths" then LS.TogglePaths(true)
  elseif key == "poisons" then LS.TogglePoisons(true)
  elseif key == "earn" then LS.ToggleEarn(true)
  elseif key == "alts" then LS.ToggleAlts(true)
  elseif key == "settings" then LS.ToggleSettings(true)
  else LS.ShowMore(key) end
  LS.moving = nil
  if to:IsShown() then
    if LS.covered then LS.covered = to end
    if from then to:SetScale(from:GetScale()) end
    if l and t then to:ClearAllPoints(); to:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t) end
  end
  LS.MenuPlace()
end

-- A page that opens while the guide shows takes the guide's place
local function Cover(w)
  if LS.IsNew() or not f:IsShown() or f.layoutMode == "compact" then return end
  local l, t = f:GetLeft(), f:GetTop()
  if not (l and t) then return end
  LS.covered = w
  w:SetScale(f:GetScale())
  f:Hide()
  w:ClearAllPoints(); w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
end

for _, p in ipairs(PAGES) do
  local w = p.frame
  w:SetClampRectInsets(-T.OUT, T.OUT + TW, T.STRIP, -T.OUT)    -- the tabs stay on the screen too
  if w ~= f then
    w:HookScript("OnShow", function() w:SetScale(LS.DB().scale or 1); Cover(w); LS.MenuPlace() end)
    w:HookScript("OnHide", function()
      if LS.moving then return end
      if LS.covered == w then Uncover() end
      LS.MenuPlace()
    end)
    local move = w.StartMoving
    function w:StartMoving(...) if LS.covered == self then Uncover() end; return move(self, ...) end
    -- a page is never shorter than the tabs beside it
    local set = w.SetHeight
    function w:SetHeight(h) set(self, max(h, MINH)) end
    if w:GetHeight() > 0 then w:SetHeight(w:GetHeight()) end
    if w.close then T.CloseOnStrip(w) end
  end
end
LS.RegisterCallback(LS.MenuUpdate)
T.OnAccent(LS.MenuUpdate); T.OnStyle(LS.MenuUpdate)
