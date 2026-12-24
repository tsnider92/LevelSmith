-- "What next": plain answers for the open profession, from your recipes, bags, gear and prices (Advisor.lua).
--   Do this next  - one recipe and why (a guaranteed point with your own materials first; never green).
--   Other recipes - every other recipe that still gives points: orange, yellow (with what buying would cost) and green you can
--                   make from your bags, each with what it earns or costs at today's prices (Show all for the full list).
--                   Click one to put it on the card. The craft card shows the first three.
--   Sell instead  - materials only your green and grey recipes still use, that none of your routes need later.
--   Upgrades      - gear you can craft that beats what you wear; enchants for slots that have none (enchanters).
-- The panel's What next button, the craft card's Other options link, or /ls advice opens it. Esc closes it.
local _, LS = ...
local T = LS.T
local C = T.C
local floor = math.floor

local SW, HEAD, ROWH = 440, 62, 40
local NROWS = 30

local F = T.Box(UIParent, "LevelSmithOptionsFrame")
LS.optionsFrame = F
F:SetWidth(SW)
F:SetFrameStrata("DIALOG")
F:SetClampedToScreen(true)
F:SetMovable(true); F:EnableMouse(true)
T.Skin(F, C.bg, C.border, true)
F:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "LevelSmithOptionsFrame") end

local hdr = CreateFrame("Frame", nil, F)
hdr:SetPoint("TOPLEFT", F, "TOPLEFT", 0, 0); hdr:SetPoint("TOPRIGHT", F, "TOPRIGHT", 0, 0); hdr:SetHeight(HEAD)
hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
hdr:SetScript("OnDragStart", function() F:StartMoving() end)
hdr:SetScript("OnDragStop", function() F:StopMovingOrSizing() end)
F.title = T.Text(hdr, 15, C.text); F.title:SetText("What next")
F.title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -13)
F.sub = T.Text(hdr, 11, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(SW - 60)
F.sub:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -33)
F.close = T.IconButton(hdr, 20, "close", "Close")
F.close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -10, -12)
T.OnClick(F.close, function() F:Hide() end)
F.rule = T.Hairline(F)
F.rule:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -HEAD); F.rule:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -HEAD)

-- The "Do this next" box
local B = CreateFrame("Frame", nil, F)
F.best = B
B:SetWidth(SW - 24)
B.bg = B:CreateTexture(nil, "BACKGROUND"); B.bg:SetAllPoints(); B.bg:SetColorTexture(1, 1, 1, 0.05)
B.bar = B:CreateTexture(nil, "ARTWORK"); B.bar:SetPoint("TOPLEFT"); B.bar:SetPoint("BOTTOMLEFT"); B.bar:SetWidth(3)
B.head = T.Text(B, 10, C.faint); B.head:SetPoint("TOPLEFT", B, "TOPLEFT", 14, -10); B.head:SetText("DO THIS NEXT")
B.icon = T.Icon(B, 34); B.icon:SetPoint("TOPLEFT", B, "TOPLEFT", 14, -28)
B.name = T.Text(B, 14, C.text); B.name:SetWordWrap(false); B.name:SetWidth(SW - 90)
B.name:SetPoint("TOPLEFT", B, "TOPLEFT", 58, -28)
B.why = T.Text(B, 11, C.dim); B.why:SetWidth(SW - 90)
B.why:SetPoint("TOPLEFT", B, "TOPLEFT", 58, -48)
B.use = T.Button(B, 190, 22, "Put it on the craft card", "primary")
B.use:SetPoint("BOTTOMLEFT", B, "BOTTOMLEFT", 58, 10)
T.OnClick(B.use, function()
  if B.learn then LS.GoLearn(B.learn)
  elseif B.train then if LS.navTarget then LS.NavStop() else LS.GoTrainer() end
  elseif B.rid then LS.PickOption(B.rid) end
end)
T.OnAccent(function() B.use:Restyle() end)

-- Section headings and rows, laid out each update
local heads = {}
local function Head(i)
  if not heads[i] then heads[i] = T.Text(F, 10, C.faint) end
  return heads[i]
