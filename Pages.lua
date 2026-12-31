-- The profession picker and the cost planner as pages of the desktop window (desktop only): as wide as every other page, with the
-- texts that come with the room. Picker.lua and Planner.lua are shared with DS LevelSmith, so nothing is changed in them.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min = math.floor, math.max, math.min

local SW = 640

-- Professions ---------------------------------------------------------------------------------------------------------------------
local P = LS.pickerFrame
local PAD, GAP, COLS, STEP = 16, 8, 3, 74
local TW = floor((SW - PAD * 2 - GAP * (COLS - 1)) / COLS)
P:SetWidth(SW)
P.sub:SetWidth(SW - PAD * 2); P.note:SetWidth(SW - PAD * 2 - 170); P.compare:SetWidth(150); P.compare.label:SetWidth(142); P.compare:Restyle()
do
  local col, top, row = 0, nil, 0
  for i, b in ipairs(P.tiles) do
    if i == 10 then col, row, top = 0, 0, 62 + 2 + 18 + 3 * STEP + 6 + 18 end                      -- the extra ones, under their heading
    top = top or 62 + 2 + 18
    b:SetWidth(TW)
    b.name:SetWidth(TW - 58); b.about:SetWidth(TW - 58); b.info:SetWidth(TW - 58); T.Shrink(b.about, 11, 10); b.track:SetWidth(TW - 2)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", P, "TOPLEFT", PAD + col * (TW + GAP), -(top + row * STEP))
    col = col + 1
    if col == COLS then col, row = 0, row + 1 end
  end
end
-- a style with a colour of its own keeps to it; Plain shows each profession's
local Rows = LS.PickerRows
function LS.PickerRows()
  local rows = Rows()
  if not T.IsPlain() then for _, r in pairs(rows) do r.accent = T.accent end end
  return rows
end
local PickerUpdate = LS.PickerUpdate
function LS.PickerUpdate()
  PickerUpdate()
  if not P:IsShown() then return end
  P.cog:SetShown(LS.IsNew())                                     -- afterwards the tabs lead to the settings
  for _, b in ipairs(P.tiles) do
    local r = b.row
    if r and r.skill then
      b.fill:SetWidth(max(1, (TW - 2) * min(1, r.skill / r.total)))
      if r.train and not T.Shrink(b.info, 11, 11) then                -- a language with longer words: the number says enough
        b.info:SetText(T.Paint(C.text, floor(r.skill)) .. T.Paint(C.faint, " / " .. r.total) .. T.Paint(C.gold, "  train now"))
      end
    end
  end
end
T.OnStyle(function() LS.PickerUpdate() end)

-- Costs ---------------------------------------------------------------------------------------------------------------------------
local F = LS.plannerFrame
F:SetWidth(SW)
F.title:SetText("What each profession costs")
F.sub:SetWidth(SW - 60); F.note:SetWidth(SW - 32)
F.sub:SetText("The rest of the way to 300 at today's prices, minus what you own")
F.gatherLabel:SetText("Or gather. It costs nothing, and LevelSmith shows what to gather and where.")
F.done:Hide()
for _, r in ipairs(F.rows) do
  r:SetWidth(SW - 24)
  r.name:SetWidth(300); r.info:SetWidth(300); r.cost:SetWidth(240); r.note:SetWidth(240)
end
for i, b in ipairs(F.gather) do
  b:SetWidth(floor((SW - 32 - 18) / 4)); b.label:SetWidth(b:GetWidth() - 8); b:Restyle()
end
local PlannerUpdate = LS.PlannerUpdate
function LS.PlannerUpdate()
  PlannerUpdate()
  if not F:IsShown() then return end
  local n, unpriced = 0, false
  for _, r in ipairs(F.rows) do
    local p = r:IsShown() and r.plan
    if p then n = n + 1 end
    if p and not p.done then
      unpriced = unpriced or p.unpriced > 0
      r.info:SetText((p.known and "Skill " .. floor(p.skill) .. " / " .. p.total or "Not learned yet") .. "   ·   " .. p.steps .. " steps left")
      local b = p.back
      local back = b and max(b.vendor, b.auction) or 0
      if p.priced > 0 and back > 0 then
        r.note:SetText(p.cost >= back and "If you sell what you make: " .. T.Money(p.cost - back) or "Could earn you " .. T.Money(back - p.cost))
      else
        r.note:SetText(p.unpriced > 0 and p.unpriced .. (p.unpriced == 1 and " material without a price" or " materials without a price") or "")
      end
    end
  end
  F.note:SetText(not LS.PriceSource() and "Install Auctionator and scan the auction house to compare costs: until then only vendor-sold materials have a price. LevelSmith never guesses prices."
    or unpriced and "\"At least\": some materials have no price yet. Scan the auction house with Auctionator to fill them in." or "Click a profession to follow it and see its shopping list.")
  F:SetHeight(62 + n * 40 + 62 + 10 + (F.note:GetStringHeight() or 14) + 14)
end
