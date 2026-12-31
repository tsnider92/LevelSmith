-- Gear (desktop only): what your professions can make for you and your characters, from the recipes you know.
--   For you         - gear any of your professions can craft that beats what you wear, and enchants you know for gear that has none.
--   For your alts   - gear you can craft and mail to them (Alts.lua has the full list).
--   From your alts  - gear they can craft for you.
--   Learn a recipe  - the same for recipes you don't know yet, with where each one comes from (Study.lua).
-- Recipes are remembered when a profession's window is open (LS.SaveMakes, Alts.lua): gear in CharDB().makes, enchants in
-- CharDB().enchants[recipe] = name.
local _, LS = ...
local T = LS.T
local C = T.C
local Safe = LS.Safe
local TS = LS.TS or C_TradeSkillUI
local min, floor = math.min, math.floor

-- Which gear each enchanting recipe is for, and its English name, by recipe: the advisor (LS.EnchantUpgrades) values enchants by these,
-- and the game gives names in its own language. From tools/gamedata.json.
local ENCHANT = {}
for id, where, effect in ([[
7418=Bracer|Inferior Stamina; 7420=Chest|Inferior Stamina; 7426=Chest|Minor Absorption; 7428=Bracer|Minor Deflect;
7443=Chest|Minor Intellect; 7454=Cloak|Minor Resistance; 7457=Bracer|Minor Stamina; 7745=2H Weapon|Minor Impact;
7748=Chest|Lesser Stamina; 7766=Bracer|Minor Spirit; 7771=Cloak|Minor Protection; 7776=Chest|Lesser Intellect;
7779=Bracer|Minor Agility; 7782=Bracer|Minor Strength; 7786=Weapon|Minor Beastslayer; 7788=Weapon|Minor Striking;
7793=2H Weapon|Lesser Intellect; 7857=Chest|Stamina; 7859=Bracer|Lesser Spirit; 7861=Cloak|Lesser Fire Resistance;
7863=Boots|Minor Stamina; 7867=Boots|Minor Agility; 13378=Shield|Minor Stamina; 13380=2H Weapon|Lesser Spirit;
13419=Cloak|Minor Agility; 13421=Cloak|Lesser Protection; 13464=Shield|Lesser Protection; 13485=Shield|Lesser Spirit;
13501=Bracer|Lesser Stamina; 13503=Weapon|Lesser Striking; 13522=Cloak|Lesser Shadow Resistance; 13529=2H Weapon|Lesser Impact;
13536=Bracer|Lesser Strength; 13538=Chest|Lesser Absorption; 13607=Chest|Intellect; 13612=Gloves|Mining; 13617=Gloves|Herbalism;
13620=Gloves|Fishing; 13622=Bracer|Lesser Intellect; 13626=Chest|Minor Stats; 13631=Shield|Lesser Stamina; 13635=Cloak|Defense;
13637=Boots|Lesser Agility; 13640=Chest|Greater Stamina; 13642=Bracer|Spirit; 13644=Boots|Lesser Stamina;
13646=Bracer|Lesser Deflection; 13648=Bracer|Stamina; 13653=Weapon|Lesser Beastslayer; 13655=Weapon|Lesser Elemental Slayer;
13657=Cloak|Fire Resistance; 13659=Shield|Spirit; 13661=Bracer|Strength; 13663=Chest|Greater Intellect; 13687=Boots|Lesser Spirit;
13689=Shield|Lesser Block; 13693=Weapon|Striking; 13695=2H Weapon|Impact; 13698=Gloves|Skinning; 13700=Chest|Lesser Stats;
13746=Cloak|Greater Defense; 13794=Cloak|Resistance; 13815=Gloves|Agility; 13817=Shield|Stamina; 13822=Bracer|Intellect;
13836=Boots|Stamina; 13841=Gloves|Advanced Mining; 13846=Bracer|Greater Spirit; 13858=Chest|Superior Stamina;
13868=Gloves|Advanced Herbalism; 13882=Cloak|Lesser Agility; 13887=Gloves|Strength; 13890=Boots|Minor Speed; 13898=Weapon|Fiery Weapon;
13905=Shield|Greater Spirit; 13915=Weapon|Demonslaying; 13917=Chest|Superior Intellect; 13931=Bracer|Deflection;
13933=Shield|Frost Resistance; 13935=Boots|Agility; 13937=2H Weapon|Greater Impact; 13939=Bracer|Greater Strength; 13941=Chest|Stats;
13943=Weapon|Greater Striking; 13945=Bracer|Greater Stamina; 13947=Gloves|Riding Skill; 13948=Gloves|Minor Haste;
20008=Bracer|Greater Intellect; 20009=Bracer|Superior Spirit; 20010=Bracer|Superior Strength; 20011=Bracer|Superior Stamina;
20012=Gloves|Greater Agility; 20013=Gloves|Greater Strength; 20014=Cloak|Greater Resistance; 20015=Cloak|Superior Defense;
20016=Shield|Superior Spirit; 20017=Shield|Greater Stamina; 20020=Boots|Greater Stamina; 20023=Boots|Greater Agility;
20024=Boots|Spirit; 20025=Chest|Greater Stats; 20026=Chest|Major Stamina; 20028=Chest|Major Intellect; 20029=Weapon|Icy Chill;
20030=2H Weapon|Superior Impact; 20031=Weapon|Superior Striking; 20032=Weapon|Lifestealing; 20033=Weapon|Unholy Weapon;
20034=Weapon|Crusader; 20035=2H Weapon|Major Spirit; 20036=2H Weapon|Major Intellect; 21931=Weapon|Winter's Might;
22749=Weapon|Spell Power; 22750=Weapon|Healing Power; 23799=Weapon|Strength; 23800=Weapon|Agility; 23801=Bracer|Mana Regeneration;
23802=Bracer|Healing Power; 23803=Weapon|Mighty Spirit; 23804=Weapon|Mighty Intellect; 25072=Gloves|Threat; 25073=Gloves|Shadow Power;
25074=Gloves|Frost Power; 25078=Gloves|Fire Power; 25079=Gloves|Healing Power; 25080=Gloves|Superior Agility;
25081=Cloak|Greater Fire Resistance; 25082=Cloak|Greater Nature Resistance; 25083=Cloak|Stealth; 25084=Cloak|Subtlety;
25086=Cloak|Dodge; 27837=2H Weapon|Agility; 435481=Weapon|Dismantle; 435903=Chest|Retricutioner; 463871=Shield|Law of Nature;
1213616=Chest|Living Stats; 1213622=Gloves|Holy Power; 1213626=Gloves|Arcane Power; 1217189=Bracer|Spell Power; 1217203=Bracer|Agility;
1219577=Off-Hand|Superior Intellect; 1219578=Off-Hand|Excellent Spirit; 1219579=Off-Hand|Wisdom; 1219580=2H Weapon|Spellblasting;
1219581=Shield|Excellent Stamina; 1219587=Cloak|Agility; 1220623=Shield|Critical Strike; 1220624=Bracer|Greater Spellpower;
1231128=Weapon|Grand Crusader; 1231139=2H Weapon|Grand Arcanist; 1231164=Weapon|Grand Sorcerer; 1232172=2H Weapon|Grand Inquisitor;
1248458=Bracer|Minor Intellect; 1248459=Bracer|Minor Healing Power; 1248460=Bracer|Lesser Agility; 1248497=Bracer|Agility;
1248498=Bracer|Lesser Healing Power; 1248500=Bracer|Greater Agility; 1248510=2H Weapon|Lesser Agility;
1248511=2H Weapon|Lesser Strength; 1248528=Gloves|Advanced Skinning; 1248599=Bracer|Superior Agility;
1248607=2H Weapon|Mighty Spell Power; 1248636=2H Weapon|Mighty Healing Power; 1248640=Gloves|Superior Strength;
1248645=Gloves|Natural Power; 1248661=Bracer|Superior Intellect; 1248665=Bracer|Superior Deflection; 1248668=2H Weapon|Strength;
1248757=Weapon|Insight; 1248760=Weapon|Recovery; 1248805=Weapon|Revelation; 1249019=Necklace|Strength; 1249057=Necklace|Spell Power;
1249058=Necklace|Healing Power; 1249059=Necklace|Agility; 1249060=Necklace|Deflection; 1249071=Chest|Absorption;
1294054=Gloves|Lotus Claw; 1328948=Boots|Speed;
]]):gmatch("(%d+)=([^|;]+)|([^;]+);") do ENCHANT[tonumber(id)] = { where, effect } end
LS.ENCHANTOF = ENCHANT

