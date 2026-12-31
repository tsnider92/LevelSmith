-- Specialize (desktop only): the paths a blacksmith, leatherworker or engineer can choose, what each one makes, what its quest asks for,
-- how much of that you have, and the way to who starts it. The route to 300 needs none of them, and the page says so.
-- Who, what and where, read 2026-12-31: wow-professions.com and warcrafttavern.com (Forever guides), warcraft.wiki.gg, rankedboost.com,
-- theforeverguides.com and wowhandbook.com. Every item list is on two of them; Krathok Moltenfist's exact place in Orgrimmar on none.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max = math.floor, math.max

local IRONFORGE, AZSHARA, BADLANDS, GORGE, ARATHI, FERALAS, BARRENS = 1455, 1447, 1418, 1427, 1417, 1444, 1413
-- skill, level: needed to begin. spell: known once you have it. A, H: who starts it { name, zone, map, x, y } on each side, then: who is next.
local PATHS = {
  blacksmithing = { skill = 200, level = 40,
    { name = "Armorsmith", spell = 9788, icon = "INV_Chest_Plate06", makes = "Plate and mail that only armorsmiths can make.",
      A = { "Myolor Sunderfury", "Ironforge", IRONFORGE, 51.7, 41.4 }, H = { "Krathok Moltenfist", "Orgrimmar" },
      thenA = "Grumnus Steelshaper", thenH = "Okothos Ironrager", items = { { 7937, 4 }, { 7936, 2 }, { 7935, 1 } } },
    { name = "Weaponsmith", spell = 9787, icon = "INV_Sword_25", makes = "Weapons that only weaponsmiths can make. At skill 250 and level 50 you can go on to swords, axes or hammers in Everlook.",
      A = { "Myolor Sunderfury", "Ironforge", IRONFORGE, 51.7, 41.4 }, H = { "Krathok Moltenfist", "Orgrimmar" },
      thenA = "Ironus Coldsteel", thenH = "Borgosh Corebender", items = { { 3853, 4 }, { 3855, 4 }, { 7941, 2 }, { 7945, 2 } } },
  },
  leatherworking = { skill = 225, level = 40,
    { name = "Dragonscale", spell = 10656, icon = "INV_Misc_MonsterScales_03", makes = "Mail from dragon scales, for hunters and shamans.",
      A = { "Peter Galen", "Azshara", AZSHARA, 37.6, 65.4 }, H = { "Thorkaf Dragoneye", "Badlands", BADLANDS, 62.6, 57.4 },
      items = { { 8203, 2 }, { 8204, 2 }, { 8165, 10 } } },
    { name = "Elemental", spell = 10658, icon = "Spell_Fire_Volcano", makes = "Leather with the elements in it, such as Stormshroud and Living armor.",
      A = { "Sarah Tanner", "Searing Gorge", GORGE, 63.6, 75.8 }, H = { "Brumn Winterhoof", "Arathi Highlands", ARATHI, 28.2, 45.0 },
      items = { { 7077, 2 }, { 7079, 2 }, { 7075, 2 }, { 7081, 2 } } },
    { name = "Tribal", spell = 10660, icon = "INV_Misc_Pelt_Bear_03", makes = "Leather from beasts, such as Devilsaur and Warbear armor.",
      A = { "Pratt McGrubben", "Feralas", FERALAS, 30.6, 42.7 }, H = { "Jangdor Swiftstrider", "Feralas", FERALAS, 74.4, 42.9 },
      chain = "The longest path: first the Wild Leather quests, which also teach you these two pieces.", items = { { 8211, 1 }, { 8214, 1 } } },
  },
  engineering = { skill = 200, level = 30,
    { name = "Gnomish", spell = 20219, icon = "INV_Misc_Gear_01", makes = "Gadgets, such as the World Enlarger and the Ultrasafe Transporter to Gadgetzan.",
      A = { "Springspindle Fizzlegear", "Ironforge", IRONFORGE, 68.4, 44.0 }, H = { "Tinkerwiz", "The Barrens", BARRENS, 62.6, 36.2 },
      thenA = "Tinkmaster Overspark", thenH = "Oglethorpe Obnoticus", items = { { 10559, 6 }, { 4407, 1 }, { 4392, 2 } } },
    { name = "Goblin", spell = 20222, icon = "INV_Misc_Bomb_08", makes = "Explosives, and the Dimensional Ripper to Everlook.",
      A = { "Springspindle Fizzlegear", "Ironforge", IRONFORGE, 68.4, 44.0 }, H = { "Tinkerwiz", "The Barrens", BARRENS, 62.6, 36.2 },
      thenA = "Nixx Sprocketspring", thenH = "Nixx Sprocketspring", items = { { 4394, 20 }, { 10507, 20 }, { 4384, 5 } } },
  },
}
LS.PATHS = PATHS
local ORDER = { "blacksmithing", "leatherworking", "engineering" }

