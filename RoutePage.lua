-- The Route page (desktop only): every step to 75, 150, 225 or 300 on one page, with what each still costs you, the training stops
-- between them and the skill your gold reaches. Costs come from the shopping list (LS.ShopList), so both always agree: what's in your
-- bags counts for the first steps first, and what a step makes for a later one isn't bought again.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min = math.floor, math.max, math.min

local SW, HEAD, ROWH, VIS = 640, 144, 38, 9
local ENDS = { 75, 150, 225, 300 }

-- The numbers ---------------------------------------------------------------------------------------------------------
-- { skill, to, steps = { ... }, cost, unpriced, recipes, back, gold, reach } for the profession on screen. A step is { from, to, name, crafts,
-- mats, cost, unpriced, total, learn, recipe, cheaper }, a training stop { train = rank, ... }.
function LS.RouteTo(target)
  LS.Detect()
  if LS.P.gather then return nil end
  local skill = floor(LS.ReadSkill() or 1)
  local R = { skill = skill, to = target, steps = {}, cost = 0, unpriced = 0, recipes = 0, gold = GetMoney and GetMoney() or 0 }
  if skill >= target then R.past = true return R end
  local names, learn = {}, {}
  for _, e in ipairs(LS.RouteRecipes(1, LS.TOTAL)) do names[e.key] = e end
  for _, e in ipairs(LS.RouteRecipes(skill, target)) do if not e.known then learn[e.key] = e end end
  local cap = LS.PDB().maxSkill or 0
  local level = UnitLevel and UnitLevel("player") or 1
  local before, missing, total = 0, 0, 0
  local waiting = {}
  for _, t in ipairs(LS.TRAINING) do
    if t.capSkill < target and cap <= t.capSkill and skill <= t.capSkill then waiting[#waiting + 1] = t end
  end
  for _, s in ipairs(LS.route) do
    if skill < s[2] and s[1] < target then
      while waiting[1] and waiting[1].capSkill < min(s[2], target) do      -- before the step that goes past the old cap
        local t = table.remove(waiting, 1)
        R.steps[#R.steps + 1] = { train = t.rank, at = t.capSkill, minLevel = t.minLevel, low = level < t.minLevel, how = t.how, trainer = LS.PickTrainer(t.rank) }
      end
      local to = min(s[2], target)
      local lo = max(skill, s[1])
      local _, _, sum = LS.ShopList(LS.prof, skill, to)
      local key = LS.StepKey(s)
      local row = { from = lo, to = to, name = (names[key] or {}).name or s.name, makes = s.makes, step = s,
                    spell = (names[key] or {}).spell, crafts = max(1, math.ceil(s[4] * (to - lo) / (s[2] - s[1]))), mats = {} }
      for _, m in ipairs(s.m) do row.mats[#row.mats + 1] = { id = m[1], name = LS.ItemName(m[1]), need = m[2] * row.crafts } end
      row.cost, row.unpriced = max(0, sum.cost - before), max(0, sum.unpriced - missing)
      before, missing = max(before, sum.cost), max(missing, sum.unpriced)
      row.learn, learn[key] = learn[key], nil
      row.recipe = row.learn and row.learn.cost
      if row.recipe then R.recipes = R.recipes + row.recipe end
      total = total + row.cost + (row.recipe or 0)
      row.total = total
      row.cheaper = LS.StepCheaper(s, skill)
      R.steps[#R.steps + 1] = row
      R.back = sum.back
    end
  end
  R.cost, R.unpriced = total, missing
  -- how far the gold goes: through whole steps, then as much of the next one as it buys
  local left = R.gold
  for _, r in ipairs(R.steps) do
    if not r.train then
      local need = r.cost + (r.recipe or 0)
      if need <= left then left, R.reach = left - need, r.to
      else
        local mats = left - (r.recipe or 0)
        R.reach = mats > 0 and r.cost > 0 and floor(r.from + (r.to - r.from) * mats / r.cost) or r.from
        r.short = true
        break
      end
    end
  end
  return R
end

-- Days since the prices of these steps were scanned (the oldest one), where Auctionator says
local function PriceAge(R)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if LS.PriceSource() == "LevelSmith" then return LS.OwnPriceDays() end
  if not (api and type(api.GetAuctionAgeByItemID) == "function") then return nil end
  local old
  for _, r in ipairs(R.steps) do
    for _, m in ipairs(r.mats or {}) do
      local ok, days = pcall(api.GetAuctionAgeByItemID, "LevelSmith", m.id)
      if ok and type(days) == "number" and (not old or days > old) then old = days end
    end
  end
  return old
end

-- The window ----------------------------------------------------------------------------------------------------------
local F = T.Box(UIParent, "LevelSmithRouteFrame")
LS.routeFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true); F:EnableMouseWheel(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithRouteFrame") end
F.offset = 0

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13); F.title:SetText("Your route")
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60); F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.close = T.IconButton(hdr, 20, "close", "Close"); F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.pick = T.Segmented(hdr, { "To 75", "To 150", "To 225", "To 300" }, SW - 32, 22, function(i) F.target = i; F.offset = 0; LS.RouteUpdate() end)
F.pick:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -56)
F.costLabel = T.Text(hdr, 12, C.head); F.costLabel:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -90)
F.cost = T.Text(hdr, 15, C.gold); F.cost:SetWordWrap(false); F.cost:SetWidth(210); F.cost:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -104)
F.goldLabel = T.Text(hdr, 12, C.head); F.goldLabel:SetPoint("TOPLEFT", hdr, "TOPLEFT", 236, -90); F.goldLabel:SetText("Your gold reaches")
F.reach = T.Text(hdr, 15, C.text); F.reach:SetWordWrap(false); F.reach:SetWidth(SW - 252); F.reach:SetPoint("TOPLEFT", hdr, "TOPLEFT", 236, -104)
F.net = T.Text(hdr, 10, C.dim); F.net:SetWordWrap(false); F.net:SetWidth(SW - 32); F.net:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -125)
F.rule = T.Hairline(F)
F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

