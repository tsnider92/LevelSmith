-- "More": three pages of the menu (Hub.lua). Next is What next's recipe advice (the next point, other
-- recipes, farming, what to sell, writs, Merchant's Favor); Shopping is the shopping list; Gear is upgrades and enchants.
-- Switching keeps the window where it is. The panel's More button opens Next.
local _, LS = ...

local function FrameFor(tab) return (tab == "shop") and LS.shopFrame or LS.optionsFrame end
local function Mark(frame, tab) if tab ~= "shop" then frame.title:SetText(tab == "gear" and "Gear" or "Next") end end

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
-- Opening either one by itself (old commands, links) names the page too.
LS.optionsFrame:HookScript("OnShow", function(f) Mark(f, f.tab == "gear" and "gear" or "next") end)
