-- Pair (desktop only): two professions side by side. For a gathering profession and the crafting one it feeds, what to gather for each
-- skill range, whether your gathering skill is high enough for it, and which of the two to level first.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max = math.floor, math.max

LS.PAIRS = { { "mining", "blacksmithing" }, { "mining", "engineering" }, { "herbalism", "alchemy" }, { "skinning", "leatherworking" }, { "fishing", "cooking" } }
local FROM = { ore = "mining", stone = "mining", bar = "mining", gem = "mining", herb = "herbalism", skin = "skinning", fish = "fishing" }

-- What it works out ---------------------------------------------------------------------------------------------------------------
-- the gathering skill a material needs (nil = the guide doesn't know)
local function Need(id, f)
  if f.kind == "fish" then                                         -- the skill from which the Fishing guide sends you to its waters
    for _, s in ipairs(LS.PROFS.fishing.route) do for _, l in ipairs(s.loot or {}) do if l == id then return s[1] end end end
    return nil
  end
  if f.kind == "gem" then return nil end
  if f.kind == "skin" then
    local lo = f.lo or 1
    return lo <= 10 and 1 or lo <= 20 and (lo - 10) * 10 or lo * 5
  end
  return f.skill
end

local function SkillOf(key)
  local keep = LS.prof
  LS.SetProfession(key)
  local skill = LS.ReadSkill()
  LS.SetProfession(keep)
  return skill and floor(skill)
end

-- The pair for this character: the one chosen here, else the one it has learned, else one with the profession on screen.
function LS.DefaultPair()
  local saved = LS.CharDB().pair
  if LS.PAIRS[saved or 0] then return saved end
  local best, score = 1, -1
  for i, p in ipairs(LS.PAIRS) do
    local s = (SkillOf(p[1]) and 2 or 0) + (SkillOf(p[2]) and 2 or 0) + ((LS.prof == p[1] or LS.prof == p[2]) and 1 or 0)
    if s > score then best, score = i, s end
  end
  return best
end

-- Everything the page shows for pair i in range r (default: the range the crafting skill is in).
-- { gather=, craft= keys, gskill, cskill (nil = not learned), range, past, list = { { id, name, missing, need, ok, gem } }, need = the
--   highest gathering skill the list asks for, short = names above your skill, others = materials that come from elsewhere }
function LS.PairPlan(i, r)
  local p = LS.PAIRS[i]
  local out = { gather = p[1], craft = p[2], gskill = SkillOf(p[1]), cskill = SkillOf(p[2]), list = {}, short = {}, need = 1, others = 0 }
  out.range = r or LS.RangeOf(out.cskill or 1)
  local list, from, to = LS.ShopRange(out.range, p[2])
  out.from, out.to = from, to
  if not list then out.past = true return out end
  for _, e in ipairs(list) do
    local f = LS.FARM[e.id]
    if f and FROM[f.kind or ""] == p[1] then
      local need = Need(e.id, f)
      local row = { id = e.id, name = e.name, missing = e.missing, need = need, gem = f.kind == "gem" or nil }
      row.ok = out.gskill ~= nil and out.gskill >= (need or 1)
      out.list[#out.list + 1] = row
      out.need = max(out.need, need or 1)
    else out.others = out.others + 1 end
  end
  table.sort(out.list, function(a, b)
    if (a.gem or false) ~= (b.gem or false) then return not a.gem end
    if (a.need or 1) ~= (b.need or 1) then return (a.need or 1) < (b.need or 1) end
    return a.name < b.name
  end)
  for _, e in ipairs(out.list) do if not e.ok and not e.gem then out.short[#out.short + 1] = e.name end end
  return out
end

-- The window ----------------------------------------------------------------------------------------------------------------------
local SW, HEAD, ROWH, ROWS = 440, 130, 26, 10
local F = T.Box(UIParent, "LevelSmithPairFrame")
LS.pairFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithPairFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(50)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13)
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)

F.pairs = {}
local PW = floor((SW - 32 - (#LS.PAIRS - 1) * 6) / #LS.PAIRS)
for i, p in ipairs(LS.PAIRS) do
  local b = T.Button(F, PW, 32, "", "seg")
  b:SetPoint("TOPLEFT", F, "TOPLEFT", 16 + (i - 1) * (PW + 6), -56)
  for n = 1, 2 do
    local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(22, 22); t:SetPoint("CENTER", b, "CENTER", n == 1 and -14 or 14, 0)
    t:SetTexture(LS.PROFS[p[n]].icon); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
  b.tipTitle = LS.PROFS[p[1]].name .. " + " .. LS.PROFS[p[2]].name
  T.OnClick(b, function() LS.CharDB().pair = i; F.pair, F.range = i, nil; LS.PairUpdate() end)
  F.pairs[i] = b
end
F.scope = T.Segmented(F, { "1-75", "75-150", "150-225", "225-300" }, SW - 32, 22, function(i) F.range = i; LS.PairUpdate() end)
F.scope:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -96)
F.rule = T.Hairline(F); F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

-- which one to level first
F.bar = F:CreateTexture(nil, "ARTWORK"); F.bar:SetWidth(3)
F.verdict = T.Text(F, 14, C.text); F.verdict:SetWidth(SW - 56)
F.why = T.Text(F, 11, C.dim); F.why:SetWidth(SW - 56)
F.label = T.Text(F, 10, C.faint)

F.rows = {}
for i = 1, ROWS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.icon = T.Icon(r, 20); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetJustifyV("MIDDLE"); r.name:SetPoint("LEFT", r, "LEFT", 34, 0); r.name:SetWidth(180)
  r.qty = T.Text(r, 12, C.text); r.qty:SetJustifyH("RIGHT"); r.qty:SetJustifyV("MIDDLE"); r.qty:SetPoint("LEFT", r, "LEFT", 212, 0); r.qty:SetWidth(54)
  r.info = T.Text(r, 11, C.dim); r.info:SetWordWrap(false); r.info:SetJustifyH("RIGHT"); r.info:SetJustifyV("MIDDLE"); r.info:SetPoint("RIGHT", r, "RIGHT", -8, 0); r.info:SetWidth(136)
  r:SetScript("OnEnter", function(self)
    self.hl:Show()
    if not (GameTooltip and self.id) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.itemName, 1, 1, 1)
    LS.AddFarmTip(GameTooltip, self.id)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self) if self.id then T.Click(); LS.GoFarm(self.id) end end)
  F.rows[i] = r
end

F.note = T.Text(F, 10, C.faint); F.note:SetWidth(SW - 32)
F.guides = {}
for n = 1, 2 do
  local b = T.Button(F, 150, 24, "", n == 2 and "primary" or nil)
  T.OnClick(b, function(self)
    local ok, other = LS.Choose(self.key)
    if ok then F:Hide()
    else F.note:SetText(T.Paint(C.warn, "Close your " .. other .. " window to see the " .. LS.PROFS[self.key].name .. " guide.")) end
  end)
  F.guides[n] = b
end
T.OnAccent(function() F.scope:Restyle(); F.guides[2]:Restyle(); for _, b in ipairs(F.pairs) do b:Restyle() end end)

local function Verdict(p, G, K)
  if p.past then return C.good, "You're past this range already.", K .. " is at " .. p.cskill .. "." end
  if #p.list == 0 then return C.good, "Nothing to gather here", "No material of this range comes from " .. G .. "." end
  local names = table.concat(p.short, ", ")
  if not p.gskill then
    return C.gold, "Learn " .. G .. " first", "This range needs " .. G .. " " .. p.need .. "."
  elseif #p.short > 0 and p.gather == "fishing" then
    return C.gold, "Level both together", "Each fish shows the Fishing skill its waters suit. Below that, more fish get away."
  elseif #p.short > 0 then
    return C.gold, "Level " .. G .. " to " .. p.need .. " first", "You're at " .. p.gskill .. ". Still out of reach: " .. names .. "."
  end
  return C.good, "You can gather all of this", "Your " .. G .. " (" .. p.gskill .. ") is high enough for this range."
end

function LS.PairUpdate()
  if not F:IsShown() then return end
  F.pair = F.pair or LS.DefaultPair()
  local p = LS.PairPlan(F.pair, F.range)
  local G, K = LS.PROFS[p.gather].name, LS.PROFS[p.craft].name
  F.title:SetText(G .. " + " .. K)
  F.sub:SetText(T.Paint(C.dim, p.gskill and (G .. " " .. p.gskill) or (G .. " not learned")) .. T.Paint(C.faint, "   ·   ")
    .. T.Paint(C.dim, p.cskill and (K .. " " .. p.cskill) or (K .. " not learned")))
  for i, b in ipairs(F.pairs) do b:SetSelected(i == F.pair) end
  F.scope:Select(p.range)
  local col, head, why = Verdict(p, G, K)
  local y = HEAD + 14
  F.verdict:SetText(head); F.why:SetText(why)
  local h = T.Place(F.verdict, F, 28, y, SW - 56)
  h = h + 5 + T.Place(F.why, F, 28, y + h + 5, SW - 56)
  F.bar:SetColorTexture(col[1], col[2], col[3], 1)
  F.bar:ClearAllPoints(); F.bar:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y); F.bar:SetHeight(h)
  y = y + h + 16
  F.label:SetShown(#p.list > 0)
  if #p.list > 0 then
    F.label:SetText("Materials to gather  ·  skill " .. p.from .. " to " .. p.to)
    y = y + T.Place(F.label, F, 16, y) + 6
  end
  for i, r in ipairs(F.rows) do
    local e = p.list[i]
    r:SetShown(e ~= nil); r.id = e and e.id
    if e then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
      r.itemName = e.name
      r.icon:SetIcon(T.ItemIcon(e.id)); r.name:SetText(e.name); r.qty:SetText("x" .. T.Commas(e.missing))
      r.info:SetText(e.gem and T.Paint(C.faint, "bonus from veins")
        or e.ok and T.Paint(C.good, "you can gather it")
        or p.gather == "fishing" and p.gskill and T.Paint(C.gold, e.need and ("best from " .. e.need) or "hover for where")
        or e.need and T.Paint(C.gold, "needs " .. G .. " " .. e.need) or T.Paint(C.gold, "needs " .. G))
      y = y + ROWH
    end
  end
  y = y + 12
  F.note:SetText(p.others > 0 and (p.others == 1 and "1 more material comes from elsewhere: open " .. K .. " and see Shopping."
    or p.others .. " more materials come from elsewhere: open " .. K .. " and see Shopping.") or "")
  local n = T.Place(F.note, F, 16, y, SW - 32)
  y = y + n + (n > 0 and 12 or 0)
  for n2, key in ipairs({ p.gather, p.craft }) do
    local b = F.guides[n2]
    b.key = key
    b:SetLabel(LS.PROFS[key].name .. " guide")
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", F, "TOPLEFT", 16 + (n2 - 1) * 158, -y)
  end
  F:SetHeight(y + 24 + 16)
end

function LS.TogglePair(open)
  if F:IsShown() then if not open then F:Hide() end return end
  F.pair, F.range = nil, nil
  F:Show(); LS.PairUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("pairfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)
LS.RegisterCallback(function() LS.PairUpdate() end)          -- skills and bags stay right while it is open