local function Knows(spell) return IsPlayerSpell and LS.Safe(IsPlayerSpell, spell) and true or false end
local function Skill(key)
  for _, c in ipairs(LS.MyCrafts()) do if c.key == key then return c.skill end end
end
-- The profession whose paths to show: the open guide's, else one this character has, else blacksmithing
function LS.PathsFor(key)
  if PATHS[key or ""] then return key end
  if PATHS[LS.prof or ""] then return LS.prof end
  for _, k in ipairs(ORDER) do if Skill(k) then return k end end
  return ORDER[1]
end

-- The window ----------------------------------------------------------------------------------------------------------
local SW, HEAD, CARD, GAP = 640, 112, 124, 8
local F = T.Box(UIParent, "LevelSmithPathsFrame")
LS.pathsFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithPathsFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Specialize")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.sub:SetText("Optional: the route to 300 doesn't need one")
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.pick = T.Segmented(hdr, { LS.PROFS.blacksmithing.name, LS.PROFS.leatherworking.name, LS.PROFS.engineering.name }, SW - 32, 24,
  function(i) F.key = ORDER[i]; LS.PathsUpdate() end)
F.pick:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -56)
T.OnAccent(function() F.pick:Restyle() end)
F.state = T.Text(hdr, 12, C.text); F.state:SetWordWrap(false); F.state:SetWidth(SW - 32); F.state:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -89)

F.cards = {}
for i = 1, 3 do
  local c = T.Card(F)
  c:SetSize(SW - 28, CARD); c:SetPoint("TOPLEFT", F, "TOPLEFT", 14, -(HEAD + (i - 1) * (CARD + GAP)))
  c.icon = T.Icon(c, 34); c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -12)
  c.name = T.Text(c, 15, C.head); c.name:SetWordWrap(false); c.name:SetWidth(300); c.name:SetPoint("TOPLEFT", c, "TOPLEFT", 58, -11)
  c.makes = T.Text(c, 11, C.text); c.makes:SetWidth(400); c.makes:SetPoint("TOPLEFT", c, "TOPLEFT", 58, -30)
  c.who = T.Text(c, 11, C.dim); c.who:SetWidth(SW - 60); c.who:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -61)
  c.go = T.Button(c, 120, 26, "Go there", "primary"); c.go:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -12)
  T.OnClick(c.go, function() if c.place then LS.NavTo(c.place) end end)
  T.OnAccent(function() c.go:Restyle() end)
  c.bring = T.Text(c, 11, C.dim); c.bring:SetWordWrap(false); c.bring:SetText("Bring"); c.bring:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 14, 15); c.bring:SetWidth(70)
  c.cost = T.Text(c, 11, C.dim); c.cost:SetWordWrap(false); c.cost:SetJustifyH("RIGHT"); c.cost:SetWidth(170); c.cost:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -14, 15)
  c.items = {}
  for k = 1, 4 do
    local r = CreateFrame("Button", nil, c)
    r:SetSize(76, 26); r:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 88 + (k - 1) * 80, 8)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.n = T.Text(r, 12, C.text); r.n:SetWordWrap(false); r.n:SetWidth(48); r.n:SetPoint("LEFT", r, "LEFT", 29, 0)
    r:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not pcall(GameTooltip.SetItemByID, GameTooltip, self.id) then GameTooltip:SetText(LS.ItemName(self.id)) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() T.HideTip() end)
    r:SetScript("OnClick", function(self, button) T.Click(); LS.ErrandClick(button, self.id, max(1, self.need - LS.Have(self.id))) end)
    c.items[k] = r
  end
  F.cards[i] = c