-- What you can make ----------------------------------------------------------------------------------------------------------------
-- Your crafting professions, by name: { key, name, skill, read = its recipes have been seen }.
function LS.MyCrafts()
  local me, out = LS.CharDB(), {}
  for key, P in pairs(LS.PROFS) do
    if not P.gather then
      local p = TS and Safe(TS.GetProfessionInfoBySkillLineID, P.skillLine)
      local skill = type(p) == "table" and p.skillLevel or 0
      if skill > 0 then
        local read = (me.makes or {})[key] ~= nil and (key ~= "enchanting" or me.enchants ~= nil)
        out[#out + 1] = { key = key, name = P.name, skill = floor(skill), read = read }
      end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- How many you can craft from your bags, and what is short: "3 Linen Cloth". Nil when the game doesn't say.
function LS.MaterialsFor(rid)
  local sch = TS and Safe(TS.GetRecipeSchematic, rid, false)
  if type(sch) ~= "table" or type(sch.reagentSlotSchematics) ~= "table" then return nil end
  local can, short = nil, {}
  for _, s in ipairs(sch.reagentSlotSchematics) do
    local id, need = s.reagents and s.reagents[1] and s.reagents[1].itemID, s.quantityRequired or 0
    if id and need > 0 and s.required ~= false then
      local have = LS.Have(id)
      can = min(can or math.huge, floor(have / need))
      if have < need then short[#short + 1] = (need - have) .. " " .. (LS.ItemName(id) or "?") end
    end
  end
  return can, table.concat(short, ", ")
end

-- Enchants you know for what you wear, best first, one per piece that has none. The advisor compares lists of enchants by name, so it is
-- handed yours in place of the game's.
local function MyEnchants()
  local me = LS.CharDB()
  if not me.enchants or not (me.makes or {}).enchanting then return {} end
  local mine, byName = {}, {}
  for rid, name in pairs(me.enchants) do
    local e = ENCHANT[rid]
    if e then
      mine[e[1]] = mine[e[1]] or {}
      table.insert(mine[e[1]], { e[2], 0 })
      byName["Enchant " .. e[1] .. " - " .. e[2]] = { rid = rid, name = name }
    end
  end
  for _, list in pairs(mine) do table.sort(list, function(a, b) return a[1] < b[1] end) end
  local all, prof = LS.ENCHANTS, LS.prof
  LS.ENCHANTS, LS.prof = mine, nil
  local ok, list = pcall(LS.EnchantUpgrades, 20)
  LS.ENCHANTS, LS.prof = all, prof
  local out = {}
  for _, u in ipairs(ok and list or {}) do
    local e = byName[u.name]
    if e then out[#out + 1] = { rid = e.rid, prof = "enchanting", name = e.name, icon = 136244, text = u.text, slotName = u.slot } end
  end
  return out
end

-- An engineer's scope for a hunter's bare ranged weapon: the best one known.
local function MyScope()
  local me = LS.CharDB()
  local link = me.class == "HUNTER" and GetInventoryItemLink and GetInventoryItemLink("player", 18)
  local worn = me.gear and me.gear[18]
  if not link or not worn or (worn.loc ~= "INVTYPE_RANGED" and worn.loc ~= "INVTYPE_RANGEDRIGHT") then return nil end
  local ench = link:match("item:%d+:(%d*)")
  if ench and ench ~= "" and ench ~= "0" then return nil end
  local best
  for rid, id in pairs((me.makes or {}).engineering or {}) do
    for i, sc in ipairs(LS.SCOPES) do if sc[1] == id and (not best or i > best.i) then best = { i = i, rid = rid, id = id } end end
  end
  if not best then return nil end
  return { rid = best.rid, id = best.id, prof = "engineering", name = LS.ItemName(best.id) or LS.SCOPES[best.i][2], icon = T.ItemIcon(best.id),
           text = "Your ranged weapon has no scope.", slotName = "ranged slot", scope = true }
end

-- { crafts, gear, enchants, send, ask, alts }. Gear and enchants you have the materials for come first.
function LS.GearPlan()
  local p = LS.AltPlan()
  local plan = { crafts = LS.MyCrafts(), gear = p.mine, send = p.send, ask = p.ask, alts = p.alts, enchants = MyEnchants() }
  local scope = MyScope()
  if scope then table.insert(plan.enchants, 1, scope) end
  for _, list in ipairs({ plan.gear, plan.enchants, plan.send }) do
    for i, u in ipairs(list) do
      u.can, u.short = LS.MaterialsFor(u.rid)
      if list ~= plan.send then u.have, u.rank = u.id and LS.Have(u.id) > 0 or false, i end
    end
  end
  local function Ready(u) return u.have and 2 or (u.can or 0) > 0 and 1 or 0 end
  for _, list in ipairs({ plan.gear, plan.enchants }) do
    table.sort(list, function(a, b)
      if Ready(a) ~= Ready(b) then return Ready(a) > Ready(b) end
      return a.rank < b.rank
    end)
  end
  return plan
end

-- Shows a recipe in its profession's window, opening that window first when it isn't the one open (from a click only).
local function Show(prof, rid, name)
  if LS.OpenWindowFrame() and LS.ProfKey(LS.ProfInfo()) == prof then
    LS.Detect()
    return LS.OpenRecipe(rid, name)
  end
  local ok, opened = pcall(TS.OpenTradeSkill, LS.PROFS[prof].skillLine)
  if not ok or opened == false then LS.Say("press K and click " .. LS.PROFS[prof].name .. " to open its window.") return end
  if rid then C_Timer.After(0.8, function() LS.Detect(); LS.OpenRecipe(rid, name) end) end
end

LS.ShowRecipe = Show

-- The window -----------------------------------------------------------------------------------------------------------------------
local SW, HEAD, ROWH = 640, 62, 38
local SHOW = { gear = 4, enchants = 3, send = 3, ask = 2, learn = 4 }            -- at most: the page has to fit a small screen
local F = T.Box(UIParent, "LevelSmithGearFrame")
LS.gearFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithGearFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Gear")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.sub:SetText("What your professions can make for you and your alts")
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.rule = T.Hairline(F); F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

-- Your professions: a click opens the window, which also teaches LevelSmith the recipes
F.crafts = {}
local CW = floor((SW - 32 - 12) / 3)
for i = 1, 6 do
  local b = T.Button(F, CW, 24, "", "seg")
  T.OnClick(b, function(self) Show(self.prof) end)
  F.crafts[i] = b
end
T.OnAccent(function() for _, b in ipairs(F.crafts) do b:Restyle() end end)

-- What you can make now, or what a recipe you don't know yet would add
F.tabs = {}
local TW = floor((SW - 32 - 6) / 2)
for i, label in ipairs({ "Recipes you know", "Learn and craft" }) do
  local b = T.Button(F, TW, 24, label, "seg")
  T.OnClick(b, function() F.learn = i == 2; F.at = { 0, 0 }; F.chosen = true; LS.GearUpdate() end)
  F.tabs[i] = b
end
T.OnAccent(function() for _, b in ipairs(F.tabs) do b:Restyle() end end)

F.heads, F.empty, F.rows = {}, {}, {}
for i = 1, 4 do F.heads[i] = T.Text(F, 12, C.head); F.empty[i] = T.Text(F, 11, C.dim) end
for i = 1, SHOW.gear + SHOW.enchants + SHOW.send + SHOW.ask do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 8, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -4); r.name:SetWidth(SW - 210)
  r.right = T.Text(r, 11, C.text); r.right:SetWordWrap(false); r.right:SetJustifyH("RIGHT"); r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -4); r.right:SetWidth(150)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -21); r.info:SetWidth(SW - 170)
  r.state = T.Text(r, 10, C.dim); r.state:SetWordWrap(false); r.state:SetJustifyH("RIGHT"); r.state:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -21); r.state:SetWidth(130)
  r:SetScript("OnEnter", function(self) self.hl:Show(); T.ShowTip(self, "ANCHOR_RIGHT", self.tipTitle or "", self.tip, self.tip2) end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self) if self.study then T.Click(); LS.GoStudy(self.study) elseif self.rid then T.Click(); Show(self.prof, self.rid, self.tipTitle) end end)
  r:Hide()
  F.rows[i] = r
