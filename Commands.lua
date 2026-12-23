-- Shared by both editions: the /ls commands that need no window of ours, what they print in chat, and the key bindings. Each edition's
-- main file adds its own to LS.Cmd (help, picker, shop, options, plan, ...).
local _, LS = ...
local T, floor = LS.T, math.floor
local say = function(t) LS.Say(t) end
local Cmd = {}
LS.Cmd = Cmd

function Cmd.open() LS.OpenCurrent() end
function Cmd.check()
  if LS.NoRecipes() then return end
  local issues = LS.RouteCheck()
  if not issues then say("open your " .. tostring(LS.PROFNAME) .. " window first, then type /ls check.") return end
  LS.NoteCheck(issues); LS.Refresh()
  local gk = issues.greyKnown or 0
  if #issues == 0 then
    if gk == 0 then
      say("every " .. LS.PROFNAME .. " route step is in your recipe list. Your game doesn't say where recipes go grey, so that part can't be checked here: the craft card still warns you the moment a recipe actually turns grey.")
    else
      say("the " .. LS.PROFNAME .. " route matches your game: every step is in your recipe list and none goes grey early (" .. gk .. " of " .. #LS.route .. " steps had a grey level to check).")
    end
    return
  end
  say(#issues .. " " .. LS.PROFNAME .. " steps need a look (send me these lines and I'll fix the route):")
  for _, x in ipairs(issues) do print("  " .. x.text) end
  print("  'not in your recipe list' is normal for recipes you haven't learned yet; the card's Get note says where they come from.")
end
function Cmd.spec(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local trees = LS.SpecTrees()
  if arg == "" then
    local _, name, how = LS.Spec()
    local names = {}
    for _, t in ipairs(trees) do names[#names + 1] = t[1]:lower() end
    say("upgrades are judged for your " .. LS.SpecName() .. (how == "talents" and " (from your talents)" or how == "set" and " (you set it)" or " (your class's leveling default until you spend talent points)")
      .. ". Change it: /ls spec " .. table.concat(names, " | ") .. " | auto")
    return
  end
  if arg == "auto" then LS.DB().spec = nil
  else
    local found
    for _, t in ipairs(trees) do if t[1]:lower() == arg:lower() then found = t[1] end end
    if not found then say("no " .. arg .. " spec for your class. Try /ls spec on its own for the list.") return end
    LS.DB().spec = found
  end
  if LS.AdviceReset then LS.AdviceReset() end
  LS.Refresh()
  if LS.OptionsUpdate then LS.OptionsUpdate() end
  say("upgrades are now judged for your " .. LS.SpecName() .. ".")
end
function Cmd.de(arg)
  local db = LS.DB()
  local on
  if arg == "on" then on = true elseif arg == "off" then on = false else on = db.deTips == false end
  db.deTips = on
  if LS.RefreshSettings then LS.RefreshSettings() end
  say(on and "item tooltips show what an item likely disenchants into, what that's worth, and whether to sell or disenchant it."
         or "disenchant advice in item tooltips is off.")
end
function Cmd.mat(arg)
  local db = LS.DB()
  local on
  if arg == "on" then on = true elseif arg == "off" then on = false else on = db.matTips == false end
  db.matTips = on
  if LS.RefreshSettings then LS.RefreshSettings() end
  say(on and "material tooltips show how many you need, how to get it, the best place and what else to farm on the same trip."
         or "farming help in material tooltips is off.")
end
function Cmd.bags()
  local list, s = LS.BagAdvice()
  if #list == 0 then say("no gear in your bags that can be disenchanted.") return end
  say("the gear in your bags, best first:")
  local M, P, C = LS.T.Money, LS.T.Paint, LS.T.C
  local WORD = { auction = "auction", disenchant = s.enchanter and "disenchant" or "as dust", vendor = "vendor", unknown = "no prices yet" }
  for i, v in ipairs(list) do
    if i > 20 then print("  and " .. (#list - 20) .. " more") break end
    local col = (v.action == "disenchant" and C.good) or (v.action == "auction" and C.info) or C.dim
    print("  " .. v.link .. "  " .. P(col, WORD[v.action] or v.action) .. (v.value and ("  " .. M(v.value)) or "")
      .. ((v.gain or 0) > 0 and v.action ~= "vendor" and P(C.faint, "  (+" .. M(v.gain) .. " over the vendor)") or ""))
  end
  local line = LS.BagSummary()
  if line then say(line:gsub(" /ls bags lists them%.", "")) end
end
function Cmd.auto(arg)
  local on
  if arg == "on" then on = true elseif arg == "off" then on = false else on = not LS.SmartOn() end
  LS.SetSmart(on)
  say(on and "the craft card follows LevelSmith's advice: guaranteed points with your own materials first, never green."
         or "the craft card follows the guide's route.")
  if LS.OptionsUpdate then LS.OptionsUpdate() end
end
Cmd.cheapest = Cmd.auto
function Cmd.craft(arg) LS.CraftCurrent(arg ~= "" and arg or nil) end
function Cmd.go(arg) LS.GoTrainer(arg:match("^(%a+)")) end
function Cmd.stop() LS.NavStop() end
function Cmd.next()
  local t = LS.state and LS.state.training
  if t then LS.NextTrainer(t.rank); LS.Refresh() else say("no training needed right now.") end
end

-- Short names people actually type. Anything else is matched as the start of a profession name ("ench", "first").
local PROF_ALIAS = { lw = "leatherworking", bs = "blacksmithing", fa = "firstaid", alch = "alchemy", eng = "engineering",
                     ench = "enchanting", tail = "tailoring", cook = "cooking", herb = "herbalism", herbs = "herbalism", skin = "skinning", fish = "fishing", smith = "blacksmithing", leather = "leatherworking" }

-- Returns the profession key for what was typed, or nil plus the list of keys it could have meant.
local function MatchProfession(arg)
  local want = (arg or ""):lower():gsub("[^%a]", "")          -- "first aid" and "first-aid" both become "firstaid"
  if want == "" then return nil, {} end
  want = PROF_ALIAS[want] or want
  local hits = {}
  for k, P in pairs(LS.PROFS) do
    local full = P.name:lower():gsub("[^%a]", "")
    if full == want then return k, { k } end                    -- an exact name always wins
    if full:sub(1, #want) == want then hits[#hits + 1] = k end
  end
  table.sort(hits)
  if #hits == 1 then return hits[1], hits end
  return nil, hits
end

local function SortedKeys()
  local all = {}
  for k in pairs(LS.PROFS) do all[#all + 1] = k end
  table.sort(all)
  return all
end

function Cmd.prof(arg)
  local key, hits = MatchProfession(arg)
  local windowOpen = LS.OpenWindowFrame() or LS.windowOpen
  if key and not windowOpen then LS.CharDB().active = key; LS.Track(key) return end
  if key then
    -- the guide always follows an open profession window, so there is nothing to switch while one is open
    local openKey = (LS.OpenWindowFrame() or LS.windowOpen) and LS.ProfKey(LS.ProfInfo())
    if openKey and openKey ~= key then
      say("the guide follows the profession window you have open (" .. LS.PROFS[openKey].name .. "). Close it first, or open "
        .. LS.PROFS[key].name .. " instead.")
      return
    end
    LS.SetProfession(key); LS.CharDB().active = key; LS.DB().hidden = false
    say("tracking " .. LS.PROFNAME .. "."); LS.Refresh()
    return
  end
  local names = {}
  for _, k in ipairs(#hits > 1 and hits or SortedKeys()) do names[#names + 1] = LS.PROFS[k].name:lower() end
  if #hits > 1 then
    say("that could be " .. table.concat(names, " or ") .. ". Type a few more letters.")
  else
    say("use /ls prof " .. table.concat(names, " | ") .. " (now: " .. LS.PROFNAME .. ").")
  end
end

function Cmd.status()
  say("all professions:")
  for _, r in ipairs(LS.Overview()) do
    if not r.skill then
      print("  " .. r.name .. ": not seen yet (open its window once)")
    elseif not r.step then
      print("  " .. r.name .. " " .. r.skill .. "/" .. r.total .. ": route complete")
    else
      local line = "  " .. r.name .. " " .. r.skill .. "/" .. r.total .. ": "
      local t = r.training
      line = line .. (t and t.atCap and "train first, then " or "") .. (r.gather and "gather " or "craft ") .. r.step .. " (" .. r.range .. ")"
      if t then
        line = line .. " | train " .. t.rank .. ": " .. (t.status == "ready" and "ready now" or (t.status == "level" and ("needs level " .. t.minLevel) or ("at skill " .. t.minSkill)))
        if t.trainer then line = line .. " (" .. t.trainer.name .. ", " .. t.trainer.zone .. ")" end
      end
      print(line)
    end
  end
end

function Cmd.nav(arg)
  local db = LS.DB()
  local m = arg:match("^(%a+)")
  if m == "auto" or m == "tomtom" or m == "blizzard" or m == "arrow" then
    db.nav = m; say("navigation: " .. m)
    if LS.RefreshSettings then LS.RefreshSettings() end
  else
    say("use /ls nav auto, tomtom, blizzard or arrow (now: " .. (db.nav or "auto") .. ").")
  end
end

function Cmd.export()
  local ex = LS.DB().export or {}
  print("LS1|" .. tostring(ex.skill) .. "|" .. tostring(ex.recipe) .. "|" .. tostring(ex.craftsLeft)
    .. "|" .. tostring(ex.until_) .. "|" .. table.concat(ex.need or {}, ";"))
end

function Cmd.debug()
  local db = LS.DB()
  local TS = C_TradeSkillUI
  local info = LS.ProfInfo()
  print("|cff9fb4ffLevelSmith debug|r  v" .. tostring(LS.version))
  if LS.lastError then print("last error: " .. tostring(LS.lastError)) else print("last error: none") end
  local ls = LS.lastShow
  print("player dead:", tostring(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")), "| last refresh:", ls and ((ls.show and "shown" or "hidden")
    .. " (window open " .. tostring(ls.open) .. ", hidden setting " .. tostring(ls.hidden) .. ", " .. tostring(ls.mode) .. ")") or "none",
    "| panel shown:", LS.frame and (tostring(LS.frame:IsShown()) .. " alpha: " .. string.format("%.2f", LS.frame:GetAlpha() or -1)) or "no panel in this edition")
  print("layout:", LS.Mode and LS.Mode() or "none", "hidden:", tostring(db.hidden), "scale:", tostring(db.scale), "alpha:", tostring(db.alpha),
        "view:", tostring(LS.frame and LS.frame.layoutMode), "tracking:", tostring(LS.prof), "key from window:", tostring((LS.ProfKey(info))))
  print("font:", tostring(LS.T and LS.T.FONT), "| nav options here:", LS.NavProviders and LS.NavProviders() or "?",
        "| GetPlayerFacing:", GetPlayerFacing and "yes" or "NO", "| GetMapWorldSize:", (C_Map and C_Map.GetMapWorldSize) and "yes" or "NO")
  print("TomTom:", TomTom and "yes" or "no", "Auctionator:", LS.PriceSource() or "no", "nav:", db.nav or "auto",
        "player map:", tostring(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")))
  print("faction:", tostring(UnitFactionGroup and UnitFactionGroup("player")), "maxSkill saved:", tostring(LS.PDB().maxSkill))
  print("C_TradeSkillUI:", TS and "yes" or "NO")
  for _, fn in ipairs({ "GetBaseProfessionInfo", "GetProfessionInfoBySkillLineID", "GetRecipeInfo", "GetRecipeSchematic", "OpenRecipe" }) do
    print("  " .. fn .. ":", (TS and TS[fn]) and "yes" or "NO")
  end
  print("Enum.TradeskillRelativeDifficulty:", (Enum and Enum.TradeskillRelativeDifficulty) and "yes" or "NO")
  for _, n in ipairs(LS.WINDOWS) do
    local fr = _G[n]
    print("  frame " .. n .. ":", fr and "exists" or "no", fr and fr.IsShown and (fr:IsShown() and "shown" or "hidden") or "")
  end
  local pf = _G.ProfessionsFrame
  if pf then
    pcall(function()
      for k, v in pairs(pf) do
        if type(k) == "string" and type(v) == "table" and v.IsShown and k:find("Page") then
          print("  ProfessionsFrame." .. k .. ":", v:IsShown() and "SHOWN" or "hidden")
        end
      end
    end)
  end
  pcall(function()
    local seen = {}
    for k, v in pairs(_G) do
      if type(k) == "string" and type(v) == "table" and k:find("Frame$") and not k:find("^LevelSmith")
         and (k:find("Profession") or k:find("TradeSkill") or k:find("Craft") or k:find("Cooking") or k:find("FirstAid")) then
        local ok, shown = pcall(function() return v.IsShown and v:IsShown() and v.GetParent and v:GetParent() == UIParent end)
        if ok and shown then seen[#seen + 1] = k end
      end
    end
    table.sort(seen)
    print("top-level frames shown that look like profession windows: " .. (#seen > 0 and table.concat(seen, ", ") or "none"))
  end)
  if info then
    print("profession:", info.professionName, "id", info.professionID, "skill", info.skillLevel, "/", info.maxSkillLevel)
  else
    print("No profession info (open your profession window first).")
  end
  -- Can the route's recipes be matched to this window's recipes? (Recipe names are the risky part.)
  if TS and info and LS.ProfKey(info) == LS.prof then
    local map, n, display = LS.RecipeMap()
    if not map then
      print("recipe list: not loaded yet. Wait a second and type /ls debug again.")
    else
      local matched, missing = 0, {}
      for _, s in ipairs(LS.route) do
        local ok
        if s[3] and s[3] > 0 then
          ok = LS.Safe(TS.GetRecipeInfo, s[3]) ~= nil
        elseif s.name then
          ok = map[s.name:lower()] ~= nil
          for _, nm in ipairs(s.tryNames or {}) do ok = ok or map[nm:lower()] ~= nil end
        else
          ok = true
        end
        if ok then matched = matched + 1 else missing[#missing + 1] = s.name or ("spell " .. tostring(s[3])) end
      end
      print("recipes in this window:", n, "| " .. LS.PROFNAME .. " route steps matched:", matched .. "/" .. #LS.route)
      if #missing > 0 then
        print("  not matched (recipe not learned yet, or the name differs): " .. table.concat(missing, "; "))
        local names = {}
        for _, shown in pairs(display or {}) do names[#names + 1] = shown end
        table.sort(names)
        print("  recipes the window lists: " .. table.concat(names, "; "):sub(1, 1200))
      end
    end
  else
    print("Open this profession's window and type /ls debug again to see how many route steps match its recipes.")
  end
  -- Showing a recipe in the profession window: what this window exposes, and what the last click did.
  local okRep, rep = pcall(LS.OpenReport)
  if okRep and type(rep) == "table" then
    for _, line in ipairs(rep) do print(line) end
  else
    print("open recipe: report failed (" .. tostring(rep) .. ")")
  end
  local ri = TS and LS.Safe(TS.GetRecipeInfo, 7418)
  print("recipe 7418:", ri and (tostring(ri.name) .. " diff=" .. tostring(ri.relativeDifficulty) .. " learned=" .. tostring(ri.learned)) or "nil")
  local sc = TS and LS.Safe(TS.GetRecipeSchematic, 7418, false)
  print("schematic 7418:", sc and (#(sc.reagentSlotSchematics or {}) .. " reagent slots") or "nil")
  local skill, live = LS.ReadSkill()
  print("skill:", tostring(skill), live and "(live)" or "(saved)")
end

-- Lists in chat ---------------------------------------------------------------------------------------------------
function LS.PrintShop()
  if LS.NoRecipes() then return end
  local list, skill, totals = LS.ShopList()
  LS.Say("shopping list, skill " .. floor(skill) .. " to " .. (totals.untilSkill or LS.TOTAL) .. ", minus what you own:")
  if #list == 0 then print("  Nothing to buy.") return end
  for _, e in ipairs(list) do
    local line = string.format("  %s x %s", T.Commas(e.missing), e.name)
    if e.cost then line = line .. "  (" .. T.Money(e.cost) .. ")" end
    print(line)
  end
  if totals.priced > 0 then print("  Total: " .. T.Money(totals.cost) .. (totals.unpriced > 0 and (" for the " .. totals.priced .. " priced items") or "")) end
end

function LS.PrintOptions()
  if LS.NoRecipes() then return end
  local st = LS.state
  local adv = LS.Advice and LS.Advice(true, st and st.skill, st and st.step and st.step.guideSpell)
  if not adv then LS.Say("open your " .. tostring(LS.PROFNAME) .. " window first.") return end
  local b = adv.next.best
  LS.Say("what next for " .. tostring(LS.PROFNAME) .. ":")
  if b then print("  Do this next: " .. b.o.name .. ". " .. b.why) else print("  No sure point right now: follow the guide's recipe.") end
  for _, c in ipairs(adv.next.others) do
    local o = c.o
    local m = o.net and (o.net <= 0 and (", earns " .. T.Money(-o.net)) or (", costs " .. T.Money(o.net))) or (o.value and (", sells " .. T.Money(o.value)) or "")
    print("  Also: " .. o.name .. " (" .. c.tag .. m .. ")")
  end
  for _, s in ipairs(adv.sell) do print("  Sell: " .. s.name .. " x" .. s.have .. (s.value and (" (" .. T.Money(s.value) .. ")") or "")) end
  if LS.SpecName then print("  Upgrades are judged for your " .. LS.SpecName() .. " (/ls spec to change).") end
  for _, u in ipairs(adv.gear or {}) do print("  Upgrade: " .. u.name .. ": " .. u.text) end
  for _, u in ipairs(adv.classItems or {}) do print("  For your spec: " .. u.name .. ": " .. u.text .. (u.ask and (" (ask " .. (u.maker or "a crafter") .. ")") or "")) end
  for _, e in ipairs(adv.enchants or {}) do print("  Enchant: " .. e.name .. ": " .. e.text .. (e.ask and " (ask an enchanter)" or "")) end
  for _, w in ipairs(adv.writs or {}) do print("  Writ: " .. w.item .. (w.rid and ((w.can or 0) > 0 and " (you can make it now)" or " (you know it)") or "")) end
  if adv.favor then print("  Merchant's Favor: " .. adv.favor .. ". Recipes at " .. LS.FavorCamp().name .. ".") end
end

function LS.PrintPlan()
  LS.Say("profession planner, cheapest first (rest of each route, minus what you own):")
  for i, p in ipairs(LS.Plan()) do
    if p.done then print(string.format("  %s: finished", p.name))
    else
      print(string.format("  %d. %s (%s): %s%s", i, p.name, p.known and ("skill " .. floor(p.skill)) or "not learned",
        p.priced > 0 and ((p.unpriced > 0 and "at least " or "") .. T.Money(p.cost)) or "no prices yet",
        p.unpriced > 0 and (", " .. p.unpriced .. " unpriced") or ""))
    end
  end
end

SLASH_LEVELSMITH1, SLASH_LEVELSMITH2, SLASH_LEVELSMITH3 = "/ls", "/levelsmith", "/lsmith"
SlashCmdList.LEVELSMITH = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  local word, arg = msg:match("^(%S*)%s*(.-)$")
  if word == "" then word = "picker" end
  if (word == "show" or word == "hide") and Cmd.toggle then
    local db = LS.DB()
    if (word == "show") == (not db.hidden) then LS.Refresh() return end
    word = "toggle"
  end
  local fn = Cmd[word]
  if type(fn) == "function" then
    local ok, err = pcall(fn, arg)
    if not ok then say("that command hit a snag (" .. tostring(err):match("^[^\n]*") .. "). Type /ls debug.") LS.lastError = tostring(err) end
  else
    Cmd.help()
  end
end

-- Key bindings (Bindings.xml): Options > Keybindings > AddOns > LevelSmith. A binding is a key press, so crafting from it is allowed.
BINDING_HEADER_LEVELSMITH = "LevelSmith"
BINDING_NAME_LEVELSMITH_CRAFT = "Craft the craft-now recipe"
BINDING_NAME_LEVELSMITH_OPEN = "Show the craft-now recipe in the window"
BINDING_NAME_LEVELSMITH_GO = "Go to the next trainer / stop"
BINDING_NAME_LEVELSMITH_TOGGLE = "Show or hide the panel"
BINDING_NAME_LEVELSMITH_SHOP = "Shopping list"
function LevelSmith_Binding(what)
  if what == "craft" then LS.CraftCurrent()
  elseif what == "open" then LS.OpenCurrent()
  elseif what == "go" then if LS.navTarget then LS.NavStop() else LS.GoTrainer() end
  elseif what == "toggle" then (Cmd.toggle or Cmd.picker)()
  elseif what == "shop" then Cmd.shop("") end
end
