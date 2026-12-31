-- What the game says about recipes, kept for a moment (desktop only). A profession window lists some 300 recipes and one refresh of the
-- guide reads the whole list from several places: asking the game each time made opening the window and every craft stutter.
--   LS.TS   use it like C_TradeSkillUI. The game's own table is never touched, so nothing of the game's is affected.
-- Kept: what a recipe is made of (never changes), and what the list says about it until the game reports news of the list or of a skill,
-- or for a few seconds. How many you can craft is kept for one frame. Everything else goes straight to the game.
-- Treat what comes back as read-only: others get the same table.
local _, LS = ...
local TS = C_TradeSkillUI
if not TS then return end
local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
local KEEP = 5                                                -- seconds
local schematics, infos, counts, ids = {}, {}, {}, nil
local at, frame = 0, nil

local function Now() return GetTime and GetTime() or 0 end
LS.recipeNews = 0                                             -- goes up with every change
local function Forget() infos, counts, ids = {}, {}, nil; LS.recipeNews = LS.recipeNews + 1 end
LS.RecipesForget = Forget
local function Fresh()
  local now = Now()
  if now - at >= KEEP or now < at then Forget(); at = now end
  if frame ~= now then frame, counts = now, {} end
end

local own = {}
function own.GetAllRecipeIDs()
  Fresh()
  if ids then return ids end
  local t = TS.GetAllRecipeIDs()
  if type(t) == "table" and #t > 0 then ids = t end           -- an empty list is one still loading: ask again
  return t
end
function own.GetRecipeInfo(rid, ...)
  if rid == nil or select("#", ...) > 0 then return TS.GetRecipeInfo(rid, ...) end
  Fresh()
  local t = infos[rid]
  if t == nil then
    t = TS.GetRecipeInfo(rid)
    if type(t) == "table" then infos[rid] = t end
  end
  return t
end
-- Only the parts LevelSmith reads: the game's own tables are large, and there are hundreds of them.
function own.GetRecipeSchematic(rid, recraft, ...)
  if rid == nil or recraft or select("#", ...) > 0 then return TS.GetRecipeSchematic(rid, recraft, ...) end
  local t = schematics[rid]
  if t then return t end
  local s = TS.GetRecipeSchematic(rid, false)
  if type(s) ~= "table" then return s end
  t = { name = s.name, icon = s.icon, outputItemID = s.outputItemID, quantityMin = s.quantityMin, quantityMax = s.quantityMax }
  if type(s.reagentSlotSchematics) == "table" then
    t.reagentSlotSchematics = {}
    for _, slot in ipairs(s.reagentSlotSchematics) do
      local first = type(slot.reagents) == "table" and slot.reagents[1]
      if slot.required ~= false or slot.reagentType == BASIC then          -- an extra you may add isn't a material you need
        table.insert(t.reagentSlotSchematics, { quantityRequired = slot.quantityRequired, reagents = { first and { itemID = first.itemID } or nil } })
      end
    end
    if #t.reagentSlotSchematics > 0 then schematics[rid] = t end
  end
  return t
end
function own.GetCraftableCount(rid, ...)
  if rid == nil or select("#", ...) > 0 then return TS.GetCraftableCount(rid, ...) end
  Fresh()
  local n = counts[rid]
  if n == nil then n = TS.GetCraftableCount(rid); counts[rid] = n end
  return n
end
for k in pairs(own) do if type(TS[k]) ~= "function" then own[k] = nil end end
LS.TS = setmetatable(own, { __index = TS })

-- What recipes are made of is read a few milliseconds a frame as soon as a window opens, before the guide asks for all of it at once.
local warm = CreateFrame("Frame")
warm:Hide()
local list, next_
warm:SetScript("OnUpdate", function(self)
  local clock = debugprofilestop
  local till = clock and clock() + 3
  for _ = 1, till and 400 or 40 do
    local rid = list and list[next_]
    if not rid then list = nil; self:Hide() return end
    next_ = next_ + 1
    if not schematics[rid] then pcall(own.GetRecipeSchematic, rid, false) end
    if till and clock() > till then return end
  end
end)
local function Warm()
  local ok, t = pcall(own.GetAllRecipeIDs)
  if ok and type(t) == "table" and #t > 0 and list ~= t then list, next_ = t, 1; warm:Show() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_DATA_SOURCE_CHANGING",
                     "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  if e == "BAG_UPDATE_DELAYED" then counts = {}; LS.recipeNews = LS.recipeNews + 1 return end
  Forget()
  if e == "TRADE_SKILL_CLOSE" then list = nil; warm:Hide()
  elseif e == "TRADE_SKILL_SHOW" or e == "TRADE_SKILL_LIST_UPDATE" then Warm() end
end)