local function Tip(row)
  local r = row.r
  if r.train then
    T.ShowTip(row, "ANCHOR_RIGHT", "Train " .. r.train, "No skill points from crafting at " .. r.at .. " until you learn " .. r.train .. ".",
      r.trainer and (r.trainer.name .. ", " .. r.trainer.zone .. "\nClick for the way there.") or nil)
    return
  end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  LS.Tip():AddLine(r.name, 1, 1, 1)
  LS.Tip():AddLine("Craft " .. r.crafts .. " from skill " .. r.from .. " to " .. r.to .. ".", 0.8, 0.82, 0.9, true)
  for _, m in ipairs(r.mats) do
    local p = LS.PriceInfo(m.id)
    LS.Tip():AddDoubleLine(T.Commas(m.need) .. " " .. m.name, p and (T.Money(p) .. " each") or "no price", 0.9, 0.9, 0.9, 0.6, 0.62, 0.7)
  end
  if r.learn then LS.Tip():AddLine(LS.LearnText(r.learn), 1, 0.78, 0.31, true) end
  if r.cheaper then
    LS.Tip():AddLine(r.cheaper.name .. " from skill " .. r.cheaper.at .. " to " .. r.cheaper.to .. " saves about " .. T.Money(r.cheaper.saves) .. " at today's prices.", 0.38, 0.84, 0.52, true)
    LS.Tip():AddLine((r.cheaper.known and "You know this recipe." or r.cheaper.npc and ("Recipe: " .. r.cheaper.npc .. ".") or "Buy its recipe on the auction house."), 0.38, 0.84, 0.52, true)
  end
  LS.Tip():AddLine("The cost leaves out what's in your bags and what earlier steps make.", 0.6, 0.62, 0.7, true)
  if r.learn and r.learn.trainer then LS.Tip():AddLine("Click for the way to its trainer.", 0.6, 0.62, 0.7, true) end
  GameTooltip:Show()
end

F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -(HEAD + (i - 1) * ROWH))
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0)
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 65, 0)
  r.range = T.Text(r, 11, C.dim); r.range:SetWordWrap(false); r.range:SetWidth(56); r.range:SetPoint("TOPLEFT", r, "TOPLEFT", 6, -6)
  r.tag = T.Text(r, 9, C.gold); r.tag:SetWordWrap(false); r.tag:SetWidth(58); r.tag:SetPoint("TOPLEFT", r, "TOPLEFT", 6, -21)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetWidth(390); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 96, -5)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(400); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 96, -21)
  r.cost = T.Text(r, 12, C.dim); r.cost:SetWordWrap(false); r.cost:SetJustifyH("RIGHT"); r.cost:SetWidth(110); r.cost:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -5)
  r.sum = T.Text(r, 10, C.faint); r.sum:SetWordWrap(false); r.sum:SetJustifyH("RIGHT"); r.sum:SetWidth(96); r.sum:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -21)
  r:SetScript("OnEnter", function(self) self.bg:SetColorTexture(1, 1, 1, 0.07); Tip(self) end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, self.shade or 0); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    local x = self.r
    T.Click()
    if x.train then if x.trainer then LS.GoTrainer(x.train) end
    elseif x.learn and x.learn.trainer then LS.GoLearn(x.learn) end
  end)
  r:Hide()
  F.rows[i] = r
