-- The plan holds (desktop only): the craft card keeps to the route your shopping list was made for, and says why the craft on it is the
-- right one. When another recipe you know would clearly cost less it says so with the amounts, and changes only when you pick it.
--   LS.Spare(option)   true when a craft of it takes nothing your route still needs
local _, LS = ...
local ceil, max = math.ceil, math.max
local LEAST, SHARE = 1000, 0.15                               -- copper, and share of the guide's cost: less isn't worth a word

-- What you hold beyond what this profession's route still uses
local function Extra()
  local need = LS.NeedsOf(LS.CharDB(), LS.prof)
  return function(id) return max(0, LS.Have(id) - (need[id] or 0)) end
end
function LS.Spare(o)
  local extra = Extra()
  for _, m in ipairs(o.mats or {}) do if not LS.IsVendorItem(m.id) and extra(m.id) < m.per then return false end end
  return true
end

local function Open() return LS.OpenWindowFrame and LS.OpenWindowFrame() end
-- What the rest of the step still costs you, after what a vendor pays for the results; nil without every price
local function GuideCost(s, guide)
  local sum = 0
  for _, m in ipairs(s.mats or {}) do
    if m.missing > 0 then
      local p = LS.Price(m.id)
      if not p then return nil end
      sum = sum + p * m.missing
    end
  end
  return sum - (guide and guide.out and LS.SellPrice(guide.out) or 0) * s.craftsLeft
end
local function Better(s, skill)
  local list, guide, best = LS.CraftOptions() or {}, nil, nil
  for _, o in ipairs(list) do if o.id == s.spell then guide = o end end
  local cost = GuideCost(s, guide)
  if not cost then return nil, false end
  local extra = Extra()
  for _, o in ipairs(list) do
    if o.id ~= s.spell and (o.diff == "optimal" or o.diff == "medium") then
      local n, sum = ceil((s.to - skill) / o.gain * 1.15), 0
      for _, m in ipairs(o.mats) do
        local buy = max(0, m.per * n - extra(m.id))
        if buy > 0 then
          if not m.price then sum = nil break end
          sum = sum + m.price * buy
        end
      end
      if sum and #o.mats > 0 then
        sum = sum - (o.out and LS.SellPrice(o.out) or 0) * n
        if not best or sum < best.cost then best = { name = o.name, id = o.id, n = n, cost = sum } end
      end
    end
  end
  if best and cost > 0 and cost - best.cost >= max(LEAST, cost * SHARE) then best.guide = cost; return best, true end
  return nil, true
end

local GetState = LS.GetState
function LS.GetState()
  local st = GetState()
  local s = st and st.step
  if not s or s.picked or s.smart or s.grey or st.unlearned or st.capped or not s.learned then return st end
  local r = LS.route[s.index]
  if r.makes or r.makesName then s.plan = "Later crafts on your route use what this makes, so your list counts on it."
  elseif s.cheaper then return st
  elseif Open() then
    local ok, b, priced = pcall(Better, s, math.floor(st.skill))
    if not ok then LS.lastError = b return st end
    if b and not r.also and not r.once then
      local M = LS.T.Money
      s.cheaper = b.name .. ": about " .. M(max(0, b.cost)) .. " for " .. b.n .. " crafts instead of " .. M(b.guide) .. ". You know it: pick it in More."
      s.cheaperSave, s.cheaperName, s.cheaperKnown = b.guide - b.cost, b.name, true
    elseif priced and not b then s.plan = "No recipe you know gets you to " .. s.to .. " for less right now."
    else s.plan = "Your shopping list is made for this craft." end
  else s.plan = "Your shopping list is made for this craft." end
  return st
end