end
F.heads = heads
F.rows = {}
for i = 1, NROWS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(SW - 24, ROWH)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
  r.icon = T.Icon(r, 24); r.icon:SetPoint("LEFT", r, "LEFT", 8, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -5); r.name:SetWidth(SW - 180)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -22); r.info:SetWidth(SW - 80)
  r.right = T.Text(r, 11, C.gold); r.right:SetJustifyH("RIGHT"); r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -5); r.right:SetWidth(120)
  r:SetScript("OnEnter", function(self)
    self.hl:Show()
    if self.tip then T.ShowTip(self, "ANCHOR_RIGHT", self.tipTitle or "", self.tip) end
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self)
    if T.Click then T.Click() end
    if self.farm then LS.GoFarm(self.farm)
    elseif self.nav then LS.NavTo({ name = self.nav.name, zone = self.nav.zone, map = self.nav.map, x = self.nav.x, y = self.nav.y, title = self.nav.name .. " (LevelSmith)" })
    elseif self.open then LS.OpenRecipe(self.open, self.openName)
    elseif self.rid then LS.PickOption(self.rid) end
  end)
  r:Hide()
  F.rows[i] = r
end

-- "Show all": every recipe that gives points, right here in the window
F.more = CreateFrame("Button", nil, F)
F.more:SetSize(SW - 32, 18)
F.more.text = T.Text(F.more, 11, C.info); F.more.text:SetPoint("LEFT", F.more, "LEFT", 0, 0)
F.more:SetScript("OnClick", function() if T.Click then T.Click() end; F.showAll = not F.showAll; LS.OptionsUpdate() end)
F.more:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1, 1) end)
F.more:SetScript("OnLeave", function(self) local c = C.info; self.text:SetTextColor(c[1], c[2], c[3], 1) end)
F.more:Hide()

F.rule2 = T.Hairline(F)
F.note = T.Text(F, 10, C.faint); F.note:SetWidth(SW - 32)
F.auto = T.Button(F, SW - 32, 24, "Let the craft card follow this advice: off")
F.auto.tipTitle = "Follow this advice"
F.auto.tipText = "On: when the guide's recipe would cost you gold or isn't a sure point, the craft card switches to the recipe in Do this next. "
  .. "It never picks green, and it uses your own materials first."
T.OnClick(F.auto, function() LS.SetSmart(not LS.SmartOn()); LS.OptionsUpdate() end)
F.guide = T.Button(F, 200, 24, "Use the guide's recipe")
F.guide.tipTitle = "Use the guide's recipe"
F.guide.tipText = "Undo your pick for this step: the craft card goes back to the guide's recipe."
T.OnClick(F.guide, function() LS.PickOption(nil) end)
F.done = T.Button(F, 90, 24, "Close")
T.OnClick(F.done, function() F:Hide() end)

local function DiffRGB(kind)
  local d = T.DIFF and T.DIFF[kind == "sure" and "optimal" or "medium"]
  if d then return d[1], d[2], d[3] end
  return 1, 0.6, 0.2
end

-- No recipe gives a point until a rank is trained (not learned yet, or at a skill cap): the box says which, where, and when.
local function TrainBox(st)
  local t = st.training
  local tr, late = t.trainer, t.status == "level"
  B.head:SetText("TRAIN FIRST")
  B.icon:SetIcon(st.icon)
  B.name:SetText(t.rank .. " " .. (st.prof or ""))
  B.why:SetText((st.unlearned and "Crafting starts once you've learned it" or ("No recipe gives you points at " .. t.capSkill .. " until you learn it")) .. ". "
    .. (late and ("It needs character level " .. t.minLevel .. ", and you are level " .. t.level .. ". ") or "")
    .. (t.how and (t.how .. ". ") or "")
    .. (tr and (tr.name .. (tr.zone and (", " .. tr.zone) or "") .. ".") or ""))
  B.bar:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
  B.use:SetLabel(LS.navTarget and "Stop navigation" or "Go there")
  B.use:SetStyle(LS.navTarget and "danger" or "primary")
  B.use.tipTitle = LS.navTarget and "Stop navigation" or "Go there"
  B.use.tipText = LS.navTarget and "Puts the directions away." or (tr and ("Shows the way to " .. tr.name .. ".") or nil)
  B.use:SetShown(tr ~= nil)
end

-- The route's recipe for now isn't learned: go and get it, rather than spend materials on something you already know.
local function LearnBox(st)
  local e = st.learn
  B.head:SetText("LEARN THIS FIRST")
  B.icon:SetIcon(st.step.icon or st.icon)
  B.name:SetText(e.name)
  B.why:SetText("The best recipe from here to skill " .. st.step.to .. ", and you don't know it yet. "
    .. LS.LearnText(e))
  B.bar:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
  B.use:SetLabel(LS.navTarget and "Stop navigation" or "Go learn it")
  B.use:SetStyle(LS.navTarget and "danger" or "primary")
  B.use.tipTitle, B.use.tipText = nil, nil
  B.use:SetShown(e.trainer ~= nil)