end
F.track = F:CreateTexture(nil, "ARTWORK"); T.Fill(F.track, C.line); F.track:SetWidth(3)
F.thumb = F:CreateTexture(nil, "OVERLAY"); F.thumb:SetWidth(3)
F.empty = T.Text(F, 12, C.dim); F.empty:SetJustifyH("CENTER"); F.empty:SetWidth(SW - 60); F.empty:SetPoint("TOP", F, "TOP", 0, -(HEAD + 40))
F.rule2 = T.Hairline(F)
F.note = T.Text(F, 10, C.faint); F.note:SetWidth(SW - 32)
-- other recipes that are cheaper at your prices, and the way back to the guide's own
F.save = T.Text(F, 12, C.good); F.save:SetWordWrap(false)
F.swap = T.Button(F, 200, 24, "", "primary")
T.OnClick(F.swap, function(self) LS.UseCheaper(self.use); LS.RouteUpdate() end)
F.shop = T.Button(F, 150, 24, "Shopping list", "primary")
T.OnClick(F.shop, function()
  local i = F.target or LS.RangeOf(LS.ReadSkill() or 1)
  LS.OpenPage("shop")
  LS.DB().shopAll = nil; LS.shopFrame.range = i; LS.ShopUpdate()
end)
F.compare = T.Button(F, 150, 24, "Compare professions")
T.OnClick(F.compare, function() LS.OpenPage("planner") end)
T.OnAccent(function() F.shop:Restyle(); F.swap:Restyle(); F.pick:Restyle() end)

-- The first of these texts that has room; the last one when none has. The tooltip always says it all.
local function Fit(fs, texts)
  for i, text in ipairs(texts) do
    fs:SetText(text)
    if i == #texts or (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0) <= fs:GetWidth() then return end
  end
end

local function PaintRow(r, x)
  r.r = x
  if x.train then
    r.shade = 0.05
    r.icon:SetIcon(LS.P.icon); r.icon:SetBorder(C.gold)
    r.range:SetText("by " .. x.at); r.tag:SetText("Train")
    r.name:SetText(T.Paint(C.gold, x.train .. " " .. LS.PROFNAME))
    local low, who = x.low and T.Paint(C.bad, "needs character level " .. x.minLevel), x.trainer and (x.trainer.name .. ", " .. x.trainer.zone)
    Fit(r.info, { (low and who) and (low .. "  ·  " .. who) or low or who or "", low or who and x.trainer.name or "" })
    r.cost:SetText(""); r.sum:SetText("")
  else
    r.shade = 0
    r.icon:SetIcon((x.makes and T.ItemIcon(x.makes)) or (x.spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(x.spell)) or LS.P.icon)
    r.icon:SetBorder(C.border)
    r.range:SetText(x.from .. "-" .. x.to)
    r.tag:SetText(x.learn and "Learn" or x.short and T.Paint(C.bad, "Gold ends") or "")
    r.name:SetText(T.Paint(C.dim, x.crafts .. "x ") .. x.name)
    if x.cheaper then r.info:SetText(T.Paint(C.good, "Cheaper: " .. x.cheaper.name .. ", saves " .. T.Money(x.cheaper.saves)))
    else
      local list = {}
      for _, m in ipairs(x.mats) do list[#list + 1] = T.Commas(m.need) .. " " .. m.name end
      local texts = { table.concat(list, ", ") }
      for i = #list - 1, 1, -1 do texts[#texts + 1] = table.concat(list, ", ", 1, i) .. ", +" .. (#list - i) end
      Fit(r.info, texts)
    end
    local cost = x.cost + (x.recipe or 0)
    if cost == 0 then r.cost:SetText(x.unpriced > 0 and T.Paint(C.faint, "no price") or T.Paint(C.good, "nothing to buy"))
    else r.cost:SetText((x.unpriced > 0 and T.Paint(C.faint, "at least ") or "") .. T.Money(cost)) end
    r.sum:SetText(x.total > cost and ("total " .. T.Money(x.total)) or "")
  end
  r.bg:SetColorTexture(1, 1, 1, r.shade)
end

local function Paint()
  local steps = F.data.steps
  local n = #steps
  local shown = max(4, min(VIS, n))
  F.offset = max(0, min(F.offset, max(0, n - shown)))
  for i, r in ipairs(F.rows) do
    local x = i <= shown and steps[F.offset + i]
    if x then PaintRow(r, x) end
    r:SetShown(x and true or false)
  end
  if n > shown then
    local h = shown * ROWH - 4
    local th = max(18, h * shown / n)
    F.track:ClearAllPoints(); F.track:SetPoint("TOPRIGHT", F, "TOPRIGHT", -5, -(HEAD + 2)); F.track:SetHeight(h); F.track:Show()
    F.thumb:ClearAllPoints(); F.thumb:SetPoint("TOPRIGHT", F, "TOPRIGHT", -5, -(HEAD + 2 + (h - th) * F.offset / (n - shown))); F.thumb:SetHeight(th)
    F.thumb:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 0.9); F.thumb:Show()
  else F.track:Hide(); F.thumb:Hide() end
  return shown
