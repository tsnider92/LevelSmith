-- The road (desktop only): your route as a row of icons, at the top of the guide and of the shopping page. Behind you: what's done.
-- In the middle of it all: what to craft now. Between the steps: where to train. Click a step to see its recipe, a trainer to go there.
local _, LS = ...
local T = LS.T
local C = T.C
local floor, max, min = math.floor, math.max, math.min

local SEEN = 9                                                 -- places on the road that show at once
local names, namesOf

local function Names()                                         -- the recipes' names in this game; worked out once per profession and skill rank
  local key = tostring(LS.prof) .. ":" .. tostring(LS.PDB().maxSkill)
  if namesOf ~= key then
    names = {}
    local ok, list = pcall(LS.RouteRecipes, 1, LS.TOTAL)
    for _, e in ipairs(ok and list or {}) do names[e.key] = e.name end
    namesOf = key
  end
  return names
end
local function StepIcon(s)
  if s.makes then return T.ItemIcon(s.makes) end
  local id = LS.ResolveSpell and LS.ResolveSpell(s)
  local tex = id and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
  return tex or LS.P.icon
end

-- every place on the road: { at = the skill it starts at, icon, name, state = "done" | "now" | "next", train = rank or nil, ... }, and the place you are at
function LS.RoadPlaces(st)
  local out, now = {}, nil
  local gather = LS.P.gather
  local cap, skill = LS.PDB().maxSkill or 0, st.skill
  local list, gates = LS.route, {}
  for _, t in ipairs(LS.TRAINING) do gates[#gates + 1] = t end
  local nm = gather and {} or Names()
  local function Gate()
    local t = table.remove(gates, 1)
    out[#out + 1] = { at = t.capSkill, train = t.rank, icon = LS.P.icon, state = (cap > t.capSkill or skill > t.capSkill) and "done" or "next", minLevel = t.minLevel }
    if st.capped and st.training and st.training.capSkill == t.capSkill then out[#out].state = "now"; now = #out end
  end
  for i, s in ipairs(list) do
    while gates[1] and gates[1].capSkill <= s[1] do Gate() end
    local p = { at = s[1], to = s[2], name = gather and s.name or nm[LS.StepKey(s)] or s.name, step = s, state = skill >= s[2] and "done" or "next" }
    if gather then local g = s.targets and s.targets[1]; p.icon = type(g) == "table" and T.ItemIcon(g.id or g[1]) or LS.P.icon else p.icon = StepIcon(s) end
    out[#out + 1] = p
    if not st.complete and i == st.stepNo then
      if now then p.state = "next" else p.state = "now"; now = #out end
    end
  end
  return out, now or #out
end

local function Tip(b)
  local p = b.place
  if not p then return end
  if p.train then
    T.ShowTip(b, "ANCHOR_TOP", "Train " .. p.train, p.state == "done" and "Done." or ("No skill points from crafting at " .. p.at .. " until you learn " .. p.train .. "."),
      p.state ~= "done" and "Click for the way to a trainer." or nil)
  else
    T.ShowTip(b, "ANCHOR_TOP", p.name, "Skill " .. p.at .. " to " .. p.to .. ".", not LS.P.gather and "Click to show this recipe in your profession window." or nil)
  end
end

local function Place(road, i)
  local b = CreateFrame("Button", nil, road)
  b:SetSize(56, 78)
  b.halo = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  b.icon = T.Icon(b, 36)
  b.round = b.icon:CreateTexture(nil, "ARTWORK", nil, 3); b.round:SetAllPoints(b.icon.tex); b.round:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  T.Round(b.round, b.icon)
  b.ring = b.icon:CreateTexture(nil, "OVERLAY", nil, 3); T.Art(b.ring, "profession-ring-frame-c60-2x")
  b.ring:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -6, 6); b.ring:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 6, -6)
  b.check = b.icon:CreateTexture(nil, "OVERLAY", nil, 4); T.Art(b.check, "ui-questtracker-tracker-check-c60-2x")
  b.check:SetSize(22, 22); b.check:SetPoint("CENTER", b.icon, "CENTER", 2, 0)
  b.word = T.Text(b, 11, C.head); b.word:SetJustifyH("CENTER"); b.word:SetWordWrap(false); b.word:SetWidth(76)
  b.num = T.Text(b, 11, C.text); b.num:SetJustifyH("CENTER"); b.num:SetPoint("BOTTOM", b, "BOTTOM", 0, 0); b.num:SetWidth(50)
  b:SetScript("OnEnter", function(self) self.over = true; self.icon:SetAlpha(1); Tip(self) end)
  b:SetScript("OnLeave", function(self) self.over = nil; self.icon:SetAlpha(self.dim or 1); T.HideTip() end)
  b:SetScript("OnClick", function(self)
    local p = self.place
    if not p or LS.P.gather and not p.train then return end
    T.Click()
    if p.train then if p.state ~= "done" then LS.GoTrainer(p.train) end return end
    local ok, err = pcall(LS.OpenRecipe, LS.ResolveSpell(p.step), p.name)
    if not ok then LS.Say("could not open that recipe (" .. tostring(err):gsub("^.-:%d+: ", "") .. ").") end
  end)
  return b
end

function LS.NewRoad(parent, width)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(width, 80)
  r:EnableMouseWheel(true)
  r.rim = r:CreateTexture(nil, "BACKGROUND", nil, 0); r.rail = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.fill = r:CreateTexture(nil, "BORDER"); r.gleam = r:CreateTexture(nil, "BORDER", nil, 1)
  r.rail:SetPoint("LEFT", r, "TOPLEFT", 24, -44); r.rail:SetSize(width - 48, 10)
  r.rim:SetPoint("TOPLEFT", r.rail, "TOPLEFT", -1, 1); r.rim:SetPoint("BOTTOMRIGHT", r.rail, "BOTTOMRIGHT", 1, -1)
  r.fill:SetPoint("LEFT", r.rail, "LEFT", 0, 0); r.fill:SetHeight(10)
  r.gleam:SetPoint("LEFT", r.fill, "RIGHT", -3, 0); r.gleam:SetSize(16, 10)
  r.at = {}
  local step = (width - 48 - 20) / SEEN
  for i = 1, SEEN do
    local b = Place(r, i)
    b:SetPoint("TOP", r, "TOPLEFT", 34 + step * (i - 0.5), 0)
    r.at[i] = b
  end
  local function Arrow(dir, name, point, x)
    local a = CreateFrame("Button", nil, r); a:SetSize(20, 20); a:SetPoint(point, r, point == "LEFT" and "TOPLEFT" or "TOPRIGHT", x, -44)
    a.tex = a:CreateTexture(nil, "ARTWORK"); a.tex:SetAllPoints(); T.Art(a.tex, name)
    a:SetScript("OnClick", function() T.Click(); r.from = (r.from or 1) + dir * 3; r:Paint() end)
    return a
  end
  r.back = Arrow(-1, "profession-button-arrow-left-c60-2x", "LEFT", 0)
  r.on = Arrow(1, "profession-button-arrow-right-c60-2x", "RIGHT", 0)
  r:SetScript("OnMouseWheel", function(_, d) r.from = (r.from or 1) - d; r:Paint() end)

  function r:Paint()
    local list, now = self.list, self.now
    if not list then return end
    self.from = max(1, min(self.from or 1, max(1, #list - SEEN + 1)))
    local style = LS.style
    local last = 0
    for i, b in ipairs(self.at) do
      local p = list[self.from + i - 1]
      b.place = p
      b:SetShown(p ~= nil)
      if p then
        local on, done, train = p.state == "now", p.state == "done", p.train ~= nil
        local size = on and 48 or train and 32 or 36
        b.icon:SetSize(size, size); b.icon:ClearAllPoints(); b.icon:SetPoint("CENTER", b, "TOP", 0, -44)
        b.icon:SetIcon(p.icon); b.icon:SetBorder(on and T.accent or C.border)
        b.icon:SetRound(train)
        b.round:SetShown(train); b.round:SetTexture(p.icon); b.ring:SetShown(train)
        b.ring:SetDesaturated(style == "forge")
        b.icon.tex:SetDesaturated(done); b.round:SetDesaturated(done)
        local v = done and 0.55 or 1
        b.icon.tex:SetVertexColor(v, v, v, 1); b.round:SetVertexColor(v, v, v, 1)
        b.check:SetShown(done)
        b.halo:SetShown(on)
        if on then
          b.halo:ClearAllPoints(); b.halo:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -3, 3); b.halo:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 3, -3)
          local a = style == "forge" and { 1, 0.45, 0.10 } or style == "plain" and T.accent or { 1, 0.80, 0.15 }
          b.halo:SetColorTexture(a[1], a[2], a[3], 0.85)
        end
        b.word:SetText(on and not train and "Now" or train and not done and "Train" or "")
        b.word:ClearAllPoints(); b.word:SetPoint("BOTTOM", b, "TOP", 0, on and -18 or -24)
        b.num:SetText(tostring(p.at)); T.Color(b.num, on and C.head or C.text)
        if on or done then last = i end
      end
    end
    -- the bar behind the icons is filled up to where you are
    local W = self.rail:GetWidth()
    local w = 0
    if now >= self.from + SEEN then w = W elseif last > 0 then w = 10 + step * (last - 0.5) end
    self.fill:SetWidth(max(1, min(W, w))); self.fill:SetShown(w > 0); self.gleam:SetShown(w > 0 and w < W and style == "forge")
    self.back:SetAlpha(self.from > 1 and 1 or 0.35); self.on:SetAlpha(self.from + SEEN <= #list and 1 or 0.35)
    self.back:SetShown(#list > SEEN); self.on:SetShown(#list > SEEN)
  end
  -- shows the road of the guide's state; it follows you unless you turned it to look ahead
  function r:Update(st)
    local key = tostring(LS.prof) .. ":" .. tostring(st.stepNo) .. ":" .. tostring(st.capped ~= nil)
    self.list, self.now = LS.RoadPlaces(st)
    if self.key ~= key then self.key, self.from = key, self.now - 1 end
    self:Paint()
  end
  local function Dress()
    local s = LS.style
    local rail, rim = { 0.05, 0.04, 0.035 }, s == "book" and { 0.62, 0.45, 0.24 } or s == "classic" and { 0.42, 0.29, 0.18 } or { 0.44, 0.42, 0.40 }
    if s == "plain" then rail, rim = C.panel, C.border end
    r.rail:SetColorTexture(rail[1], rail[2], rail[3], 1); r.rim:SetColorTexture(rim[1], rim[2], rim[3], 1)
    if s == "forge" then T.Shade(r.fill, "HORIZONTAL", 0.50, 0.06, 0.02, 1, 1, 0.62, 0.16, 1); T.Shade(r.gleam, "HORIZONTAL", 1, 0.72, 0.25, 1, 1, 0.45, 0.05, 0)
    elseif s == "book" then T.Shade(r.fill, "VERTICAL", 0.42, 0.10, 0.05, 1, 0.80, 0.30, 0.20, 1)
    elseif s == "classic" then T.Shade(r.fill, "VERTICAL", 0.72, 0.50, 0.05, 1, 1, 0.88, 0.45, 1)
    else r.fill:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1); r.fill:SetVertexColor(1, 1, 1, 1) end
    r:Paint()
  end
  T.OnStyle(Dress); T.OnAccent(function() if T.IsPlain() then Dress() end end)
  return r
end