end

function LS.OptionsUpdate()
  if not F:IsShown() then return end
  local st = LS.state
  local adv = LS.Advice and LS.Advice(true, st and st.skill, st and st.step and st.step.guideSpell)
  F.sub:SetText((LS.PROFNAME or "") .. (st and st.skill and ("   ·   skill " .. floor(st.skill)) or "") .. "   ·   from your recipes, bags and prices")
  for _, r in ipairs(F.rows) do r:Hide(); r.rid = nil; r.tip = nil; r.open = nil; r.openName = nil; r.nav = nil; r.farm = nil end
  for _, h in ipairs(heads) do h:Hide() end
  F.more:Hide()
  local y = HEAD + 10
  local ri, hi = 0, 0
  local gearTab = F.tab == "gear"                                  -- the More window's Gear tab: upgrades only
  local function heading(text)
    hi = hi + 1
    local h = Head(hi)
    h:SetText(text); h:ClearAllPoints(); h:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -y); h:Show()
    y = y + 16
  end
  local function row(icon, name, info, right, rid, tipTitle, tip)
    ri = ri + 1
    local r = F.rows[ri]
    if not r then return end
    r.icon:SetIcon(icon); r.name:SetText(name); r.info:SetText(info or ""); r.right:SetText(right or "")
    r.rid, r.tipTitle, r.tip = rid, tipTitle, tip
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); r:Show()
    y = y + ROWH
  end

  local train = st and (st.capped or st.unlearned) and st.training and not gearTab
  local learn = st and not train and not gearTab and st.learn or nil
  B.train, B.learn = train and true or nil, learn
  if train or learn then
    B.rid = nil
    if learn then LearnBox(st) else TrainBox(st) end
    B:ClearAllPoints(); B:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
    B:SetHeight(52 + (B.why:GetStringHeight() or 14) + ((learn or st.training).trainer and 36 or 6))
    B:Show()
    y = y + B:GetHeight() + 10
  end

  if not adv and learn then
    F.note:SetText("Open your profession window to see which recipes you know give points until then.")
  elseif not adv and train then
    F.note:SetText(st.unlearned and "Once you've learned it, open its window to see every recipe that gives you points here."
      or "Open your profession window to see which recipes give you points after that.")
  elseif not adv then
    B:Hide()
    heading("OPEN YOUR " .. string.upper(LS.PROFNAME or "PROFESSION") .. " WINDOW")
    F.note:SetText("What next reads your recipes, bags and gear from the open profession window.")
  else
    local np = adv.next
    local best = np.best
    if gearTab then B:Hide() elseif not (train or learn) then
    B:ClearAllPoints(); B:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
    local onCard
    B.head:SetText("DO THIS NEXT")
    B.use:SetLabel("Put it on the craft card"); B.use:SetStyle("primary")
    B.use.tipTitle = "Put it on the craft card"
    B.use.tipText = "The craft card shows this recipe for the current step, with its materials. Use the guide's recipe goes back."
    if best then
      local o = best.o
      B.rid = o.id
      B.icon:SetIcon(o.icon)
      B.name:SetText(o.name .. (best.guide and T.Paint(C.faint, "   the guide's recipe") or ""))
      B.why:SetText(best.why)
      B.bar:SetColorTexture(DiffRGB(best.kind))
      onCard = st and st.step and st.step.spell == o.id
      B.use:SetShown(not onCard)
    else
      B.rid = nil
      B.icon:SetIcon(st and st.step and st.step.icon)
      B.name:SetText("No sure point right now")
      B.why:SetText("Nothing you know is orange, and no yellow recipe can be made from your own materials. Follow the guide's recipe and buy its materials, or train your next rank if it's ready.")
      B.bar:SetColorTexture(0.5, 0.5, 0.55, 1)
      B.use:Hide()
      onCard = true
    end
    B:SetHeight(52 + (B.why:GetStringHeight() or 14) + (onCard and 6 or 36))
    B:Show()
    y = y + B:GetHeight() + 10
    end

    if not gearTab and #(adv.writs or {}) > 0 then
      heading("WRITS AND ORDERS")
      for i = 1, math.min(3, #adv.writs) do
        local w = adv.writs[i]
        local info = w.rid and ((w.can or 0) > 0 and ("You know it and can make " .. w.can .. " now.") or "You know it; you're short of materials.")
          or "Not one of your " .. (LS.PROFNAME or "") .. " recipes."
        row(w.rid and LS.state and LS.state.step and LS.state.step.icon or 134943, w.item .. T.Paint(C.faint, w.from == "writ" and "   Craftsman's Writ" or "   quest"),
          info, nil, nil, w.item, (w.from == "writ" and "A Craftsman's Writ in your bags asks for " or ("The quest " .. tostring(w.quest) .. " asks for ")) .. w.item .. (w.from == "writ" and ". Each writ is a one-time quest; Expert writs need character level 20 and Artisan writs level 35." or "")
          .. ". Deliver it for reputation with the merchant factions." .. (w.rid and " Click to show the recipe." or ""))
        local r = F.rows[ri]; if r and w.rid then r.open, r.openName = w.rid, w.item end
      end
    end

    -- at a cap the best one isn't in the box, so it leads the list
    local others = np.others
    if (train or learn) and best then others = { best }; for _, c in ipairs(np.others) do others[#others + 1] = c end end
    if not gearTab and #others > 0 then
      heading(train and "THESE GIVE POINTS ONCE YOU'VE TRAINED" or learn and "UNTIL THEN: RECIPES YOU KNOW THAT GIVE POINTS" or "OTHER RECIPES THAT GIVE POINTS")
      local SHOWN = 5
      for i = 1, (F.showAll and #others or math.min(SHOWN, #others)) do
        local c = others[i]
        local o = c.o
        local right, money = nil, ""
        if o.net then                                                      -- per craft, at today's prices
          right = o.net <= 0 and T.Paint(C.good, "earns " .. T.Money(-o.net)) or T.Paint(C.warn, "costs " .. T.Money(o.net))
          money = o.net <= 0 and (" At today's prices the item sells for more than its materials (about " .. T.Money(-o.net) .. " a craft).")
            or (" At today's prices the materials cost about " .. T.Money(o.net) .. " more than the item sells for.")
        elseif o.value then
          right = T.Paint(C.faint, "sells " .. T.Money(o.value))
          money = " The item sells for about " .. T.Money(o.value) .. "."
        end
        local name = o.name .. (c.guide and T.Paint(C.faint, "   the guide's recipe") or "")
        if c.kind == "low" then name = T.Paint(C.dim, o.name) end
        row(o.icon, name, c.tag, right, o.id, o.name, (train and "Once you've trained. " or "") .. (c.why or c.tag) .. money .. " Click to put it on the craft card.")
      end
      if #others > SHOWN then
        F.more.text:SetText(F.showAll and "Show fewer" or ("Show all " .. #others .. " recipes"))
        F.more:ClearAllPoints(); F.more:SetPoint("TOPLEFT", F, "TOPLEFT", 52, -(y + 2)); F.more:Show()
        y = y + 24
      end
    end

    -- materials on your shopping list you can farm yourself: how, where, and what it saves; ones you can't yet say why
    local farm = adv.farm or {}
    if not gearTab and #farm > 0 then
      y = y + 4
      heading("FARM INSTEAD OF BUYING  ·  TO SKILL " .. (LS.NextBracket and LS.NextBracket(st and st.skill or 1) or LS.TOTAL))
      local shown, cant, order = 0, {}, {}
      -- materials you can farm in the same zone make one trip: one row for the trip
      local byId, done = {}, {}
      for _, m in ipairs(farm) do byId[m.id] = m end
      for _, trip in ipairs(LS.FarmTrips and LS.FarmTrips(farm) or {}) do
        if #trip.items > 1 and shown < 4 then
          shown = shown + 1
          local names, labels, seenLabel, lines, goId, goWhere = {}, {}, {}, {}, nil, nil
          for _, o in ipairs(trip.items) do
            local m = byId[o.id] or o
            done[o.id] = true
            names[#names + 1] = T.Commas(m.missing) .. " " .. m.name
            if m.label and not seenLabel[m.label] then seenLabel[m.label] = true; labels[#labels + 1] = m.label end
            lines[#lines + 1] = T.Commas(m.missing) .. " " .. m.name .. ": " .. (LS.FARM[o.id] and LS.FARM[o.id].how or "")
            if not goId and m.learned and m.learned.zone == trip.zone then goId = o.id; goWhere = m.where end
          end
          local right = goId and T.Paint(C.info, "go there") or (trip.value > 0 and T.Paint(C.good, "saves " .. T.Money(trip.value))) or T.Paint(C.faint, "no price")
          -- one line: the names that fit, then "+N" (the counts are in the tooltip)
          local short, used = {}, 0
          for k, o in ipairs(trip.items) do
            local nm = (byId[o.id] or o).name or ""
            if k == 1 or used + #nm <= 34 then short[#short + 1] = nm; used = used + #nm + 2 end
          end
          local more = #trip.items - #short
          row(T.ItemIcon(trip.items[1].id), table.concat(short, ", ") .. (more > 0 and T.Paint(C.faint, "  +" .. more) or ""),
            LS.TripLabel(trip.items) .. " · " .. (goId and ("your spot: " .. goWhere) or trip.zone), right, nil,
            "Farm together in " .. trip.zone, "One trip for all of these:\n" .. table.concat(lines, "\n")
              .. (trip.value > 0 and ("\nBuying them would cost about " .. T.Money(trip.value) .. ".") or "")
              .. (goId and "\nClick to go to your best spot there." or ""))
          local r = F.rows[ri]; if r and goId then r.farm = goId end
        end
      end
      for _, m in ipairs(farm) do
        if m.ok and done[m.id] then
          -- already in a trip row
        elseif m.ok and shown < 4 then
          shown = shown + 1
          local right = m.learned and T.Paint(C.info, "go there") or (m.value and T.Paint(C.good, "saves " .. T.Money(m.value))) or T.Paint(C.faint, "no price")
          local lines = {}
          for _, l in ipairs(LS.FarmLines and LS.FarmLines(m.id) or {}) do lines[#lines + 1] = l[1] end
          local tip = table.concat(lines, "\n")
            .. (m.value and ("\nAt auction prices, " .. T.Commas(m.missing) .. " cost about " .. T.Money(m.value) .. ".") or "")
            .. (m.learned and "\nClick to go to your best spot." or "")
          row(T.ItemIcon(m.id), T.Commas(m.missing) .. " " .. m.name, m.label .. ((m.where or "") ~= "" and (" · " .. (m.learned and "your spot: " or "") .. m.where) or ""),
            right, nil, m.name, tip)
          local r = F.rows[ri]; if r and m.learned then r.farm = m.id end
        elseif not m.ok then
          if not cant[m.why] then cant[m.why] = {}; order[#order + 1] = m.why end
          table.insert(cant[m.why], m)
        end
      end
      for i = 1, math.min(#order, shown > 0 and 1 or 2) do                -- what you can't farm yet: one row per reason
        local why, ms = order[i], cant[order[i]]
        local names, cost = {}, 0
        for k, m in ipairs(ms) do if k <= 2 then names[#names + 1] = m.name end; cost = m.value and (cost + m.value) or cost end
        local name = table.concat(names, ", ") .. (#ms > 2 and (" +" .. (#ms - 2)) or "")
        row(T.ItemIcon(ms[1].id), T.Paint(C.dim, name), why .. " · buy " .. (#ms == 1 and "it" or "them") .. " instead",
          cost > 0 and T.Paint(C.faint, "buy " .. T.Money(cost)) or T.Paint(C.faint, "buy"), nil, name,
          "You can't farm " .. (#ms == 1 and "it" or "these") .. " yet: " .. why .. ". Buy " .. (#ms == 1 and "it" or "them")
            .. " at the auction house" .. (cost > 0 and (" (about " .. T.Money(cost) .. ")") or "") .. ", or ask a friend who has the skill.")
      end
    end

    if not gearTab and #adv.sell > 0 then
      y = y + 4
      heading("SELL INSTEAD")
      for _, s in ipairs(adv.sell) do
        row(T.ItemIcon(s.id), s.name .. T.Paint(C.faint, "  x" .. T.Commas(s.have)),
          "Only your green and grey recipes use it, and your routes don't need it.",
          s.value and T.Money(s.value) or T.Paint(C.faint, "no price"), nil, s.name,
          s.each and ((s.src == "auction" and "About " or "A vendor pays ") .. T.Money(s.each) .. " each.") or "No price yet: scan the auction house with Auctionator.")
      end
    end

    -- gear you can make (crafted gear, then class items), then enchants: each its own list, so neither crowds out the other
    local gear, ench = {}, {}
    for _, u in ipairs(adv.gear or {}) do gear[#gear + 1] = u end
    for _, u in ipairs(adv.classItems or {}) do gear[#gear + 1] = u end
    for _, e in ipairs(adv.enchants or {}) do ench[#ench + 1] = e end
    for _, part in ipairs(gearTab and { { "GEAR YOU CAN MAKE  ·  FOR YOUR " .. string.upper(LS.L10N.Tr(LS.SpecName and LS.SpecName() or "")), gear, 5 },
                            { "ENCHANTS FOR YOUR GEAR", ench, 3 } } or {}) do
      local ups = part[2]
      if #ups > 0 then
      y = y + 4
      heading(part[1])
      for i = 1, math.min(part[3], #ups) do
        local u = ups[i]
        if u.ask then
          row(u.icon, u.name, u.text, T.Paint(C.faint, "ask " .. (u.maker or "a crafter")), nil, u.name,
            u.text .. " Ask " .. (u.maker or "a crafter") .. " in Trade chat, or look on the auction house.")
        else
          row(u.icon, u.name, u.text, (u.can or 0) > 0 and T.Paint(C.good, "can make now") or T.Paint(C.faint, "needs materials"), nil, u.name,
            u.text .. ((u.can or 0) > 0 and " You have the materials." or " Check its materials in your profession window.") .. " Click to show it in your profession window.")
          local r = F.rows[ri]; if r then r.open, r.openName = u.rid, u.name end
        end
      end
      end
    end
    -- Merchant's Favor: balance, where it buys recipes, and the Certification near 300
    local camp = LS.FavorCamp and LS.FavorCamp()
    if camp and not gearTab then
      y = y + 4
      heading("MERCHANT'S FAVOR")
      local bal = adv.favor
      row(134943, (bal and (T.Commas(bal) .. " Merchant's Favor") or "Merchant's Favor"),
        "Recipe vendor for every profession at " .. camp.name .. ".", T.Paint(C.info, "go there"), nil, camp.name,
        "Fill Waylaid Crates and hand them in at " .. camp.name .. " (" .. camp.zone .. ") for Merchant's Favor. Its " .. (LS.PROFNAME or "")
          .. " vendor sells extra recipes: many for 30 to 45 Favor, others need Friendly or Honored. Click to go there.")
      local r = F.rows[ri]; if r then r.nav = camp end
      if st and st.skill and st.skill >= 275 then
        row(134943, (LS.PROFNAME or "") .. " Certification", "At 300: a title for every character of yours with " .. (LS.PROFNAME or "") .. " at 300.",
          T.Paint(C.faint, "1,000 Favor"), nil, "Profession Certification",
          "Sold by the same vendor for 1,000 Merchant's Favor, no reputation needed. Use it once your skill is 300.")
      end
    end
    F.note:SetText(gearTab and ((#gear + #ench == 0) and "Nothing you can make beats what you wear right now. Upgrades show here as your skill grows." or
      "Judged for your spec from your talents. Crafted gear comes from the open profession's recipes.")
      or train and "Learn the rank first: crafting before it uses up materials for no points."
      or "Do this next never picks green (a point now and then) or yellow you'd have to buy for. They're listed so you can choose them yourself.")
  end

  y = y + 6
  F.rule2:ClearAllPoints(); F.rule2:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y); F.rule2:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -y)
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -(y + 10))
  local by = y + 10 + (F.note:GetStringHeight() or 24) + 10
  local picked = LS.PDB().pick ~= nil
  F.auto:SetShown(not gearTab); F.guide:SetShown(not gearTab and picked)
  if gearTab then F.done:ClearAllPoints(); F.done:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -by); F:SetHeight(by + 24 + 16) return end
  F.auto:SetLabel("Let the craft card follow this advice: " .. (LS.SmartOn() and "on" or "off"))
  F.auto:SetSelected(LS.SmartOn())
  F.auto:ClearAllPoints(); F.auto:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -by)
  by = by + 32
  F.guide:ClearAllPoints(); F.guide:SetPoint("TOPLEFT", F, "TOPLEFT", 16, -by)
  F.done:ClearAllPoints(); F.done:SetPoint("TOPRIGHT", F, "TOPRIGHT", -16, -by)
  F:SetHeight(by + 24 + 16)
end

function LS.ToggleOptions(open)
  if LS.NoRecipes() then return end
  if open then F:Show(); LS.OptionsUpdate() return end
  if F:IsShown() then F:Hide() else F:Show(); LS.OptionsUpdate() end
end
F:SetScript("OnShow", function() F:SetAlpha(0); T.Tween("optfade", 0.15, function(p) F:SetAlpha(p) end, function() F:SetAlpha(1) end) end)

-- Chat version (/ls advice chat).