end
F:SetScript("OnMouseWheel", function(_, d) F.offset = F.offset - d; Paint() end)

function LS.RouteUpdate()
  if not F:IsShown() then return end
  if LS.IsGather() then F:Hide() return end
  local at = F.target or LS.RangeOf(LS.ReadSkill() or 1)
  local R = LS.RouteTo(ENDS[at])
  F.data = R
  F.pick:Select(at)
  F.sub:SetText(LS.PROFNAME .. "   ·   skill " .. R.skill .. "   ·   minus bags and bank")
  local prices = LS.PriceSource()
  F.empty:SetText(R.past and "You're past this range already." or "")
  F.empty:SetShown(R.past and true or false)
  F.costLabel:SetText("Still to buy")
  F.cost:SetText(R.past and "" or R.cost > 0 and ((R.unpriced > 0 and T.Paint(C.faint, "at least ") or "") .. T.Money(R.cost)) or T.Paint(C.faint, R.unpriced > 0 and "no prices yet" or "nothing to buy"))
  local all = R.reach and R.reach >= R.to
  local can = not R.past and R.cost > 0
  F.goldLabel:SetShown(can); F.reach:SetShown(can)
  if can then
    F.reach:SetText((R.unpriced > 0 and T.Paint(C.faint, "at most ") or "") .. T.Paint(all and C.good or C.warn, "skill " .. (R.reach or R.skill)) .. T.Paint(C.faint, "  with ") .. T.Money(R.gold))
  end
  local b = R.back
  F.net:SetText(can and b and (b.vendor > 0 or b.auction > 0) and (T.Paint(C.faint, "If you sell what you make: ") .. LS.Net(R.cost, b)) or "")
  local shown = Paint()
  local y = HEAD + shown * ROWH + 8
  local better, mine = LS.CheaperRoute(), LS.SwapWorth()
  local swapped = LS.PDB().swaps ~= nil
  F.save:SetShown(better or swapped and true or false); F.swap:SetShown(better or swapped and true or false)
  if better or swapped then
    F.save:SetText(better and "Other recipes would save about " .. T.Money(better.saves) .. " on the way to 300."
      or mine and mine < 0 and T.Paint(C.warn, "Prices changed: the guide's own route is cheaper again.")
      or mine and mine > 0 and "Your cheaper recipes save about " .. T.Money(mine) .. "." or "You're on your cheaper recipes.")
    F.swap.use = better and true or false
    F.swap:SetLabel(better and "Use the cheaper recipes" or "Back to the guide's route")
    F.save:ClearAllPoints(); F.save:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(y + 5)); F.save:SetWidth(SW - 250)
    F.swap:ClearAllPoints(); F.swap:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -y)
    y = y + 32
  end
  F.rule2:ClearAllPoints(); F.rule2:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); F.rule2:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -y)
  local note
  if not prices then note = "No prices yet. Go to an auction house and click Check prices on LevelSmith's card. LevelSmith never guesses prices."
  else
    local days = PriceAge(R)
    note = days and days >= 1 and T.Paint(C.warn, "Some prices are " .. days .. (days == 1 and " day old." or " days old.") .. " Check the auction house again before you buy.") .. " " or ""
    note = note .. "Trainer fees aren't counted." .. (R.unpriced > 0 and (" " .. R.unpriced .. (R.unpriced == 1 and " material has no price yet." or " materials have no price yet.")) or "")
  end
  F.note:SetText(note)
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(y + 10))
  y = y + 10 + (F.note:GetStringHeight() or 14) + 10
  F.shop:ClearAllPoints(); F.shop:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y)
  F.compare:ClearAllPoints(); F.compare:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -y)
  F:SetHeight(y + 24 + 16)
end

function LS.ToggleRoute(open)
  if F:IsShown() then if not open then F:Hide() end return end
  if LS.NoRecipes() then return end
  F.target, F.offset = nil, 0
  F:Show(); LS.RouteUpdate()
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("routefade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- bags and skill change often: once a second at most
local due
LS.RegisterCallback(function()
  if due or not F:IsShown() then return end
  due = true
  C_Timer.After(1, function() due = nil; LS.RouteUpdate() end)
end)
