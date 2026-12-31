-- At the mailbox (desktop only): your other characters, by class, level and profession, with what you carry that their professions need.
-- A click writes the full name in the letter and adds the items, in the amounts shown; you check it and press Send yourself. What was
-- sent counts as theirs from then on.
--   LS.SendPlan()  { { c, items = { { id, name, n, prof } } } }, who gets something first
local _, LS = ...
local T = LS.T
local C = T.C
local max, min, floor = math.max, math.min, math.floor
local W, HEAD, ROWH, VIS = 290, 54, 40, 9

local function InBags(id) return C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, false) or 0 end
local function Bound(id) local b = select(14, C_Item.GetItemInfo(id)); return b == 1 or b == 4 end

function LS.SendPlan()
  local friends = LS.ShopFriends()
  local me = table.remove(friends, 1)
  local mine, out, byChar = LS.Holdings({ mats = me.mats }), {}, {}
  LS.WithPool(mine, function() for _, p in ipairs(LS.ShopProfs(me)) do LS.PoolShop(mine, p.key, p.skill, true) end end)      -- your own route first
  for id, n in pairs(mine) do mine[id] = Bound(id) and 0 or min(n, InBags(id)) end
  -- everyone's next training before anyone's way to 300
  for _, c in ipairs(friends) do byChar[c] = { c = c, items = {}, at = {}, profs = LS.ShopProfs(c) }; out[#out + 1] = byChar[c] end
  for _, full in ipairs({ false, true }) do
    for _, c in ipairs(friends) do
      local b, pool = byChar[c], LS.Holdings(c)
      for _, it in ipairs(b.items) do pool[it.id] = (pool[it.id] or 0) + it.n end
      LS.WithPool(pool, function()
        for _, p in ipairs(c.noShop and {} or b.profs) do
          for _, e in ipairs((LS.PoolShop(pool, p.key, p.skill, full))) do
            local n = min(e.missing, mine[e.id] or 0)
            if n > 0 and not LS.IsVendorItem(e.id) then
              mine[e.id] = mine[e.id] - n
              local it = b.at[e.id]
              if not it then it = { id = e.id, name = e.name, n = 0, prof = p.key }; b.at[e.id] = it; b.items[#b.items + 1] = it end
              it.n = it.n + n
            end
          end
        end
      end)
    end
  end
  for i, b in ipairs(out) do b.order = i; table.sort(b.items, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.id < y.id end) end
  table.sort(out, function(x, y)
    if (#x.items > 0) ~= (#y.items > 0) then return #x.items > 0 end
    return x.order < y.order
  end)
  return out
end

-- The card --------------------------------------------------------------------------------------------------------------
local F = T.Box(UIParent, "LevelSmithMail")
LS.mailFrame = F
F:SetWidth(W); F:SetFrameStrata("HIGH"); F:SetClampedToScreen(true); F:EnableMouse(true); F:SetMovable(true)
F:RegisterForDrag("LeftButton"); F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
T.Skin(F, C.bg, C.border, true)
F:Hide()
F.title = T.Text(F, 13, C.text); F.title:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -11); F.title:SetText("Your characters")
F.sub = T.Text(F, 10, C.dim); F.sub:SetWordWrap(false); F.sub:SetWidth(W - 24); F.sub:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -30)
F.sub:SetText("Click one to fill in the letter.")
F.close = T.IconButton(F, 18, "close", "Close", "It comes back when you carry something another character needs.")
T.CloseOnStrip(F)
F.note = T.Text(F, 10, C.dim); F.note:SetWidth(W - 24)
F.offset = 0

-- Characters saved by an older version have their first name only. The game's own name completion knows your account's characters: take
-- the last name from there when just one fits. Never guess: a first name alone can be a stranger's.
function LS.WholeName(c)
  if c.whole then return true end
  local AC, flag = C_AutoComplete, Enum and Enum.AutoCompleteEntryFlag and Enum.AutoCompleteEntryFlag.AccountCharacter
  if not (c.name and AC and AC.GetAutoCompleteResults and flag) then return false end
  local ok, list = pcall(AC.GetAutoCompleteResults, c.name, 20, #c.name, true, flag, 0)
  if not ok or type(list) ~= "table" then return false end
  local join, taken, found, n = LS.NameJoin(), {}, nil, 0
  for _, o in pairs(LS.DB().chars or {}) do if type(o) == "table" and o.whole and o.name then taken[o.name:lower()] = true end end
  for _, r in ipairs(list) do
    local name = type(r) == "table" and r.name
    if type(name) == "string" then
      if join ~= "-" then name = name:match("^[^-]+") or name end                 -- without a realm
      local key = name:lower()
      if key:sub(1, #c.name + #join) == (c.name .. join):lower() and not taken[key] then taken[key] = true; found, n = name, n + 1 end
    end
  end
  if n ~= 1 then return false end
  c.name, c.whole = found, true
  return true
end
local function WholeNames() for _, c in ipairs(LS.Alts()) do LS.WholeName(c) end end
C_Timer.After(6, function() pcall(WholeNames) end)

-- Filling the letter --------------------------------------------------------------------------------------------------------
-- Whole stacks first. When the last one is too big, the right number goes into an empty bag slot and is added from there, so a letter
-- never holds more than the card says. The game needs a moment after each step, so this runs as a routine that waits for it.
local SLOTS = ATTACHMENTS_MAX_SEND or 12
local ours, job = {}, nil                                          -- letter slot > item id we put there
local function Letter(id)                                          -- how many of it are in the letter, and how many slots are free
  local n, free = 0, 0
  for i = 1, SLOTS do
    local _, item, _, count = GetSendMailItem(i)
    if not item then free = free + 1 elseif item == id then n = n + (tonumber(count) or 0) end
  end
  return n, free
end
local function FreeSlot() for i = 1, SLOTS do local _, item = GetSendMailItem(i); if not item then return i end end end
local function Stacks(id)                                          -- loose stacks in the bags, biggest first; and an empty slot of a normal bag
  local CC, out, eb, es = C_Container, {}, nil, nil
  for bag = 0, NUM_BAG_SLOTS or 4 do
    local _, family = CC.GetContainerNumFreeSlots(bag)
    for slot = 1, CC.GetContainerNumSlots(bag) or 0 do
      local i = CC.GetContainerItemInfo(bag, slot)
      if not i then if not eb and (family or 0) == 0 then eb, es = bag, slot end
      elseif i.itemID == id and not i.isLocked and not i.isBound then out[#out + 1] = { bag = bag, slot = slot, n = i.stackCount or 1 } end
    end
  end
  table.sort(out, function(a, b) return a.n > b.n end)
  return out, eb, es
end
local function Wait(test)                                          -- inside the routine: until it's so, at most 3 seconds
  for _ = 1, 30 do
    if test() then return true end
    coroutine.yield()
  end
  return false
end
local function Attach(id, bag, slot, n)
  local at, before = FreeSlot(), Letter(id)
  if not at then return false end
  C_Container.PickupContainerItem(bag, slot)
  ours[at] = id                                                   -- noted before the wait: another click may end this routine
  ClickSendMailItemButton(at)
  local ok = Wait(function() return Letter(id) >= before + n end)
  if not ok then ours[at] = nil; ClearCursor() end
  return ok
end
local function Fill(b)
  ClearCursor()
  for i, id in pairs(ours) do                                       -- what the last click put in, for someone else: also what is still on its way
    for _ = 1, 10 do if select(2, GetSendMailItem(i)) then break end coroutine.yield() end
    local _, item = GetSendMailItem(i)
    if item == id then ClickSendMailItemButton(i, true); Wait(function() return not select(2, GetSendMailItem(i)) end) end
  end
  ours = {}
  coroutine.yield()
  local why
  for _, it in ipairs(b.items) do
    while true do
      local inside, free = Letter(it.id)
      local need = it.n - inside
      if need <= 0 then break end
      if free == 0 then return "full" end
      local stacks, eb, es = Stacks(it.id)
      local pick
      for _, s in ipairs(stacks) do if s.n <= need then pick = s break end end
      if pick then
        if not Attach(it.id, pick.bag, pick.slot, pick.n) then why = "part" break end
      else
        local big = stacks[#stacks]
        if not big then why = "part" break end
        if not eb then why = why or "bags" break end
        C_Container.SplitContainerItem(big.bag, big.slot, need)
        C_Container.PickupContainerItem(eb, es)
        local ok = Wait(function() local i = C_Container.GetContainerItemInfo(eb, es); return i and i.itemID == it.id and i.stackCount == need and not i.isLocked end)
        if not ok then ClearCursor() end
        if not (ok and Attach(it.id, eb, es, need)) then why = "part" break end
      end
    end
  end
  return why or "done"
end
local SAY = {
  busy = "Adding the items...",
  done = "Items added. Check the name and the items, then press Send.",
  full = "The letter is full. Press Send, then click again for the rest.",
  bags = "Some items need a free bag slot to split a stack. Make room, then click again.",
  part = "Some items couldn't be added. Check the letter before you press Send.",
  name = "Log in once with this character, so LevelSmith learns its last name.",
}
local function Stop() job = nil; if F.state == "busy" then F.state = nil end end
local function Step(run)
  if job ~= run then return end
  if not (MailFrame:IsShown() and SendMailNameEditBox:GetText() == F.to.name) then ClearCursor(); Stop(); LS.MailUpdate() return end
  local ok, state = coroutine.resume(run)
  if coroutine.status(run) ~= "dead" then C_Timer.After(0.1, function() Step(run) end) return end
  job = nil
  if not ok then ClearCursor(); F.state = "part"; if geterrorhandler then geterrorhandler()(state) end else F.state = state end
  LS.MailUpdate()
end

function LS.WriteTo(b)
  local c = b.c
  if not (MailFrame and MailFrame:IsShown() and SendMailNameEditBox) then return end
  Stop()
  F.to, F.state = c, nil
  if not LS.WholeName(c) then F.state = "name"; LS.MailUpdate() return end
  if not (SendMailFrame and SendMailFrame:IsShown()) and MailFrameTab_OnClick then MailFrameTab_OnClick(nil, 2) end
  SendMailNameEditBox:SetText(c.name)
  if (#b.items > 0 or next(ours)) and C_Container and ClickSendMailItemButton and GetSendMailItem then
    F.state = #b.items > 0 and "busy" or nil
    local empty = #b.items == 0
    job = coroutine.create(function() local s = Fill(b); return not empty and s or nil end)
    Step(job)
  end
  LS.MailUpdate()
end

F.rows = {}
for i = 1, VIS do
  local r = CreateFrame("Button", nil, F)
  r:SetSize(W - 12, ROWH); r:SetPoint("TOPLEFT", F, "TOPLEFT", 6, -(HEAD + (i - 1) * ROWH))
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0.07); r.bg:Hide()
  r.on = r:CreateTexture(nil, "BACKGROUND"); r.on:SetAllPoints(); r.on:SetColorTexture(C.head[1], C.head[2], C.head[3], 0.18); r.on:Hide()
  r.icon = T.Icon(r, 28); r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetWidth(228); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -6)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(228); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 42, -23)
  r:SetScript("OnEnter", function(self)
    self.bg:Show()
    local b = self.b
    if not b then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    LS.Tip():AddLine(LS.AltName(b.c), 1, 1, 1)
    for _, it in ipairs(b.items) do LS.Tip():AddDoubleLine(T.Commas(it.n) .. "x " .. it.name, LS.PROFS[it.prof].name, 1, 1, 1, 0.8, 0.82, 0.9) end
    if #b.items == 0 then
      for _, p in ipairs(b.profs) do LS.Tip():AddDoubleLine(LS.PROFS[p.key].name, tostring(floor(p.skill)), 0.8, 0.82, 0.9, 1, 1, 1) end
    end
    LS.Tip():AddLine(not b.c.whole and SAY.name or #b.items > 0 and "Click to put its name and these items in the letter. You press Send."
      or "Click to write its name in the letter.", 0.6, 0.62, 0.7, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.bg:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self) T.Click(); LS.WriteTo(self.b) end)
  r:Hide(); F.rows[i] = r
end
F:EnableMouseWheel(true)
F:SetScript("OnMouseWheel", function(_, d) F.offset = F.offset - d; LS.MailUpdate() end)

function LS.MailUpdate()
  if not (MailFrame and MailFrame:IsShown()) then F:Hide() return end
  local plan = LS.SendPlan()
  if #plan == 0 or F.closed or LS.DB().mailShut and #plan[1].items == 0 then F:Hide() return end
  local shown = min(VIS, #plan)
  F.offset = max(0, min(F.offset, #plan - shown))
  for i, r in ipairs(F.rows) do
    local b = i <= shown and plan[i + F.offset] or nil
    r.b = b; r:SetShown(b and true or false)
    if b then
      local parts = {}
      for k, it in ipairs(b.items) do parts[k] = T.Commas(it.n) .. "x " .. it.name end
      if #parts == 0 then for k, p in ipairs(b.profs) do parts[k] = LS.PROFS[p.key].name end end
      r.icon:SetIcon(LS.ClassIcon(b.c)); r.name:SetText(T.Paint(LS.ClassColor(b.c), LS.AltName(b.c)))
      r.info:SetText(#b.items > 0 and T.Paint(C.text, table.concat(parts, ", ")) or #parts > 0 and table.concat(parts, ", ") or T.Paint(C.faint, "no crafting profession"))
      r.on:SetShown(F.to == b.c)
    end
  end
  local y = HEAD + shown * ROWH + 6
  local note = (#plan[1].items > 0 and "What you carry and your own route doesn't need." or "You carry nothing they need right now.") .. (#plan > shown and " Scroll for more." or "")
  F.note:SetText(F.state and T.Paint(F.state == "done" and C.good or F.state == "busy" and C.dim or C.warn, SAY[F.state]) or note)
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", F, "TOPLEFT", 12, -y)
  F:SetHeight(y + (F.note:GetStringHeight() or 12) + 12)
  if not F:IsShown() then
    F:ClearAllPoints(); F:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, -12)
    F:Show()
  end
end
T.OnClick(F.close, function() F.closed = true; LS.DB().mailShut = true; F:Hide() end)

-- What went out by mail counts as the other character's until it has been at a mailbox itself -----------------------------
local sending
local function Sending(to)
  sending = nil
  if type(to) ~= "string" then return end
  to = strlower and strlower(to) or to:lower()
  for _, c in ipairs(LS.Alts()) do
    if (strlower and strlower(c.name) or c.name:lower()) == to then
      sending = { c = c, items = {} }
      for i = 1, ATTACHMENTS_MAX_SEND or 12 do
        local _, id, _, n = GetSendMailItem(i)
        if type(id) == "number" and type(n) == "number" and n > 0 then sending.items[id] = (sending.items[id] or 0) + n end
      end
    end
  end
end
if hooksecurefunc and type(SendMail) == "function" then hooksecurefunc("SendMail", function(to) pcall(Sending, to) end) end

local due
local function Soon()
  if due then return end
  due = true
  C_Timer.After(0.3, function() due = nil; pcall(LS.MailUpdate) end)
end
local hooked, visited
local ev = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
local function Open()
  F.closed, F.to, F.state, F.offset, visited = nil, nil, nil, 0, true
  ours = {}; Stop(); pcall(WholeNames)
  Soon()
end
ev:SetScript("OnEvent", function(_, e)
  if e == "MAIL_SHOW" then
    if MailFrame and not hooked then hooked = true; MailFrame:HookScript("OnHide", function() F:Hide() end) end
    Open()
  elseif e == "MAIL_CLOSED" then
    F:Hide(); Stop()
    if visited then visited = nil; LS.CharDB().coming = nil end           -- it has had the chance to take its mail out
  elseif e == "MAIL_SEND_SUCCESS" then
    if sending then
      local c = sending.c
      c.coming = c.coming or {}
      for id, n in pairs(sending.items) do c.coming[id] = (c.coming[id] or 0) + n end
      sending = nil
    end
    F.to, F.state, ours = nil, nil, {}
    Stop(); Soon()
  elseif e == "MAIL_FAILED" then sending = nil
  elseif MailFrame and MailFrame:IsShown() then Soon() end
end)
