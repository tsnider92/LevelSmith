-- One shopping list for all your characters (desktop only): what every profession on this realm and side still needs, less what any of
-- them holds. Alts are as you last left them (their skills, bags and bank are kept when you play them, Moves.lua). Characters who can't
-- mail each other are never counted together.
--   LS.AccountShop(full, only)  full = to 300, else to each profession's next training; only = just what this character's professions need
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil
local F = LS.shopFrame

-- The characters who shop together: this one first
function LS.ShopFriends()
  LS.SaveBags()
  local me = LS.CharDB()
  local side, out = UnitFactionGroup and UnitFactionGroup("player"), { me }
  for _, c in ipairs(LS.Alts()) do if c.side and c.side == side then out[#out + 1] = c end end
  return out
end
-- What a character holds: bags and bank, and what is on its way to it by mail (Mail.lua)
function LS.Holdings(c)
  local out = {}
  for _, t in ipairs({ c.mats or {}, c.coming or {} }) do for id, n in pairs(t) do out[id] = (out[id] or 0) + n end end
  return out
end
-- The crafting professions a character can still level: { { key, skill } }, by name
function LS.ShopProfs(c)
  local out = {}
  for key, skill in pairs(LS.CharProfs(c)) do
    local P = LS.PROFS[key]
    if P and not P.gather and skill < P.total and not (LS.CharStuck(c, key, skill)) then out[#out + 1] = { key = key, skill = max(1, skill) } end
  end
  table.sort(out, function(a, b) return LS.PROFS[a.key].name < LS.PROFS[b.key].name end)
  return out
end
-- Runs fn with LS.Have answering from a pile of materials instead of your bags
function LS.WithPool(pool, fn)
  local keep, was = LS.prof, LS.pool
  LS.pool = pool
  local ok, err = pcall(fn)
  LS.pool = was
  LS.SetProfession(keep)
  if not ok then error(err, 0) end
end
-- One profession's list from that pile, which loses what the list used
function LS.PoolShop(pool, key, skill, full)
  LS.SetProfession(key)
  local list, _, sum = LS.ShopList(key, skill, full and LS.TOTAL or LS.NextBracket(skill))
  for id, n in pairs(sum.uses) do pool[id] = (pool[id] or 0) - n end
  return list, sum.uses
end
-- How a character is named: its class's picture and color, class and level, because names alone are hard to remember
function LS.ClassIcon(c)
  local k = c.class or "WARRIOR"
  return "Interface\\Icons\\ClassIcon_" .. k:sub(1, 1) .. k:sub(2):lower()
end

-- { list = rows like LS.ShopList's with `who` = { { c, prof, n } } and `held` = { { c, n } }, totals, chars = { { c, profs, off, n = materials it needs } }, holds = { { id, n, held } } }
function LS.AccountShop(full, only)
  local friends = LS.ShopFriends()
  local pool, holders = {}, {}
  for _, c in ipairs(friends) do
    for id, n in pairs(LS.Holdings(c)) do
      pool[id] = (pool[id] or 0) + n
      holders[id] = holders[id] or {}
      table.insert(holders[id], { c = c, n = n })
    end
  end
  local out = { list = {}, chars = {}, holds = {}, totals = { cost = 0, priced = 0, unpriced = 0, source = LS.PriceSource() } }
  local rows, used = {}, {}
  LS.WithPool(pool, function()
    for _, c in ipairs(friends) do
      local who = { c = c, profs = LS.ShopProfs(c), off = c.noShop, n = 0 }
      if #who.profs > 0 then out.chars[#out.chars + 1] = who end
      for _, p in ipairs(c.noShop and {} or who.profs) do
        local list, uses = LS.PoolShop(pool, p.key, p.skill, full)
        local mine = not only or only == c
        if mine then for id, n in pairs(uses) do used[id] = (used[id] or 0) + n end end
        who.n = who.n + #list
        for _, e in ipairs(mine and list or {}) do
          local r = rows[e.id]
          if not r then
            r = { id = e.id, name = e.name, need = 0, have = 0, missing = 0, price = e.price, src = e.src, vendor = e.vendor, who = {} }
            rows[e.id] = r; out.list[#out.list + 1] = r
          end
          r.missing = r.missing + e.missing
          table.insert(r.who, { c = c, prof = p.key, n = e.missing })
        end
      end
    end
  end)
  local t = out.totals
  for _, r in ipairs(out.list) do
    r.have = used[r.id] or 0; r.need = r.missing + r.have; r.held = holders[r.id]
    if r.price then r.cost = r.price * r.missing; t.cost = t.cost + r.cost; t.priced = t.priced + 1 else t.unpriced = t.unpriced + 1 end
    if r.src == "vendor" then t.vendor = (t.vendor or 0) + 1 end
  end
  table.sort(out.list, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
  for id, n in pairs(used) do if n > 0 and holders[id] then out.holds[#out.holds + 1] = { id = id, n = n, name = LS.ItemName(id), held = holders[id] } end end
  table.sort(out.holds, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
  return out
end

-- On the Shopping page --------------------------------------------------------------------------------------------------
-- With a gathering profession followed (or a bank character that has none) the page still opens, for the others' list.
function LS.ShopForAll() return LS.IsGather() and #LS.Alts() > 0 end
local function On() return (LS.DB().shopAll or LS.IsGather()) and #LS.Alts() > 0 end
local only                                                    -- the one character whose list shows, or nil for everyone's
local reach = 1                                               -- 1 = to the next training, 2 = to 300
F.whose = T.Segmented(F, { "This character", "All characters" }, 300, 24, function(i)
  LS.DB().shopAll = i == 2 or nil
  F.offset = 0
  LS.ShopUpdate()
end)
F.whose:SetFrameLevel(F:GetFrameLevel() + 6)
F.whose.items[2].tipTitle = "All characters"
F.whose.items[2].tipText = "One list for every character on this realm and side: what their professions still need, less what any of them has in bags or bank. Alts count as you last left them."
F.reach = T.Segmented(F, { "To the next training", "To 300" }, 612, 24, function(i) reach = i; F.offset = 0; LS.ShopUpdate() end)
F.reach:SetFrameLevel(F:GetFrameLevel() + 6)
T.OnAccent(function() F.whose:Restyle(); F.reach:Restyle() end)

-- The right card: the characters (a click shows only that one's list, a right click leaves it out), then who holds what
local VIS, ROWH = 9, 33
local side = CreateFrame("Frame", nil, F.side)
side:SetAllPoints(); side:EnableMouseWheel(true); side:Hide()
side.at, side.list, side.rows = 0, {}, {}
F.sideRows = side.rows
for i = 1, VIS do
  local r = CreateFrame("Button", nil, side)
  r:SetSize(232, ROWH); r:SetPoint("TOPLEFT", side, "TOPLEFT", 16, -(12 + (i - 1) * ROWH))
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07); r.hl:Hide()
  r.on = r:CreateTexture(nil, "BACKGROUND"); r.on:SetAllPoints(); r.on:SetColorTexture(C.head[1], C.head[2], C.head[3], 0.18); r.on:Hide()
  r.head = T.Text(r, 12, C.head); r.head:SetWordWrap(false); r.head:SetWidth(228); r.head:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.icon = T.Icon(r, 26); r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.name = T.Text(r, 12, C.text); r.name:SetWordWrap(false); r.name:SetWidth(150); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -3)
  r.info = T.Text(r, 10, C.dim); r.info:SetWordWrap(false); r.info:SetWidth(150); r.info:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -18)
  r.n = T.Text(r, 12, C.text); r.n:SetWordWrap(false); r.n:SetWidth(42); r.n:SetJustifyH("RIGHT"); r.n:SetPoint("RIGHT", r, "RIGHT", -2, 0)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnEnter", function(self)
    local e = self.e
    if not e or e.head then return end
    self.hl:Show()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if e.c then
      LS.Tip():AddLine(LS.AltName(e.c), 1, 1, 1)
      for _, p in ipairs(e.profs) do LS.Tip():AddDoubleLine(LS.PROFS[p.key].name, tostring(floor(p.skill)), 0.8, 0.82, 0.9, 1, 1, 1) end
      LS.Tip():AddLine(only == e.c and "Click to see everyone's list again." or "Click to see only what this character needs.", 0.6, 0.62, 0.7, true)
      LS.Tip():AddLine(e.off and "Right-click to count it in the list again." or "Right-click to leave it out of the list.", 0.6, 0.62, 0.7, true)
    else
      LS.Tip():AddLine(e.name, 1, 1, 1)
      for _, h in ipairs(e.held) do LS.Tip():AddDoubleLine(LS.AltName(h.c), T.Commas(h.n), 0.8, 0.82, 0.9, 1, 1, 1) end
    end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); T.HideTip() end)
  r:SetScript("OnClick", function(self, button)
    local e = self.e
    if not (e and e.c) then return end
    T.Click(); T.HideTip()
    if button == "RightButton" then
      e.c.noShop = not e.c.noShop or nil
      if only == e.c then only = nil end
    else
      if only == e.c then only = nil else only = e.c; e.c.noShop = nil end
    end
    F.offset = 0
    LS.ShopUpdate()
  end)
  side.rows[i] = r
end
side.thumb = side:CreateTexture(nil, "OVERLAY"); side.thumb:SetWidth(4); side.thumb:Hide()
local function PaintSide()
  side.at = max(0, min(side.at, max(0, #side.list - F.Rows())))
  local n, fit = #side.list, F.Rows()
  side.thumb:SetShown(n > fit)
  if n > fit then
    local h, col = fit * ROWH - 8, T.accent
    local th = max(18, h * fit / n)
    side.thumb:SetHeight(th); side.thumb:SetColorTexture(col[1], col[2], col[3], 0.9)
    side.thumb:ClearAllPoints(); side.thumb:SetPoint("TOPRIGHT", side, "TOPRIGHT", -9, -(18 + (h - th) * side.at / (n - fit)))
  end
  for i, r in ipairs(side.rows) do
    local e = i <= F.Rows() and side.list[side.at + i] or nil
    r.e = e; r:SetShown(e and true or false)
    if e then
      r.head:SetText(e.head or ""); r.icon:SetShown(not e.head)
      if e.head then r.name:SetText(""); r.info:SetText(""); r.n:SetText("")
      elseif e.c then
        local names = {}
        for k, p in ipairs(e.profs) do names[k] = LS.PROFS[p.key].name end
        r.icon:SetIcon(LS.ClassIcon(e.c)); r.name:SetText(T.Paint(LS.ClassColor(e.c), e.c.name))
        r.info:SetText(e.off and T.Paint(C.faint, "left out") or (LS.CLASSWORD[e.c.class] or "") .. " " .. (e.c.level or "?") .. "  ·  " .. table.concat(names, ", ")); r.n:SetText("")
      else
        local names = {}
        for k, h in ipairs(e.held) do names[k] = T.Paint(LS.ClassColor(h.c), h.c.name) end
        r.icon:SetIcon(T.ItemIcon(e.id)); r.name:SetText(e.name); r.info:SetText(table.concat(names, ", ")); r.n:SetText("x" .. T.Commas(e.n))
      end
      r.name:SetWidth(e.c and 192 or 150); r.info:SetWidth(e.c and 192 or 150)
      r.on:SetShown(e.c ~= nil and only == e.c)
      r:SetAlpha(e.off and 0.55 or 1)
    end
  end
end
side:SetScript("OnMouseWheel", function(_, d) side.at = side.at - d; PaintSide() end)

-- Under a material: who it is for. One character by name and profession (the icon is its class); several with how many each needs.
local function For(who)
  local by, order = {}, {}
  for _, w in ipairs(who) do
    if not by[w.c] then by[w.c] = { c = w.c, n = 0, profs = {} }; order[#order + 1] = by[w.c] end
    local b = by[w.c]
    b.n = b.n + w.n; b.profs[#b.profs + 1] = LS.PROFS[w.prof].name
  end
  if #order == 1 then return T.Paint(LS.ClassColor(order[1].c), order[1].c.name) .. "  ·  " .. table.concat(order[1].profs, ", "), order[1].c end
  table.sort(order, function(a, b) return a.n > b.n end)
  local names = {}
  for i, b in ipairs(order) do names[i] = T.Paint(LS.ClassColor(b.c), b.c.name) .. " " .. T.Commas(b.n) end
  return table.concat(names, "  ·  "), order[1].c
end
-- The tooltip of a row: who it is for, and who has some
function LS.ShopWhoTip(row)
  for _, w in ipairs(row.who) do LS.Tip():AddDoubleLine(LS.AltName(w.c) .. "  ·  " .. LS.PROFS[w.prof].name, T.Commas(w.n), 0.8, 0.82, 0.9, 1, 1, 1) end
  for _, h in ipairs(row.held or {}) do LS.Tip():AddLine(LS.AltName(h.c) .. " already has " .. T.Commas(h.n) .. ".", 0.38, 0.84, 0.52, true) end
end

local Own = LS.ShopUpdate
function LS.ShopUpdate()
  if not F:IsShown() then return end
  local alts, all = #LS.Alts() > 0, On()
  F.whose:SetShown(alts and not LS.IsGather()); F.reach:SetShown(all and true or false); side:SetShown(all and true or false)
  F.road:SetShown(not all); F.scope:SetShown(not all)
  F.SetHead(all and 104 or alts and 196 or 166)
  F.whose:ClearAllPoints(); F.whose:SetPoint("TOPLEFT", F, "TOPLEFT", 14, -36)
  F.reach:ClearAllPoints(); F.reach:SetPoint("TOPLEFT", F, "TOPLEFT", 14, -68)
  F.road:ClearAllPoints(); F.road:SetPoint("TOPLEFT", F, "TOPLEFT", 14, alts and -64 or -34)
  F.scope:ClearAllPoints(); F.scope:SetPoint("TOPLEFT", F, "TOPLEFT", 14, alts and -158 or -128)
  if not all then F.accountList = nil; F.whose:Select(1); return Own() end
  F.whose:Select(2); F.reach:Select(reach)
  if only and only.noShop then only = nil end
  local a = LS.AccountShop(reach == 2, only)
  F.accountList = a.list
  LS.shopLearn = {}
  local ah, vendor, ahSum, vSum = {}, {}, 0, 0
  for _, e in ipairs(a.list) do
    e.forText, e.forChar = For(e.who)
    if e.src == "vendor" or e.vendor and e.src ~= "auction" and not e.price then vendor[#vendor + 1] = e; vSum = vSum + (e.cost or 0)
    else ah[#ah + 1] = e; ahSum = ahSum + (e.cost or 0) end
  end
  F.list = {}
  for _, g in ipairs({ { "Auction house", ah, ahSum }, { "Trade supply vendor", vendor, vSum } }) do
    if #g[2] > 0 then
      F.list[#F.list + 1] = { header = g[1], sum = g[3] }
      for _, e in ipairs(g[2]) do F.list[#F.list + 1] = e end
    end
  end
  side.list = { { head = "Who it's for" } }
  for _, p in ipairs(a.chars) do side.list[#side.list + 1] = p end
  if #a.holds > 0 then
    side.list[#side.list + 1] = { head = "Your characters already have" }
    for _, h in ipairs(a.holds) do side.list[#side.list + 1] = h end
  end
  F.HideSide(min(#side.list, VIS) * ROWH + 4)
  F.sub:SetText(only and T.Paint(LS.ClassColor(only), LS.AltName(only)) or "minus everyone's bags and bank")
  F.empty:SetText(#a.chars == 0 and "None of your characters has a crafting profession to level right now." or "Nothing to buy.\nYour characters already own every material.")
  F.backInfo = nil
  F.auc:SetOff(not (Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.CreateShoppingList) or #a.list == 0)
  local t = a.totals
  F.totalLabel:SetText(#a.list == 0 and "All set" or t.unpriced > 0 and "Estimated cost (priced items)" or "Estimated cost")
  F.total:SetText(#a.list == 0 and "" or t.priced > 0 and T.Money(t.cost) or T.Paint(C.faint, "no prices yet"))
  F.note:SetText("Alts count as you last left them: log in to one to bring it up to date. Recipes to learn are on each character's own list.")
  F.Paint(); PaintSide()
end
local ListName = LS.AuctionatorListName
function LS.AuctionatorListName() return F.accountList and "LevelSmith all characters" or ListName() end
F:HookScript("OnShow", function() side.at = 0; only = nil end)
