-- A stand-in for the WoW Forever client, enough of it to log a character in with DS Forever's own game add-ons and DS LevelSmith loaded
-- together, tap what is on the top screen, and craft. tests/thor/thor.py runs it (Lua 5.1, as the game) and gives it:
--   MEASURE(text, size, width or nil, wrap) -> width, height of a text        RECIPES, ITEMS  the saved game data (tools/gamedata.json)
-- What it is NOT: the real client. Its frames, events, bags and crafting follow the game's documented behaviour, so a rule nobody wrote
-- down here (a protected action, an API that answers differently on a live realm) can't show up.

ERRORS, CHAT, LOG, MADE, NOW = {}, {}, {}, {}, 1000
local function Report(e) ERRORS[#ERRORS + 1] = tostring(e) .. "\n" .. debug.traceback("", 3):sub(1, 900) end
local function Run(fn, ...)
  local a, n = { ... }, select("#", ...)
  return xpcall(function() return fn(unpack(a, 1, n)) end, Report)
end
RUN = Run

function geterrorhandler() return Report end
function seterrorhandler() end
function debugstack() return "" end
function debugprofilestop() return NOW * 1000 end
function GetTime() return NOW end
function GetServerTime() return 1790000000 + math.floor(NOW) end
time, date = function() return 1790000000 + math.floor(NOW) end, os.date
function print(...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end; CHAT[#CHAT + 1] = table.concat(t, " ") end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
tinsert, tremove, strsub, strfind, strlower, strupper, strmatch, gsub, format, floor, ceil, min, max, abs, strlen, sort =
  table.insert, table.remove, string.sub, string.find, string.lower, string.upper, string.match, string.gsub, string.format,
  math.floor, math.ceil, math.min, math.max, math.abs, string.len, table.sort
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s) local out = {}; for p in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = p end return unpack(out) end
function tostringall(...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end return unpack(t) end
function issecretvalue() return false end
bit = { band = function(a, b) local r, p = 0, 1; while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + p end a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2 end return r end,
        bor = function(a, b) local r, p = 0, 1; while a > 0 or b > 0 do if a % 2 == 1 or b % 2 == 1 then r = r + p end a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2 end return r end }
function CopyTable(t) local o = {}; for k, v in pairs(t) do o[k] = type(v) == "table" and CopyTable(v) or v end return o end
function hooksecurefunc(t, k, fn)
  if type(t) == "string" then t, k, fn = _G, t, k end
  local orig = t[k]
  if type(orig) ~= "function" then error("hooksecurefunc: " .. tostring(k) .. " is not a function", 2) end
  t[k] = function(...)
    local r = { orig(...) }
    Run(fn, ...)
    return unpack(r)
  end
end
function securecall(fn, ...) if type(fn) == "string" then fn = _G[fn] end return fn(...) end
function InCombatLockdown() return false end
function CreateFromMixins(...) local o = {}; for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end return o end
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a or 1, GetRGB = function(s) return s.r, s.g, s.b end } end

-- FRAMES ---------------------------------------------------------------------------------------------------------------------------
SCREEN_W, SCREEN_H = 1365, 768                              -- the Thor's top screen, 1920x1080, in the game's own units
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local ANCH = { TOPLEFT = { 0, 1 }, TOP = { .5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, .5 }, CENTER = { .5, .5 }, RIGHT = { 1, .5 },
               BOTTOMLEFT = { 0, 0 }, BOTTOM = { .5, 0 }, BOTTOMRIGHT = { 1, 0 } }
local M, made = {}, 0
UNKNOWN = {}
local META = { __index = function(_, k)
  local m = M[k]
  if m then return m end
  -- a method the game has and nothing here depends on: named like one, does nothing
  if type(k) == "string" and (k:find("^Set%u") or k:find("^Get%u") or k:find("^Is%u") or k:find("^Clear%u") or k:find("^Enable%u") or k:find("^Disable%u")
      or k:find("^Unregister%u") or k:find("^Register%u") or k:find("^Lock%u") or k:find("^Unlock%u") or k:find("^Propagate%u")) then
    UNKNOWN[k] = (UNKNOWN[k] or 0) + 1
    return function() end
  end
end }
local function New(kind, name, parent, template)
  made = made + 1
  local f = setmetatable({}, META)
  f._ = { kind = kind, name = name, parent = parent, kids = {}, regs = {}, pts = {}, w = 0, h = 0, shown = true, scripts = {}, hooks = {}, events = {},
          alpha = 1, scale = 1, id = made, level = parent and parent._ and (parent._.level or 0) + 1 or 0, template = template }
  return f
end
local function Visible(f) while f do if not f._.shown then return false end f = f._.parent end return true end
local function Fire(f, n, ...)
  local s = f._.scripts[n]
  if s then Run(s, f, ...) end
  for _, h in ipairs(f._.hooks[n] or {}) do Run(h, f, ...) end
end
local function Cascade(f, n) Fire(f, n); for _, k in ipairs(f._.kids) do if k._.shown then Cascade(k, n) end end end
function M:Show() if self._.shown then return end self._.shown = true; if Visible(self) and self._.kind ~= "region" then Cascade(self, "OnShow") end end
function M:Hide() if not self._.shown then return end local was = Visible(self); self._.shown = false; if was and self._.kind ~= "region" then Cascade(self, "OnHide") end end
function M:SetShown(on) if on then self:Show() else self:Hide() end end
function M:IsShown() return self._.shown end
function M:IsVisible() return Visible(self) end
function M:GetName() return self._.name end
function M:GetDebugName() return self._.name or "?" end
function M:GetObjectType() return self._.otype or self._.kind end
function M:IsObjectType(t) return t == self._.kind or t == self._.otype or t == "Frame" and not self._.otype end
function M:IsForbidden() return false end
function M:IsProtected() return self._.template ~= nil and tostring(self._.template):find("Secure") ~= nil end
function M:GetParent() return self._.parent end
function M:SetParent(p)
  local o = self._.parent
  if o then for i, k in ipairs(o._.kids) do if k == self then table.remove(o._.kids, i) break end end end
  self._.parent = p
  if p and self._.kind ~= "region" then table.insert(p._.kids, self) end
end
function M:GetChildren() return unpack(self._.kids) end
function M:GetNumChildren() return #self._.kids end
function M:GetRegions() return unpack(self._.regs) end
function M:SetScript(n, fn) self._.scripts[n] = fn; if n == "OnClick" or n:find("^OnMouse[DU]") or n == "OnEnter" then self._.mouse = true end if n ~= "OnClick" then self._.hooks[n] = nil end end
function M:GetScript(n) return self._.scripts[n] end
function M:HasScript() return true end
function M:HookScript(n, fn) local h = self._.hooks; h[n] = h[n] or {}; table.insert(h[n], fn) end
local LISTEN = {}
function M:RegisterEvent(e) self._.events[e] = true; LISTEN[e] = LISTEN[e] or {}; for _, f in ipairs(LISTEN[e]) do if f == self then return true end end table.insert(LISTEN[e], self) return true end
M.RegisterUnitEvent = M.RegisterEvent
function M:UnregisterEvent(e) self._.events[e] = nil end
function M:UnregisterAllEvents() self._.events = {} end
function M:IsEventRegistered(e) return self._.events[e] == true end
function M:EnableMouse(on) self._.mouse = on ~= false end
function M:IsMouseEnabled() return self._.mouse == true end
function M:SetMouseClickEnabled(on) self._.mouse = on end
function M:SetAlpha(a) self._.alpha = a end
function M:GetAlpha() return self._.alpha end
function M:GetEffectiveAlpha() local a, f = 1, self; while f do a = a * f._.alpha; f = f._.parent end return a end
function M:SetScale(s) self._.scale = s end
function M:GetScale() return self._.scale end
function M:GetEffectiveScale() local a, f = 1, self; while f do a = a * f._.scale; f = f._.parent end return a end
function M:SetFrameStrata(s) self._.strata = s end
function M:GetFrameStrata() local f = self; while f do if f._.strata then return f._.strata end f = f._.parent end return "MEDIUM" end
function M:SetFrameLevel(n) self._.level = n end
function M:GetFrameLevel() return self._.level end
function M:SetID(n) self._.uid = n end
function M:GetID() return self._.uid or 0 end
function M:SetAttribute(k, v) self._.attr = self._.attr or {}; self._.attr[k] = v; Fire(self, "OnAttributeChanged", k, v) end
function M:GetAttribute(k) return self._.attr and self._.attr[k] end
function M:Raise() end
function M:Lower() end
function M:StartMoving() end
function M:StopMovingOrSizing() end
function M:Enable() self._.off = nil end
function M:Disable() self._.off = true end
function M:IsEnabled() return not self._.off end
function M:Click(b) if not self._.off then Fire(self, "OnClick", b or "LeftButton", false) end end
function M:SetSize(w, h) self._.w, self._.h = w, h end
function M:SetWidth(w) self._.w = w end
function M:SetHeight(h) self._.h = h end
function M:ClearAllPoints() self._.pts = {} end
function M:SetPoint(p, rel, rp, x, y)
  if type(rel) == "number" then rel, rp, x, y = nil, nil, rel, rp
  elseif type(rp) == "number" then rp, x, y = nil, rp, x end
  if type(rel) == "string" then rel = _G[rel] end
  for i, q in ipairs(self._.pts) do if q[1] == p then table.remove(self._.pts, i) break end end
  table.insert(self._.pts, { p, rel or self._.parent or UIParent, rp or p, x or 0, y or 0 })
end
function M:SetAllPoints(rel) rel = rel or self._.parent; self._.pts = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } } end
function M:GetNumPoints() return #self._.pts end
function M:GetPoint(i) local p = self._.pts[i or 1]; if p then return unpack(p) end end
local function TextSize(f)
  local t = f._
  local s = t.text or ""
  if s == "" then return 0, 0 end
  local w, h = MEASURE(s, t.size or 12, (t.w or 0) > 0 and t.w or nil, t.wrap ~= false)
  return w, h
