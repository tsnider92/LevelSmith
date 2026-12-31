-- Poisons (desktop only, rogues only): what to brew for the next points up to your cap, what it takes and the way to who sells it; before
-- that, who starts the quest that teaches it.
-- Materials, levels and when a poison stops giving points: the game's own data (build 1.60.1.71619). Quests, givers and vendors, read
-- 2026-12-31: endgametools.com, wowhandbook.com, foreverdb.net, wowforever.be. The skill a poison asks for is the point it turns yellow
-- less 45, which is what wowforever.be gives for the two it names (Instant Poison IV at 200, Deadly Poison IV at 250).
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local DECAY, PAIN, WEED, AGONY, DETER, EMPTY, LEADED, CRYSTAL = 2928, 2930, 5173, 8923, 8924, 3371, 3372, 8925
-- spell, character level, the skill where it turns yellow (grey 50 later), materials. Blinding Powder's Fadeleaf isn't sold by vendors.
local BREWS = {
  { 8681, 20, 125, { { DECAY, 1 }, { EMPTY, 1 } }, need = 1 }, { 3420, 20, 125, { { PAIN, 1 }, { EMPTY, 1 } }, need = 1 },
  { 5763, 24, 150, { { DECAY, 1 }, { PAIN, 1 }, { EMPTY, 1 } } }, { 8687, 28, 165, { { DECAY, 3 }, { LEADED, 1 } } },
  { 2835, 30, 175, { { WEED, 1 }, { LEADED, 1 } } }, { 13220, 32, 185, { { PAIN, 1 }, { WEED, 1 }, { LEADED, 1 } } },
  { 8691, 36, 205, { { DETER, 1 }, { LEADED, 1 } } }, { 2837, 38, 215, { { WEED, 2 }, { LEADED, 1 } } },
  { 8694, 38, 215, { { DECAY, 4 }, { PAIN, 4 }, { LEADED, 1 } } }, { 13228, 40, 225, { { PAIN, 1 }, { WEED, 2 }, { LEADED, 1 } } },
  { 11341, 44, 245, { { DETER, 2 }, { CRYSTAL, 1 } } }, { 11357, 46, 255, { { WEED, 3 }, { CRYSTAL, 1 } } },
  { 13229, 48, 265, { { AGONY, 1 }, { WEED, 2 }, { CRYSTAL, 1 } } }, { 3421, 50, 275, { { AGONY, 3 }, { CRYSTAL, 1 } } },
  { 11342, 52, 285, { { DETER, 3 }, { CRYSTAL, 1 } } }, { 11400, 52, 285, { { DETER, 2 }, { AGONY, 2 }, { CRYSTAL, 1 } } },
  { 11358, 54, 295, { { WEED, 5 }, { CRYSTAL, 1 } } },
}
LS.BREWS = BREWS
local WEIGHT = { [DECAY] = 20, [PAIN] = 50, [WEED] = 100, [AGONY] = 200, [DETER] = 100, [EMPTY] = 4, [LEADED] = 40, [CRYSTAL] = 500 }   -- only to tell cheap from dear before a price is known; never shown
for id in pairs(WEIGHT) do LS.VENDOR_ITEMS[id] = true end
local GIVER = {
  Alliance = { name = "Master Mathias Shaw", zone = "Stormwind City", map = 1453, x = 78.3, y = 70.7 },
  Horde = { name = "Shenthul", zone = "Orgrimmar", map = 1454, x = 43.1, y = 53.7 },
}
local FIRST, LOCKS = 20, 80                                   -- the quest's level, and the Lockpicking it asks for

function LS.IsRogue() local _, c = UnitClass("player"); return c == "ROGUE" end
local function Level() return UnitLevel and UnitLevel("player") or 1 end
local function Info(fn, ...)
  local p = LS.TS and LS.TS[fn] and LS.Safe(LS.TS[fn], ...)
  return type(p) == "table" and (p.skillLevel or 0) > 0 and p or nil
end
local LINES = { [40] = true, [2988] = true }
-- Your skill and its cap. The game may only tell while the Poisons window is open, so what it said then is kept.
function LS.PoisonSkill()
  local p = Info("GetProfessionInfoBySkillLineID", 2988) or Info("GetProfessionInfoBySkillLineID", 40)
  if not p then
    local open = Info("GetChildProfessionInfo") or Info("GetBaseProfessionInfo")
    if open and (LINES[open.professionID or 0] or LINES[open.parentProfessionID or 0]) then p = open end
  end
  local me = LS.CharDB()
  if p then me.poisons = floor(p.skillLevel) end
  local cap = min(300, Level() * 5)
  return me.poisons and min(me.poisons, cap) or nil, cap