end
F.more = {}                                                    -- the second page's lists are longer than their place: a click turns them
for i = 1, 2 do
  local b = T.Button(F, 110, 20, "", "ghost")
  T.OnClick(b, function(self) F.at[i] = self.next; LS.GearUpdate() end)
  F.more[i] = b
end
F.at = { 0, 0 }
F.note = T.Text(F, 10, C.faint)

local function ClassColor(c)
  local k = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
  return k and { k.r, k.g, k.b } or C.text
end
local function State(u)
  if u.have then return T.Paint(C.good, "you have one") end
  if not u.can then return "" end
  return u.can > 0 and T.Paint(C.good, "can make now") or T.Paint(C.faint, "needs materials")
end

function LS.GearUpdate()
  if not F:IsShown() then return end
  local plan = LS.GearPlan()
  local me = LS.CharDB()
  local y, n = HEAD + 8, 0
  for _, r in ipairs(F.rows) do r:Hide() end
  for i = 1, 4 do F.heads[i]:Hide(); F.empty[i]:Hide() end
  F.more[1]:Hide(); F.more[2]:Hide()

  local unread, read, enchanter = {}, 0, false
  for i, b in ipairs(F.crafts) do
    local c = plan.crafts[i]
    b:SetShown(c ~= nil)
    if c then
      b.prof = c.key
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", F, "TOPLEFT", 16 + ((i - 1) % 3) * (CW + 6), -(y + floor((i - 1) / 3) * 30))
      b:SetLabel(c.name .. T.Paint(C.faint, "  " .. c.skill)); b:SetSelected(c.read)
      b.tipTitle = c.name
      b.tipText = c.read and "LevelSmith knows your recipes here. Click to open the window." or "Click to open its window once, so LevelSmith can read the recipes you know."
      if c.read then read = read + 1; enchanter = enchanter or c.key == "enchanting" else unread[#unread + 1] = c.name end
    end
  end
  if #plan.crafts > 0 then y = y + math.ceil(min(6, #plan.crafts) / 3) * 30 + 4 end

  -- the second page: only when a profession that makes gear has been read
  local study = LS.StudyPlan(plan)
  if not F.chosen then F.learn = #plan.gear + #plan.send == 0 and #study.mine + #study.alts > 0 end
  local learn = study.crafts > 0 and F.learn
  for i, b in ipairs(F.tabs) do
    b:SetShown(study.crafts > 0)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", F, "TOPLEFT", 16 + (i - 1) * (TW + 6), -y)
    b:SetSelected((i == 2) == (learn or false))
  end
  if study.crafts > 0 then y = y + 24 + 8 else y = y + 4 end

  local function section(i, head, empty)
    F.heads[i]:SetText(head); F.heads[i]:Show()
    y = y + T.Place(F.heads[i], F, 16, y) + 5
    if empty then
      F.empty[i]:SetText(empty); F.empty[i]:Show()
      y = y + T.Place(F.empty[i], F, 16, y, SW - 32)
    end
  end
  local function row(u, right, info, state, tip, tip2)
    n = n + 1
    local r = F.rows[n]
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); r:Show()
    r.icon:SetIcon(u.icon); r.name:SetText(u.name); r.right:SetText(right); r.info:SetText(info); r.state:SetText(state)
    r.prof, r.rid, r.tipTitle, r.tip, r.tip2, r.study = u.prof, u.rid, u.name, tip, tip2, u.kind and u or nil
    -- a recipe to learn: what it adds on the right, where to get it below its name
    r.name:SetWidth(u.kind and 340 or SW - 210); r.right:SetWidth(u.kind and 224 or 150); r.info:SetWidth(u.kind and SW - 74 or SW - 170)
    y = y + ROWH
    return r
  end
  local function gain(u) return (u.big and T.Paint(C.good, "Big upgrade") or "Upgrade") .. " · " .. u.slotName .. (u.diff ~= "" and (" · " .. u.diff) or "") end
  local function missing(u) return u.short and u.short ~= "" and not u.have and ("You still need: " .. u.short) or nil end
  local function prof(u) return T.Paint(C.faint, LS.PROFS[u.prof].name) end

  if learn then
    local function add(u, whose)
      u.short = select(2, LS.MaterialsFor(u.rid))
      local r = row(u, T.Paint(u.big and C.good or C.text, u.slotName .. (u.diff ~= "" and " · " .. u.diff or "")),
        (u.at and T.Paint(C.warn, "At skill " .. u.at) .. " · " or "") .. T.Paint(C.info, LS.StudyText(u)), "",
        gain(u) .. "\n" .. LS.StudyText(u, true), u.short ~= "" and u.short and ("To craft it you still need: " .. u.short) or nil)
      r.name:SetText(u.name .. "   " .. whose)
    end
    local function pages(i, list, most)
      local at = F.at[i] < #list and F.at[i] or 0
      local last, b = min(#list, at + most), F.more[i]
      b:SetShown(#list > most)
      b:ClearAllPoints(); b:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -(y - 3))
      b:SetLabel(("%d to %d of %d"):format(at + 1, last, #list)); b.next = last < #list and last or 0
      b.tipTitle, b.tipText = "Show more", "Click for the next ones."
      return at + 1, last
    end
    local most = #study.alts > 0 and SHOW.learn or SHOW.learn + 3
    local from, to = pages(1, study.mine, most)
    section(1, "Learn and craft for yourself", #study.mine == 0 and "No recipe you could learn now beats what you wear or can already make." or nil)
    for i = from, to do add(study.mine[i], prof(study.mine[i])) end
    if #study.alts > 0 then
      y = y + 8
      from, to = pages(2, study.alts, SHOW.learn)
      section(3, "Learn and craft for your alts")
      for i = from, to do local u = study.alts[i]; add(u, T.Paint(ClassColor(u.wearer), "For " .. LS.AltName(u.wearer))) end
    end
    y = y + 10
    F.note:SetText((#unread > 0 and "Not read yet: " .. table.concat(unread, ", ") .. ". Click it above once. " or "")
      .. (#study.mine + #study.alts > 0 and "Click a row to go and get the recipe. Easy ones to get come first." or ""))
    y = y + T.Place(F.note, F, 16, y, SW - 32)
    F:SetHeight(y + 12)
    return
  end

  section(1, "Craft for yourself", #plan.crafts == 0 and "This character has no crafting profession yet."
    or read == 0 and "Click your professions above once each, so LevelSmith can read the recipes you know."
    or #plan.gear == 0 and "None of the gear you know how to make beats what you wear." or nil)
  for i = 1, min(SHOW.gear, #plan.gear) do
    local u = plan.gear[i]
    row(u, prof(u), gain(u), State(u), u.have and "It's in your bags: put it on." or "Click to show the recipe.", missing(u))
  end
  if enchanter or #plan.enchants > 0 then
    y = y + 8
    section(2, "Enchant your gear", #plan.enchants == 0 and "No enchant you know suits a piece you wear without one." or nil)
    for i = 1, min(SHOW.enchants, #plan.enchants) do
      local u = plan.enchants[i]
      row(u, prof(u), u.slotName .. " · " .. (u.scope and "no scope yet" or "no enchant yet"), State(u), u.text, missing(u) or "Click to show the recipe.")
    end
  end
  if #plan.send > 0 then
    y = y + 8
    section(3, "Make for your alts")
    for i = 1, min(SHOW.send, #plan.send) do
      local u = plan.send[i]
      row(u, T.Paint(ClassColor(u.wearer), "Send to " .. LS.AltName(u.wearer)), gain(u), State(u), "Mail it to " .. u.wearer.name .. ".", missing(u) or "Click to show the recipe.")
    end
  end
  if #plan.ask > 0 then
    y = y + 8
    section(4, "Your alts can make for you")
    for i = 1, min(SHOW.ask, #plan.ask) do
      local u = plan.ask[i]
      local r = row(u, T.Paint(ClassColor(u.maker), "Craft on " .. u.maker.name), gain(u), prof(u),
        "Log in on " .. u.maker.name .. ", craft it with " .. LS.PROFS[u.prof].name .. " and mail it to " .. (me.name or "") .. ".")
      r.rid = nil
    end
  end
  y = y + 10
  F.note:SetText((#unread > 0 and read > 0 and "Not read yet: " .. table.concat(unread, ", ") .. ". Click it above once. " or "")
    .. (#plan.alts > 0 and "Only recipes your characters know. More for your other characters on the Alts page."
      or "Only recipes you know. Log in on your other characters once each, and what you can make for each other shows here too."))
  y = y + T.Place(F.note, F, 16, y, SW - 32)
  F:SetHeight(y + 12)
end

function LS.ToggleGear(open)
  if F:IsShown() then if not open then F:Hide() end return end
  F:Show(); LS.GearUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("gearfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)
LS.RegisterCallback(function() LS.GearUpdate() end)
