-- Profession picker: what /ls opens. A tile for every profession with what it makes and how far this character is; a click starts that
-- profession's guide and keeps it on screen, learned or not (LS.Choose). The minimap icon, the grid button on the panel and the
-- minimap's add-on menu open it too.
local _, LS = ...
local T = LS.T
local C = T.C
local floor = math.floor

local COLS, TW, TH, GAP, PAD = 3, 176, 66, 8, 16
local FW = PAD * 2 + COLS * TW + (COLS - 1) * GAP
local HEAD = 62

local MAIN = { "alchemy", "blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring", "herbalism", "mining", "skinning" }
local EXTRA = { "cooking", "firstaid", "fishing" }
-- what it is in a few words, and who it goes well with
local ABOUT = {
  alchemy        = { "Potions and elixirs", "Herbalism gathers its herbs." },
  blacksmithing  = { "Weapons, metal armor", "Mining gathers its ore and stone." },
  enchanting     = { "Magic for your gear", "Tailoring makes green gear to disenchant from cloth." },
  engineering    = { "Bombs and gadgets", "Mining gathers its ore and stone." },
  leatherworking = { "Leather and mail armor", "Skinning gathers its leather." },
  tailoring      = { "Cloth armor and bags", "Needs no gathering profession: cloth drops from humanoids. Enchanting turns what you sew into dust." },
  herbalism      = { "Pick herbs", "Alchemy uses them, or sell them." },
  mining         = { "Mine ore and smelt bars", "Blacksmithing and Engineering use them, or sell them." },
  skinning       = { "Skin the beasts you kill", "Leatherworking uses the leather, or sell it." },
  cooking        = { "Food that heals", "Fishing catches many of its ingredients." },
  firstaid       = { "Bandages from cloth", "Useful for every class." },
  fishing        = { "Catch fish", "Cooking uses many of them." },
}

local F = T.Box(UIParent, "LevelSmithPickerFrame")
LS.pickerFrame = F
F:SetWidth(FW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithPickerFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 16, C.text); F.title:SetText("Choose a profession")
F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", PAD, -13)
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(FW - 90)
F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", PAD, -35)
F.sub:SetText("LevelSmith guides you from the first trainer to 300, one step at a time.")
F.close = T.IconButton(hdr, 20, "close", "Close")
F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)

F.cog = T.IconButton(hdr, 20, "cog", "Settings")
F.cog:SetPoint("RIGHT", F.close, "LEFT", -6, 0)
T.OnClick(F.cog, function() F:Hide(); LS.ToggleSettings() end)

local tiles = {}
F.tiles = tiles

local function Paint(tile)
  local r = tile.row
  if not r then return end
  local a = r.accent
  local bg = tile.hover and C.hover or C.panel
  if r.following then bg = T.Mix(bg, a, 0.16) end
  tile:SetBackdropColor(bg[1], bg[2], bg[3], 1)
  local e = (r.following and a) or (tile.hover and T.Mix(C.border, a, 0.6)) or C.line
  tile:SetBackdropBorderColor(e[1], e[2], e[3], 1)
end