end
local function Knows(spell)                                   -- nil: the game doesn't say
  if IsPlayerSpell and LS.Safe(IsPlayerSpell, spell) then return true end
  local i = LS.TS and LS.TS.GetRecipeInfo and LS.Safe(LS.TS.GetRecipeInfo, spell)
  if type(i) == "table" and i.learned ~= nil then return i.learned and true or false end
end
local function Learned() return LS.PoisonSkill() ~= nil or IsPlayerSpell and LS.Safe(IsPlayerSpell, 2842) and true or false end
local function Name(b)
  local n = C_Spell and C_Spell.GetSpellName and LS.Safe(C_Spell.GetSpellName, b[1])
  local sub = C_Spell and C_Spell.GetSpellSubtext and LS.Safe(C_Spell.GetSpellSubtext, b[1])
  return n and (n .. (type(sub) == "string" and sub ~= "" and " (" .. sub .. ")" or "")) or "Poison"
end
local function Price(id) return LS.VendorPrice(id) or LS.Price(id) end

-- The cheapest way from a skill to a cap: { brew, from, to, crafts }, one after the other. A craft gives a point until the brew turns yellow, then less and less.
function LS.PoisonPlan(skill, cap, level)
  local steps, known = {}, true
  for id in pairs(WEIGHT) do if not Price(id) then known = false end end
  local at = skill
  while at < cap do
    local best, bestCost, bestTries
    for _, b in ipairs(BREWS) do
      if level >= b[2] and at >= (b.need or b[3] - 45) and at < b[3] + 50 then
        local chance = at < b[3] and 1 or (b[3] + 50 - at) / 50
        local cost = 0
        for _, m in ipairs(b[4]) do cost = cost + m[2] * (known and Price(m[1]) or WEIGHT[m[1]]) end
        cost = (cost + 40) / chance +                       -- your time counts too: 40 copper a brew
          (Knows(b[1]) == false and 1 or 0)
        if not best or cost < bestCost then best, bestCost, bestTries = b, cost, 1 / chance end
      end
    end
    if not best then break end
    local s = steps[#steps]
    if s and s.brew == best then s.to, s.tries = at + 1, s.tries + bestTries
    else steps[#steps + 1] = { brew = best, from = at, to = at + 1, tries = bestTries } end
    at = at + 1
  end
  for _, s in ipairs(steps) do s.crafts = ceil(s.tries - 0.001) end
  return steps, at
end

-- The window ----------------------------------------------------------------------------------------------------------
local W, HEAD, ROW, MAX = 560, 92, 62, 7
local F = T.Box(UIParent, "LevelSmithPoisonsFrame")
LS.poisonsFrame = F
F:SetWidth(W); F:SetFrameStrata("DIALOG"); F:SetClampedToScreen(true); F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithPoisonsFrame") end
local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Poisons")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(W - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.sub:SetText("The cheapest poisons to brew up to your cap")
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.state = T.Text(hdr, 13, C.text); F.state:SetWidth(W - 32); F.state:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -58)

F.go = T.Button(F, W - 32, 28, "Go there", "primary")
T.OnAccent(function() F.go:Restyle() end)
T.OnClick(F.go, function()
  if F.place then LS.NavTo(F.place) elseif F.buy then LS.ErrandClick("LeftButton", F.buy[1], F.buy[2]) end
end)
F.rows = {}
for i = 1, MAX do
  local r = T.Card(F)
  r:SetSize(W - 28, ROW - 6)
  r.range = T.Text(r, 12, C.head); r.range:SetWordWrap(false); r.range:SetWidth(76); r.range:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -10)
  r.name = T.Text(r, 13, C.text); r.name:SetWordWrap(false); r.name:SetWidth(270); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 90, -9)
  r.info = T.Text(r, 11, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(270); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 90, -31)
  r.mats = {}
  for k = 1, 3 do
    local b = CreateFrame("Button", nil, r)
    b:SetSize(54, 26); b:SetPoint("RIGHT", r, "RIGHT", -8 - (3 - k) * 56, 0); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = T.Icon(b, 24); b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.n = T.Text(b, 11, C.text); b.n:SetWordWrap(false); b.n:SetWidth(28); b.n:SetPoint("LEFT", b, "LEFT", 27, 0)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not pcall(GameTooltip.SetItemByID, GameTooltip, self.id) then GameTooltip:SetText(LS.ItemName(self.id)) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() T.HideTip() end)
    b:SetScript("OnClick", function(self) LS.ErrandClick("LeftButton", self.id, self.need) end)
    r.mats[k] = b
  end
  F.rows[i] = r
