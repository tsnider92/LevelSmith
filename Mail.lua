-- At the mailbox (desktop only): your other characters, by class, level and profession, with what you carry that their professions need.
-- A click writes the name in the letter; you attach the items and press Send yourself. What was sent counts as theirs from then on.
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
F.sub:SetText("Click one to write its name in the letter.")
F.close = T.IconButton(F, 18, "close", "Close", "It comes back when you carry something another character needs.")
T.CloseOnStrip(F)
F.note = T.Text(F, 10, C.dim); F.note:SetWidth(W - 24)
F.offset = 0

function LS.WriteTo(c)
  if not (MailFrame and MailFrame:IsShown() and SendMailNameEditBox) then return end
  if not (SendMailFrame and SendMailFrame:IsShown()) and MailFrameTab_OnClick then MailFrameTab_OnClick(nil, 2) end
  SendMailNameEditBox:SetText(c.name)
  F.to = c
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
    LS.Tip():AddLine("Click to write its name in the letter. You attach the items and press Send.", 0.6, 0.62, 0.7, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.bg:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self) T.Click(); LS.WriteTo(self.b.c) end)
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
  F.note:SetText(note)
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
  F.closed, F.to, F.offset, visited = nil, nil, 0, true
  Soon()
end
ev:SetScript("OnEvent", function(_, e)
  if e == "MAIL_SHOW" then
    if MailFrame and not hooked then hooked = true; MailFrame:HookScript("OnHide", function() F:Hide() end) end
    Open()
  elseif e == "MAIL_CLOSED" then
    F:Hide()
    if visited then visited = nil; LS.CharDB().coming = nil end           -- it has had the chance to take its mail out
  elseif e == "MAIL_SEND_SUCCESS" then
    if sending then
      local c = sending.c
      c.coming = c.coming or {}
      for id, n in pairs(sending.items) do c.coming[id] = (c.coming[id] or 0) + n end
      sending = nil
    end
    F.to = nil
    Soon()
  elseif e == "MAIL_FAILED" then sending = nil
  elseif MailFrame and MailFrame:IsShown() then Soon() end
end)