end
F.note = T.Text(F, 11, C.faint); F.note:SetWidth(SW - 32)
F.note:SetText("You can have one. To change it you unlearn the whole profession and level it again.")

local function PaintCard(c, p, side)
  local s = side == "Horde" and p.H or p.A
  local next_ = side == "Horde" and p.thenH or p.thenA
  local mine = Knows(p.spell)
  c.icon:SetIcon("Interface\\Icons\\" .. p.icon)
  c.name:SetText(p.name); c.makes:SetText(p.makes)
  c.place = s[3] and { name = s[1], zone = s[2], map = s[3], x = s[4], y = s[5], title = p.name .. ": " .. s[1] } or nil
  c.who:SetText(mine and T.Paint(C.good, "This is your path.")
    or ("Starts with %s, %s."):format(s[1], s[2]) .. (next_ and " " .. ("Then see %s."):format(next_) or "") .. (p.chain and " " .. p.chain or ""))
  c.go:SetShown(not mine); c.go:SetOff(not c.place)
  local sum, open, all = 0, false, true
  for k, r in ipairs(c.items) do
    local e = p.items[k]
    r:SetShown(e and not mine and true or false)
    if e then
      local have = LS.Have(e[1])
      r.id, r.need = e[1], e[2]
      r.icon:SetIcon(T.ItemIcon(e[1]))
      r.n:SetText(T.Paint(have >= e[2] and C.good or C.text, math.min(have, e[2]) .. "/" .. e[2]))
      if have < e[2] then
        all = false
        local price = LS.Price(e[1])
        if price then sum = sum + price * (e[2] - have) else open = true end
      end
    end
  end
  c.bring:SetShown(not mine)
  c.cost:SetText(mine and "" or all and T.Paint(C.good, "you have it all") or sum == 0 and T.Paint(C.faint, "no price yet")
    or (open and "at least " or "about ") .. T.Money(sum))
end

function LS.PathsUpdate()
  if not F:IsShown() then return end
  F.key = LS.PathsFor(F.key)
  local P, side = PATHS[F.key], UnitFactionGroup and UnitFactionGroup("player") or "Alliance"
  for i, k in ipairs(ORDER) do if k == F.key then F.pick:Select(i) end end
  local skill, level, mine = Skill(F.key), UnitLevel and UnitLevel("player") or 1, nil
  for _, p in ipairs(P) do if Knows(p.spell) then mine = p end end
  if mine then F.state:SetText(T.Paint(C.good, "You have chosen your path."))
  elseif skill and skill >= P.skill and level >= P.level then F.state:SetText(T.Paint(C.good, "You can choose now."))
  else
    F.state:SetText(("You can choose at skill %d and level %d."):format(P.skill, P.level) .. (skill and T.Paint(C.dim, ("  You are at skill %d, level %d."):format(skill, level)) or ""))
  end
  for i, c in ipairs(F.cards) do
    if P[i] then PaintCard(c, P[i], side) end
    c:SetShown(P[i] and true or false)
  end
  local y = HEAD + #P * (CARD + GAP) + 4
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y)
  F:SetHeight(y + (F.note:GetStringHeight() or 14) + 14)
end
function LS.TogglePaths(open)
  if F:IsShown() then if not open then F:Hide() end return end
  F.key = LS.PathsFor()
  F:Show(); LS.PathsUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("pathsfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)
local due
LS.RegisterCallback(function()
  if due or not F:IsShown() then return end
  due = true
  C_Timer.After(1, function() due = nil; LS.PathsUpdate() end)
end)