end
F.note = T.Text(F, 11, C.faint); F.note:SetWidth(W - 32)

function LS.PoisonsUpdate()
  if not F:IsShown() then return end
  local level, skill, cap = Level(), LS.PoisonSkill()
  local learned, steps = Learned(), {}
  F.place, F.buy = nil, nil
  if not learned then
    local g = GIVER[UnitFactionGroup and UnitFactionGroup("player") or "Alliance"] or GIVER.Alliance
    F.place = { name = g.name, zone = g.zone, map = g.map, x = g.x, y = g.y, title = "Poisons: " .. g.name }
    F.state:SetText(level < FIRST and ("You learn Poisons from a quest at level %d."):format(FIRST) or T.Paint(C.good, "You can learn Poisons now, from a quest."))
    F.note:SetText(("The quest starts with %s, %s."):format(g.name, g.zone) .. " " .. ("Bring your Lockpicking to %d first: there is a lock to pick at the end."):format(LOCKS))
  elseif not skill then
    F.state:SetText("Open your Poisons window once, so LevelSmith can read your skill.")
    F.note:SetText("")
  else
    steps = LS.PoisonPlan(skill, cap, level)
    F.state:SetText(skill >= cap and T.Paint(C.good, cap >= 300 and "Done: Poisons is at 300." or ("You are at your cap of %d. It rises by 5 with every level."):format(cap))
      or ("Skill %d. Your cap at level %d is %d."):format(skill, level, cap))
    F.note:SetText("Every rogue trainer teaches new poisons. Poison vendors stand near the rogue trainers of the big cities. Click a material for the way.")
  end
  -- what you have goes to the first step that needs it
  local left, sum, open = {}, 0, false
  for i, r in ipairs(F.rows) do
    local s = steps[i]
    r:SetShown(s and true or false)
    if s then
      local b = s.brew
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 14, -(HEAD + (i - 1) * ROW))
      r.range:SetText(s.from .. "-" .. s.to)
      r.name:SetText(s.crafts .. "x " .. Name(b))
      local learn = Knows(b[1]) == false
      r.info:SetText(learn and T.Paint(C.warn, "Learn it from a rogue trainer first") or "")
      r.range:SetPoint("TOPLEFT", r, "TOPLEFT", 12, learn and -10 or -20); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 90, learn and -9 or -19)
      for k, m in ipairs(r.mats) do
        local e = b[4][k]
        m:SetShown(e and true or false)
        if e then
          local need = e[2] * s.crafts
          left[e[1]] = left[e[1]] or LS.Have(e[1])
          local use = min(left[e[1]], need)
          left[e[1]] = left[e[1]] - use
          m.id, m.need = e[1], need - use
          m.icon:SetIcon(T.ItemIcon(e[1])); m.n:SetText(T.Paint(use >= need and C.good or C.text, tostring(need)))
          if use < need then
            F.buy = F.buy or { e[1], need - use }
            local p = Price(e[1])
            if p then sum = sum + p * (need - use) else open = true end
          end
        end
      end
    end
  end
  local y = HEAD + min(#steps, MAX) * ROW + 4
  F.go:SetShown(F.place ~= nil or F.buy ~= nil)
  if F.go:IsShown() then
    F.go:SetLabel(F.place and "Go there" or "Way to the materials")
    F.go:ClearAllPoints(); F.go:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y); y = y + 38
  end
  if sum > 0 then F.sub:SetText((open and "Still to buy: at least " or "Still to buy: about ") .. T.Money(sum)) else F.sub:SetText("The cheapest poisons to brew up to your cap") end
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y)
  F:SetHeight(max(340, y + (F.note:GetStringHeight() or 14) + 14))
end
function LS.TogglePoisons(open)
  if F:IsShown() then if not open then F:Hide() end return end
  if not LS.IsRogue() then LS.Say("Poisons are for rogues only.") return end
  F:Show(); LS.PoisonsUpdate()
end
local due
local function Soon()
  if due or not F:IsShown() then return end
  due = true
  C_Timer.After(1, function() due = nil; LS.PoisonsUpdate() end)
end
LS.RegisterCallback(Soon)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "SKILL_LINES_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() if LS.IsRogue() then LS.PoisonSkill(); Soon() end end)