end
-- left, bottom, width, height on the screen, or nil for a frame that was never placed
local function Rect(f, depth)
  if f == UIParent or f == WorldFrame then return 0, 0, SCREEN_W, SCREEN_H end
  if (depth or 0) > 60 then return nil end
  local t, sc = f._, f:GetEffectiveScale()
  local w, h = (t.w or 0) * sc, (t.h or 0) * sc
  if t.otype == "FontString" then local tw, th = TextSize(f); if w == 0 then w = tw * sc end if h == 0 then h = th * sc end end
  local xs, ys = {}, {}
  for _, p in ipairs(t.pts) do
    local rl, rb, rw, rh = Rect(p[2], (depth or 0) + 1)
    if not rl then return nil end
    local a, b = ANCH[p[1]], ANCH[p[3]]
    xs[#xs + 1] = { a[1], rl + b[1] * rw + p[4] * sc }
    ys[#ys + 1] = { a[2], rb + b[2] * rh + p[5] * sc }
  end
  if #xs == 0 then return nil end
  local function Axis(list, size)
    for i = 2, #list do if list[i][1] ~= list[1][1] then
      local a, b = list[1], list[i]
      size = (b[2] - a[2]) / (b[1] - a[1]); break
    end end
    return list[1][2] - list[1][1] * size, size
  end
  local l, ww = Axis(xs, w)
  local b, hh = Axis(ys, h)
  if t.clamp then l = math.max(0, math.min(SCREEN_W - ww, l)); b = math.max(0, math.min(SCREEN_H - hh, b)) end
  return l, b, ww, hh
end
RECT = Rect
function M:SetClampedToScreen(on) self._.clamp = on end
local function Edge(i, add) return function(s) local r = { Rect(s) }; if not r[1] then return nil end return (r[i] + (add and r[add] or 0)) / s:GetEffectiveScale() end end
M.GetLeft, M.GetBottom, M.GetRight, M.GetTop = Edge(1), Edge(2), Edge(1, 3), Edge(2, 4)
function M:GetCenter() local l, b, w, h = Rect(self); if l then local s = self:GetEffectiveScale() return (l + w / 2) / s, (b + h / 2) / s end end
function M:GetRect() local l, b, w, h = Rect(self); if l then local s = self:GetEffectiveScale() return l / s, b / s, w / s, h / s end end
function M:GetWidth() local l, _, w = Rect(self); if l then return w / self:GetEffectiveScale() end return self._.w end
function M:GetHeight() local l, _, _, h = Rect(self); if l then return h / self:GetEffectiveScale() end return self._.h end
function M:GetSize() return self:GetWidth(), self:GetHeight() end
-- looks
function M:SetBackdrop(b) self._.backdrop = b end
function M:GetBackdrop() return self._.backdrop end
function M:SetBackdropColor(r, g, b, a) self._.bg = { r, g, b, a or 1 } end
function M:SetBackdropBorderColor(r, g, b, a) self._.edge = { r, g, b, a or 1 } end
local function Region(otype) return function(self, name, layer)
  local r = New("region", name, self)
  r._.otype, r._.layer = otype, layer or "ARTWORK"
  table.insert(self._.regs, r)
  if name then _G[name] = r end
  return r
end end
M.CreateTexture, M.CreateFontString, M.CreateMaskTexture, M.CreateLine = Region("Texture"), Region("FontString"), Region("MaskTexture"), Region("Line")
function M:SetTexture(t) self._.tex, self._.color = t, nil return true end
function M:GetTexture() return self._.tex end
function M:SetAtlas(a) self._.tex = a end
function M:SetColorTexture(r, g, b, a) self._.color, self._.tex = { r, g, b, a or 1 }, nil end
function M:SetVertexColor(r, g, b, a) self._.vertex = { r, g, b, a or 1 } end
function M:SetDesaturated(on) self._.desat = on end
function M:SetRotation(r) self._.rot = r end
function M:SetDrawLayer(l) self._.layer = l end
function M:SetFont(file, size) self._.font, self._.size = file, size return true end
function M:GetFont() return self._.font or "Fonts\\FRIZQT__.TTF", self._.size or 12, "" end
function M:SetFontObject() end
function M:SetText(t) self._.text = t ~= nil and tostring(t) or nil end
function M:SetFormattedText(f, ...) self._.text = f:format(...) end
function M:GetText() return self._.text end
function M:SetTextColor(r, g, b, a) self._.tcolor = { r, g, b, a or 1 } end
function M:GetTextColor() return unpack(self._.tcolor or { 1, 1, 1, 1 }) end
function M:SetJustifyH(j) self._.jh = j end
function M:SetJustifyV(j) self._.jv = j end
function M:SetWordWrap(on) self._.wrap = on end
function M:GetStringWidth() local w = TextSize(self) return w end
M.GetUnboundedStringWidth = function(s) return (MEASURE(s._.text or "", s._.size or 12, nil, false)) end
function M:GetStringHeight() local _, h = TextSize(self) return h end
local function Anim() return setmetatable({ _ = { scripts = {}, hooks = {} } }, { __index = function(_, k)
  if k == "CreateAnimation" then return Anim elseif k == "IsPlaying" then return function() return false end elseif k == "SetScript" or type(k) == "string" and k:find("^%u") then return function() end end end }) end
M.CreateAnimationGroup = Anim
-- a status bar, slider, edit box: their value only
function M:SetMinMaxValues(a, b) self._.lo, self._.hi = a, b end
function M:GetMinMaxValues() return self._.lo or 0, self._.hi or 1 end
function M:SetValue(v) self._.val = v end
function M:GetValue() return self._.val or 0 end
-- the tooltip's and chat frame's own
function M:SetOwner(o) self._.owner = o end
function M:GetOwner() return self._.owner end
function M:AddLine(t) self._.lines = self._.lines or {}; table.insert(self._.lines, t) end
function M:AddDoubleLine() end
function M:ClearLines() self._.lines = {} end
function M:NumLines() return #(self._.lines or {}) end
function M:AddMessage(t) CHAT[#CHAT + 1] = tostring(t) end

function CreateFrame(kind, name, parent, template)
  local f = New(kind or "Frame", name, parent, template)
  if kind == "Button" or kind == "CheckButton" then f._.mouse = true end
  if not (template and tostring(template):find("Backdrop")) then f.SetBackdrop = false end
  if parent and parent._ then table.insert(parent._.kids, f) end
  if name then _G[name] = f end
  MADE[#MADE + 1] = f
  return f
end
UIParent = CreateFrame("Frame", "UIParent")
WorldFrame = CreateFrame("Frame", "WorldFrame")
GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent); GameTooltip:Hide()
DEFAULT_CHAT_FRAME = CreateFrame("Frame", "ChatFrame1", UIParent); DEFAULT_CHAT_FRAME._.mouse = nil
SlashCmdList, UISpecialFrames, StaticPopupDialogs = {}, {}, {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

-- TIME AND EVENTS ------------------------------------------------------------------------------------------------------------------
local timers, tid = {}, 0
local function Add(at, fn, every, left) tid = tid + 1; local t = { at = at, fn = fn, every = every, left = left, id = tid }; t.Cancel = function(s) s.dead = true end; t.IsCancelled = function(s) return s.dead == true end; timers[#timers + 1] = t return t end
C_Timer = { After = function(s, fn) Add(NOW + s, fn) end, NewTimer = function(s, fn) return Add(NOW + s, fn) end,
            NewTicker = function(s, fn, n) return Add(NOW + s, fn, s, n) end }
function ADVANCE(sec)
  local stop = NOW + sec
  while NOW < stop - 1e-9 do
    local dt = math.min(0.05, stop - NOW)
    NOW = NOW + dt
    local due = {}
    for i = #timers, 1, -1 do local t = timers[i]; if t.dead then table.remove(timers, i) elseif t.at <= NOW + 1e-9 then due[#due + 1] = t end end
    table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
    for _, t in ipairs(due) do if not t.dead then
      if t.every and not (t.left and t.left <= 1) then t.at = NOW + math.max(t.every, 0.05); if t.left then t.left = t.left - 1 end else t.dead = true end
      Run(t.fn, t)
    end end
    for i = 1, #MADE do local f = MADE[i]; if (f._.scripts.OnUpdate or f._.hooks.OnUpdate) and Visible(f) then Fire(f, "OnUpdate", dt) end end
  end
end
function FIRE(event, ...)
  local list = {}
  for _, f in ipairs(LISTEN[event] or {}) do list[#list + 1] = f end
  for _, f in ipairs(list) do if f._.events[event] then Fire(f, "OnEvent", event, ...) end end
end

-- THE FINGER -----------------------------------------------------------------------------------------------------------------------
-- the frame a tap at this spot lands on, as the game picks it: the highest that takes the mouse
local function Above(a, b)
  local sa, sb = STRATA[a:GetFrameStrata()] or 3, STRATA[b:GetFrameStrata()] or 3
  if sa ~= sb then return sa > sb end
  if a._.level ~= b._.level then return a._.level > b._.level end
  return a._.id > b._.id
end
function AT(x, y)
  local best
  for _, f in ipairs(MADE) do
    if f._.mouse and f ~= UIParent and f ~= WorldFrame and Visible(f) and not (f._.name or ""):find("^WowCompanion") then
      local l, b, w, h = Rect(f)
      if l and x >= l and x <= l + w and y >= b and y <= b + h and (not best or Above(f, best)) then best = f end
    end
  end
  return best
end
function TAP(x, y)
  local f = AT(x, y)
  if not f then return nil end
  Fire(f, "OnEnter"); Fire(f, "OnMouseDown", "LeftButton")
  if f._.scripts.OnClick and not f._.off then Fire(f, "OnClick", "LeftButton", false) end
  Fire(f, "OnMouseUp", "LeftButton"); Fire(f, "OnLeave")
  return f
end
function PLAIN(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- the visible texts, and the spot of the button that carries one
local function Texts(f, out)
  for _, r in ipairs(f._.regs) do if r._.otype == "FontString" and r._.shown and (r._.text or "") ~= "" then out[#out + 1] = PLAIN(r._.text) end end
  for _, k in ipairs(f._.kids) do if k._.shown then Texts(k, out) end end
  return out
end
function TEXTS(name) local f = _G[name]; if not (f and Visible(f)) then return nil end return table.concat(Texts(f, {}), "\n") end
-- taps the button that says [text], or the window or button of that name
function TAPTEXT(text)
  local hit = _G[text]
  hit = type(hit) == "table" and hit._ and Visible(hit) and hit or nil
  for _, f in ipairs(MADE) do if f._.scripts.OnClick and Visible(f) and not hit then
    for _, r in ipairs(f._.regs) do if r._.otype == "FontString" and r._.shown and PLAIN(r._.text) == text then hit = f end end
  end end
  if not hit then return nil, "no button on the screen says " .. text end
  local l, b, w, h = Rect(hit)
  if not l then return nil, text .. " has no place on the screen" end
  if hit:GetEffectiveAlpha() < 0.05 then return nil, text .. " can't be seen" end
  if l < -1 or b < -1 or l + w > SCREEN_W + 1 or b + h > SCREEN_H + 1 then return nil, text .. " is off the screen" end
  local got = TAP(l + w / 2, b + h / 2)
  if got ~= hit then return nil, text .. " is covered by " .. tostring(got and got._.name or "another window") end
  return true
end
local function Ours(f) while f do if (f._.name or ""):find("^LevelSmith") then return true end f = f._.parent end return false end
-- everything drawn, back to front: what thor.py paints (DS Forever's and the game's art isn't here, so theirs is left out)
function DRAW()
  local out = {}
  local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
  local fr = {}
  for _, f in ipairs(MADE) do if f ~= UIParent and f ~= WorldFrame and Visible(f) and not (f._.name or ""):find("^WowCompanion") and f:GetEffectiveAlpha() > 0.01 then fr[#fr + 1] = f end end
  table.sort(fr, function(a, b) return Above(b, a) end)
  for _, f in ipairs(fr) do
    local l, b, w, h = Rect(f)
    local a = f:GetEffectiveAlpha()
    if l and f._.backdrop and f._.bg then out[#out + 1] = { t = "box", x = l, y = SCREEN_H - b - h, w = w, h = h, bg = f._.bg, edge = f._.edge, a = a } end
    local rs = {}
    for i, r in ipairs(f._.regs) do if r._.shown and (LAYER[r._.layer] or 3) < 5 then rs[#rs + 1] = { r, (LAYER[r._.layer] or 3) * 1000 + i } end end
    table.sort(rs, function(p, q) return p[2] < q[2] end)
    for _, p in ipairs(rs) do
      local r = p[1]
      local rl, rb, rw, rh = Rect(r)
      if rl then
        local d = { x = rl, y = SCREEN_H - rb - rh, w = rw, h = rh, a = a * r._.alpha }
        if r._.otype == "FontString" and (r._.text or "") ~= "" then
          d.t, d.text, d.size, d.color, d.jh, d.jv, d.wrap = "text", r._.text, (r._.size or 12) * r:GetEffectiveScale(), r._.tcolor, r._.jh, r._.jv, r._.wrap ~= false
          d.wide = (r._.w or 0) > 0
          out[#out + 1] = d
        elseif r._.otype == "Texture" and (r._.color or (r._.tex and Ours(f))) then
          d.t, d.color, d.vertex, d.tex, d.rot, d.desat = "tex", r._.color, r._.vertex, r._.tex and tostring(r._.tex) or nil, r._.rot, r._.desat
          out[#out + 1] = d
        end
      end
    end
  end
  return out
end

-- THE CHARACTER --------------------------------------------------------------------------------------------------------------------
ME = ME or { name = "Thornwick", realm = "Test Realm", class = "Rogue", race = "Night Elf", side = "Alliance", level = 7, money = 50000, map = 1438, x = 0.56, y = 0.60,
             zone = "Teldrassil", skills = {}, bags = {}, known = {} }
local MAPS = { [1438] = { "Teldrassil", 3, 1414, 10200, 1500, 5091, 3393 }, [1414] = { "Kalimdor", 2, 947, 12799, 17066, 36800, 24533 }, [947] = { "Azeroth", 1, nil, 0, 0, 1, 1 } }
local PROF = { [171] = { "Alchemy", 2259, 1 }, [164] = { "Blacksmithing", 2018, 2 }, [185] = { "Cooking", 2550, 3 }, [333] = { "Enchanting", 7411, 4 }, [202] = { "Engineering", 4036, 5 },
               [129] = { "First Aid", 3273, 6 }, [165] = { "Leatherworking", 2108, 7 }, [197] = { "Tailoring", 3908, 8 } }
local function Me(u) return u == nil or u == "player" end
function UnitName(u) if Me(u) then return ME.name, nil end end
UnitNameUnmodified = UnitName
function UnitFullName(u) if Me(u) then return ME.name, ME.realm end end
function GetRealmName() return ME.realm end
GetNormalizedRealmName = function() return (ME.realm:gsub(" ", "")) end
function UnitGUID(u) if Me(u) then return "Player-1-0000001" end end
function GetNumSubgroupMembers() return 0 end
function GetNumGroupMembers() return 0 end
function UnitLevel() return ME.level end
function UnitClass() return ME.class, ME.class:upper(), 4 end
function UnitRace() return ME.race, (ME.race:gsub(" ", "")), 4 end
function UnitFactionGroup() return ME.side, ME.side end
function UnitExists(u) return u == "player" end
function UnitIsPlayer(u) return u == "player" end
function UnitIsUnit(a, b) return a == b end
function UnitIsDeadOrGhost() return false end
UnitIsDead, UnitIsGhost, UnitAffectingCombat, UnitInVehicle, UnitOnTaxi, IsMounted, IsInGroup, IsInRaid, IsInGuild = UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost, UnitIsDeadOrGhost
function UnitHealth() return 150 end UnitHealthMax = UnitHealth
function UnitPower() return 100 end UnitPowerMax = UnitPower
function UnitPowerType() return 3, "ENERGY" end
function UnitXP() return 10 end function UnitXPMax() return 5000 end
function UnitCastingInfo() end function UnitChannelInfo() end
function UnitPosition() local m = MAPS[ME.map]; return m[4] - ME.y * m[7], m[5] - ME.x * m[6], 0, 1 end
function GetPlayerFacing() return 0 end
function GetMoney() return ME.money end
function GetZoneText() return ME.zone end GetRealZoneText, GetSubZoneText, GetMinimapZoneText = GetZoneText, function() return "Dolanaar" end, GetZoneText
function IsInInstance() return false, "none" end
function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "71619", "Dec 18 2026", 16001 end
function GetScreenWidth() return SCREEN_W end function GetScreenHeight() return SCREEN_H end
function GetPhysicalScreenSize() return 1920, 1080 end
function GetCursorPosition() return 0, 0 end
function GetFramerate() return 60 end
function GetCVar() return nil end SetCVar = function() end GetCVarBool = function() return false end
C_CVar = { GetCVar = GetCVar, GetCVarBool = GetCVarBool, SetCVar = SetCVar }
function PlaySound() end
SOUNDKIT = { U_CHAT_SCROLL_BUTTON = 1 }
Enum = { UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3 }, TradeskillRelativeDifficulty = { Optimal = 0, Medium = 1, Easy = 2, Trivial = 3 },
         CraftingReagentType = { Basic = 1 }, SpellBookSpellBank = { Player = 0, Pet = 1 }, TooltipDataType = { Item = 0 }, ItemQuality = { Common = 1 } }
C_Log = { LogMessage = function(a, b) LOG[#LOG + 1] = b or a end }
C_AddOns = { GetAddOnMetadata = function(a, f) return TOC[a] and TOC[a][f] end, IsAddOnLoaded = function(a) return TOC[a] ~= nil, TOC[a] ~= nil end, GetNumAddOns = function() return 0 end,
             GetAddOnInfo = function(a) return a, a end }
TOC = {}
C_Map = {
  GetBestMapForUnit = function() return ME.map end,
  GetPlayerMapPosition = function(m) if m == ME.map then return CreateVector2D(ME.x, ME.y) end end,
  GetMapInfo = function(m) local i = MAPS[m]; if i then return { mapID = m, name = i[1], mapType = i[2], parentMapID = i[3] or 0 } end end,
  GetMapWorldSize = function(m) local i = MAPS[m]; if i then return i[6], i[7] end return 0, 0 end,
  GetWorldPosFromMapPos = function(m, v) local i = MAPS[m]; if i then return 1, CreateVector2D(i[4] - v.y * i[7], i[5] - v.x * i[6]) end end,
  GetMapPosFromWorldPos = function(_, v, m) local i = MAPS[m]; if i then return m, CreateVector2D((i[5] - v.y) / i[6], (i[4] - v.x) / i[7]) end end,
}
-- bags, items
local ITEM_CLASS = 7
function COUNT(id) return ME.bags[id] or 0 end
function GIVE(id, n) ME.bags[id] = COUNT(id) + n end
local function Info(id)
  id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)"))
  local name = id and ITEMS[id]
  if not name then return end
  return name, "|cffffffff|Hitem:" .. id .. "|h[" .. name .. "]|h|r", 1, 1, 0, "Trade Goods", "Herb", 20, "", 134400, 5, ITEM_CLASS, 9, 0
end
C_Item = { GetItemCount = function(id) return COUNT(id) end, GetItemInfo = Info, GetItemNameByID = function(id) return (Info(id)) end, GetItemIconByID = function() return 134400 end,
           GetItemQualityByID = function() return 1 end, GetItemInfoInstant = function(id) if Info(id) then return tonumber(id), "Trade Goods", "Herb", "", 134400, ITEM_CLASS, 9 end end,
           RequestLoadItemDataByID = function() end, IsItemDataCachedByID = function() return true end, GetItemMaxStackSizeByID = function() return 20 end }
GetItemCount, GetItemInfo = C_Item.GetItemCount, Info
local function Slots() local ids = {}; for id, n in pairs(ME.bags) do while n > 0 do ids[#ids + 1] = { id, math.min(20, n) }; n = n - 20 end end table.sort(ids, function(a, b) return a[1] < b[1] end) return ids end
C_Container = { GetContainerNumSlots = function(b) return b >= 0 and b <= 4 and 16 or 0 end,
  GetContainerItemInfo = function(b, s) local e = b >= 0 and b <= 4 and Slots()[b * 16 + s]; if e then return { itemID = e[1], stackCount = e[2], iconFileID = 134400, quality = 1, itemName = ITEMS[e[1]], hyperlink = select(2, Info(e[1])) } end end,
  GetContainerItemID = function(b, s) local e = Slots()[b * 16 + s]; return e and e[1] end, GetContainerItemLink = function(b, s) local e = Slots()[b * 16 + s]; return e and select(2, Info(e[1])) end,
  GetContainerNumFreeSlots = function(b) return b >= 0 and b <= 4 and math.max(0, math.min(16, 80 - #Slots())) or 0, 0 end }
C_Spell = { GetSpellName = function(id) for _, p in pairs(PROF) do if p[2] == id then return p[1] end end return RECIPES[id] and RECIPES[id].name end, GetSpellInfo = function(id) return RECIPES[id] and { name = RECIPES[id].name, spellID = id, iconID = 134400 } end,
            GetSpellTexture = function() return 134400 end }

-- PROFESSIONS: the game's window is ProfessionsFrame, with the book (K) as a page of it ------------------------------------------------
ProfessionsFrame = CreateFrame("Frame", "ProfessionsFrame", UIParent)
ProfessionsFrame:SetSize(750, 520); ProfessionsFrame:SetPoint("LEFT", UIParent, "LEFT", 20, 40); ProfessionsFrame:Hide()
ProfessionsFrame._.mouse = nil
ProfessionsFrame.BookPage = CreateFrame("Frame", nil, ProfessionsFrame); ProfessionsFrame.BookPage:Hide()
ProfessionsFrame.CloseButton = CreateFrame("Button", nil, ProfessionsFrame)
local openLine, lastLine, order = nil, nil, {}
for line in pairs(PROF) do order[#order + 1] = line end
table.sort(order)
local MAINS = { [171] = true, [164] = true, [333] = true, [202] = true, [165] = true, [197] = true }
function GetProfessions()
  local m = {}
  local place = { [129] = 3, [185] = 5 }
  local r, n = {}, 0
  for i, line in ipairs(order) do if ME.skills[line] then if MAINS[line] then n = n + 1; r[n] = i else r[place[line]] = i end end end
  return r[1], r[2], r[3], r[4], r[5]
end
function GetProfessionInfo(i)
  local line = order[i]
  local s = ME.skills[line]
  if s then return PROF[line][1], 136240, s[1], s[2], 1, i * 10, line, 0 end
end
C_SpellBook = { GetSpellBookItemInfo = function(slot) local line = order[(slot - 1) / 10]; if line then return { spellID = PROF[line][2], itemType = 1, name = PROF[line][1] } end end,
                GetSpellBookItemName = function(slot) local line = order[(slot - 1) / 10]; if line then return PROF[line][1] end end, GetSpellBookItemTexture = function() return 136240 end }
C_SkillInfo = {}
local function Rec(id) local r = RECIPES[id]; if r then return r end end
local function Diff(r, skill) if skill < r.yellow then return 0 elseif skill < (r.yellow + r.grey) / 2 then return 1 elseif skill < r.grey then return 2 end return 3 end
local function InfoOf(line) local s = line and ME.skills[line]; if s then return { professionID = line, professionName = PROF[line][1], skillLevel = s[1], maxSkillLevel = s[2], skillModifier = 0, isPrimaryProfession = MAINS[line] == true } end end
local function Can(id) local n = 999; for item, need in pairs(Rec(id).mats) do n = math.min(n, math.floor(COUNT(item) / need)) end return n end
C_TradeSkillUI = {
  IsTradeSkillReady = function() return openLine ~= nil end, IsTradeSkillLinked = function() return false end, IsTradeSkillGuild = function() return false end, IsNPCCrafting = function() return false end,
  GetBaseProfessionInfo = function() return InfoOf(openLine or (ProfessionsFrame.BookPage:IsShown() and lastLine)) or { professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0 } end,
  GetChildProfessionInfo = function() return InfoOf(openLine) or { professionID = 0 } end,
  GetProfessionInfoBySkillLineID = function(line) return InfoOf(line) or { professionID = line, professionName = PROF[line] and PROF[line][1] or "", skillLevel = 0, maxSkillLevel = 0 } end,
  CanTradeSkillShowCraftingUI = function() return true end,
  GetAllRecipeIDs = function() local out = {}; for id, r in pairs(RECIPES) do if openLine and r.prof == PROF[openLine][1]:lower():gsub(" ", "") then out[#out + 1] = id end end table.sort(out) return out end,
  GetRecipeInfo = function(id) local r = Rec(id); if not r then return end local line = LINE[r.prof]; local s = ME.skills[line] or { 0, 0 }
    return { recipeID = id, name = r.name, learned = ME.known[id] == true, relativeDifficulty = Diff(r, s[1]), categoryID = 1, icon = 134400, numSkillUps = 1, maxTrivialLevel = r.grey, itemLevel = r.learn, canCreateMultiple = true, craftable = true } end,
  GetRecipeSchematic = function(id) local r = Rec(id); if not r then return end local sl = {}
    for item, need in pairs(r.mats) do sl[#sl + 1] = { reagentType = 1, required = true, quantityRequired = need, reagents = { { itemID = item } } } end
    table.sort(sl, function(a, b) return a.reagents[1].itemID < b.reagents[1].itemID end)
    return { recipeID = id, name = r.name, outputItemID = r.makes, quantityMin = r.makesN or 1, quantityMax = r.makesN or 1, reagentSlotSchematics = sl } end,
  GetCategoryInfo = function(c) return { categoryID = c, name = "Recipes", uiOrder = 1 } end, GetCraftableCount = function(id) return Rec(id) and Can(id) or 0 end,
  IsRecipeInSkillLine = function() return true end, IsRecipeTracked = function() return false end, GetRecipeRequirements = function() return {} end, GetRecipeCooldown = function() end,
  GetRecipeDescription = function() return "" end, GetRemainingRecasts = function() return 0 end, OpenRecipe = function() end, GetTradeSkillLine = function() return openLine end,
  GetRecipeLink = function() end, SetRecipeTracked = function() end,
  CraftRecipe = function(id, n) CRAFT(id, n or 1) end, OpenTradeSkill = function(line) return OPEN(line) end,
}
LINE = { alchemy = 171, blacksmithing = 164, cooking = 185, enchanting = 333, engineering = 202, firstaid = 129, leatherworking = 165, tailoring = 197 }
function KNOW(id) ME.known[id] = true end
function GO(map, zone, x, y) ME.map, ME.zone, ME.x, ME.y = map, zone, x, y end
function OPEN(line)
  if not ME.skills[line] then return false end
  openLine, lastLine = line, line
  ProfessionsFrame.BookPage:Hide(); ProfessionsFrame:Show()
  FIRE("TRADE_SKILL_SHOW"); FIRE("TRADE_SKILL_LIST_UPDATE")
  return true
end
-- K: the book is a page of the same window, and the client still answers with the profession that was open last
function BOOK() ProfessionsFrame:Show(); ProfessionsFrame.BookPage:Show() end
function CLOSE() ProfessionsFrame:Hide(); ProfessionsFrame.BookPage:Hide(); if openLine then openLine = nil; FIRE("TRADE_SKILL_CLOSE") end end
function SKILL(line, skill, cap) ME.skills[line] = { skill, cap }; FIRE("SKILL_LINES_CHANGED") end
-- one craft: takes the materials, gives the item, and a point by the recipe's colour (the odds: 100, 75, 25, 0 %)
local seed = 7
local function Roll() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
function CRAFT(id, n)
  local r = Rec(id)
  local line = LINE[r.prof]
  local s, done = ME.skills[line], 0
  for _ = 1, n do
    if not ME.known[id] or Can(id) < 1 then break end
    for item, need in pairs(r.mats) do ME.bags[item] = COUNT(item) - need end
    if r.makes then GIVE(r.makes, r.makesN or 1) end
    done = done + 1
    if s[1] < s[2] and Roll() < ({ [0] = 1, 0.75, 0.25, 0 })[Diff(r, s[1])] then s[1] = s[1] + 1 end
  end
  FIRE("TRADE_SKILL_LIST_UPDATE"); FIRE("SKILL_LINES_CHANGED"); FIRE("BAG_UPDATE_DELAYED")
  return done
end
-- typed in chat
function SLASH(text)
  local cmd, rest = text:match("^(/%S+)%s*(.*)$")
  for k, fn in pairs(SlashCmdList) do for i = 1, 9 do if _G["SLASH_" .. k .. i] == cmd then fn(rest, DEFAULT_CHAT_FRAME); return true end end end
  return false
end
-- POLESTAR, the quest guide DS Forever steps aside for ours: its window, always up, as on the Thor
function POLESTAR()
  PolestarGuideFrame = CreateFrame("Frame", "PolestarGuideFrame", UIParent, "BackdropTemplate")
  local f = PolestarGuideFrame
  f:SetSize(300, 90); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -120)
  f:SetBackdrop({}); f:SetBackdropColor(0.05, 0.05, 0.07, 0.9); f:SetBackdropBorderColor(0.5, 0.4, 0.2, 1)
  local t = f:CreateFontString(nil, "OVERLAY"); t:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -12); t:SetFont("", 13); t:SetText("Polestar: next quest"); t:SetTextColor(1, .82, .3)
  Polestar = { Hidden = function() return false end, HideKeepsArrow = function() return false end, On = function() end, SetHidden = function() end }
end
function ENTER(names)
  for _, n in ipairs(names) do FIRE("ADDON_LOADED", n) end
  FIRE("PLAYER_LOGIN"); FIRE("PLAYER_ENTERING_WORLD", true, false); FIRE("LOADING_SCREEN_DISABLED")
end
