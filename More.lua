-- "More": one window with three tabs instead of separate windows. Next is What next's recipe advice (the next point, other
-- recipes, farming, what to sell, writs, Merchant's Favor); Shopping is the shopping list; Gear is upgrades and enchants.
-- Each tab is its own frame under the hood; switching keeps the window where it is. The panel's More button opens Next.
local _, LS = ...
local T = LS.T
local C = T.C

local TABS = { { "next", "Next" }, { "shop", "Shopping" }, { "gear", "Gear" } }
local function FrameFor(tab) return (tab == "shop") and LS.shopFrame or LS.optionsFrame end

local strips = {}
local function Strip(frame)
  if strips[frame] then return strips[frame] end
  local s = { buttons = {} }
  local x = 12
  for _, t in ipairs(TABS) do
    -- on the header itself, a layer up: the header takes clicks to drag the window and would swallow them otherwise
    local hdr = (frame.title and frame.title:GetParent()) or frame
    local b = CreateFrame("Button", nil, hdr)
    b:SetFrameLevel((hdr:GetFrameLevel() or 1) + 5)
    b:RegisterForClicks("LeftButtonUp")
    b:SetSize(84, 22)
    b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -6)
    b.text = T.Text(b, 14, C.dim); b.text:SetPoint("CENTER", b, "CENTER", 0, 0); b.text:SetText(t[2])
    b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 8, 0); b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -8, 0)
    b.line:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
    b.tab = t[1]
    b:SetScript("OnClick", function(self) if T.Click then T.Click() end; LS.ShowMore(self.tab) end)
    b:SetScript("OnEnter", function(self) if self.tab ~= s.active then self.text:SetTextColor(1, 1, 1, 1) end end)
    b:SetScript("OnLeave", function(self) if self.tab ~= s.active then local c = C.dim; self.text:SetTextColor(c[1], c[2], c[3], 1) end end)
    s.buttons[#s.buttons + 1] = b
    x = x + 84
  end
  if frame.title then frame.title:Hide() end
  strips[frame] = s
  return s
end
local function Mark(frame, tab)
  local s = Strip(frame)
  s.active = tab
  for _, b in ipairs(s.buttons) do
    local on = b.tab == tab
    local c = on and C.text or C.dim
    b.text:SetTextColor(c[1], c[2], c[3], 1)
    b.line:SetShown(on)
  end
end

LS.moreTab = "next"
-- Open the More window on a tab (default: the one you used last), where the window already is.
function LS.ShowMore(tab)
  if LS.NoRecipes() then return end
  tab = tab or LS.moreTab or "next"
  local to = FrameFor(tab)
  local from
  for _, f in ipairs({ LS.optionsFrame, LS.shopFrame }) do if f and f:IsShown() and f ~= to then from = f end end
  if from then
    local l, t = from:GetLeft(), from:GetTop()
    from:Hide()
    if l and t then to:ClearAllPoints(); to:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t) end
  end
  LS.moreTab = tab
  Mark(to, tab)
  if tab == "shop" then
    if not to:IsShown() then LS.ToggleShop() else LS.ShopUpdate() end
  else
    LS.optionsFrame.tab = tab
    LS.ToggleOptions(true)
  end
end
-- The panel's More button: open on Next, or close if it's open.
function LS.ToggleMore()
  if (LS.optionsFrame and LS.optionsFrame:IsShown()) or (LS.shopFrame and LS.shopFrame:IsShown()) then
    if LS.optionsFrame then LS.optionsFrame:Hide() end
    if LS.shopFrame then LS.shopFrame:Hide() end
    return
  end
  LS.ShowMore("next")
end
-- Opening either one by itself (old commands, links) still shows the tabs.
Mark(LS.optionsFrame, "next"); Mark(LS.shopFrame, "shop")
LS.optionsFrame:HookScript("OnShow", function(f) Mark(f, f.tab == "gear" and "gear" or "next") end)
LS.shopFrame:HookScript("OnShow", function(f) Mark(f, "shop") end)