local function Tile(key)
  local b = CreateFrame("Button", nil, F, "BackdropTemplate")
  b:SetSize(TW, TH)
  T.Skin(b, C.panel, C.line)
  b.key = key
  b.icon = T.Icon(b, 36); b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 9, -10)
  b.name = T.Text(b, 13, C.text); b.name:SetWordWrap(false); b.name:SetWidth(TW - 60); b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 54, -8)
  b.about = T.Text(b, 10, C.dim); b.about:SetWordWrap(false); b.about:SetWidth(TW - 60); b.about:SetPoint("TOPLEFT", b, "TOPLEFT", 54, -25)
  b.about:SetText(ABOUT[key][1])
  b.info = T.Text(b, 10, C.faint); b.info:SetWordWrap(false); b.info:SetWidth(TW - 60); b.info:SetPoint("TOPLEFT", b, "TOPLEFT", 54, -40)
  b.track = b:CreateTexture(nil, "ARTWORK"); b.track:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1); b.track:SetSize(TW - 2, 3)
  b.track:SetColorTexture(C.raised[1], C.raised[2], C.raised[3], 1)
  b.fill = b:CreateTexture(nil, "OVERLAY"); b.fill:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1); b.fill:SetSize(1, 3)
  b:SetScript("OnEnter", function(self)
    self.hover = true; Paint(self)
    local r = self.row
    if r then
      T.ShowTip(self, "ANCHOR_RIGHT", r.name, ABOUT[key][1] .. ". " .. ABOUT[key][2],
        r.skill and "Click to continue its guide." or "Click to start its guide: it begins with the way to a trainer.")
    end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; Paint(self); T.HideTip() end)
  b:SetScript("OnClick", function(self)
    T.Click(); T.HideTip()
    local ok, other = LS.Choose(self.key)
    if ok then F:Hide()
    else F.note:SetText(T.Paint(C.warn, "Close your " .. other .. " window to see the " .. LS.PROFS[self.key].name .. " guide.")) end
  end)
  tiles[#tiles + 1] = b
  tiles[key] = b
  return b
end

local y = HEAD + 2
local function Section(label, hint, keys)
  local h = T.Text(F, 10, C.faint); h:SetText(label .. T.Paint(C.dim, "   " .. hint))
  h:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -y)
  y = y + 18
  for i, key in ipairs(keys) do
    local col, row = (i - 1) % COLS, floor((i - 1) / COLS)
    Tile(key):SetPoint("TOPLEFT", F, "TOPLEFT", PAD + col * (TW + GAP), -(y + row * (TH + GAP)))
  end
  y = y + math.ceil(#keys / COLS) * (TH + GAP) + 6
end
Section("MAIN PROFESSIONS", "a character can have two", MAIN)
Section("EXTRA PROFESSIONS", "every character can have all three", EXTRA)

F.note = T.Text(F, 11, C.dim); F.note:SetWidth(FW - PAD * 2 - 130)
F.note:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -(y + 7))
F.compare = T.Button(F, 116, 26, "Compare costs")
F.compare:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -y)
F.compare.tipTitle = "Compare costs"
F.compare.tipText = "What leveling each crafting profession to 300 would cost you at today's prices."
T.OnClick(F.compare, function() F:Hide(); if not LS.plannerFrame:IsShown() then LS.TogglePlanner() end end)
F:SetHeight(y + 26 + 14)

function LS.PickerUpdate()
  if not F:IsShown() then return end
  F.note:SetText(LS.pickNote or "The guide stays on screen until you close it.")
  for key, r in pairs(LS.PickerRows()) do
    local b = tiles[key]
    if b then
      b.row = r
      b.icon:SetIcon(r.icon)
      b.icon.tex:SetDesaturated(not r.skill)
      b.icon:SetBorder(r.skill and r.accent or C.border)
      b.name:SetText(r.name)
      local s
      if not r.skill then s = T.Paint(C.faint, "Not learned yet")
      elseif r.skill >= r.total then s = T.Paint(C.good, "Finished: " .. floor(r.skill))
      else
        s = T.Paint(C.text, "Skill " .. floor(r.skill)) .. T.Paint(C.faint, " / " .. r.total)
        if r.train then s = s .. T.Paint(C.gold, "  train now") end
      end
      b.info:SetText(s)
      b.fill:SetColorTexture(r.accent[1], r.accent[2], r.accent[3], 1)
      b.fill:SetWidth(math.max(1, (TW - 2) * math.min(1, (r.skill or 0) / r.total)))
      b.fill:SetShown(r.skill ~= nil)
      Paint(b)
    end
  end
end

function LS.TogglePicker(open)                               -- open = true: only ever opens it
  if F:IsShown() then if not open then F:Hide() end return end
  F.cog:SetShown(LS.ToggleSettings ~= nil)                   -- the DS Forever edition has no settings window
  F:Show(); LS.PickerUpdate()
end

F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("pickfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)
LS.RegisterCallback(function() LS.PickerUpdate() end)      -- skill and training stay right while it is open
