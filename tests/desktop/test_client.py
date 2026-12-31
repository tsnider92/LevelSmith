"""Desktop against what the real client has and hasn't (build 1.60.1.71619): how often it asks the game about recipes, gear and talents
through the functions that exist, and the fixes desktop has that the files shared with DS LevelSmith don't."""
import hashlib
import unittest

from desktop import ROOT, Desktop

TAILORING, SILK = 197, 4306

# Desktop's own versions, and the shared file each was last brought in line with. When a test here fails because a shared file changed:
# carry the change over to desktop's version where it belongs there too, then put the new sum here.
OWN = {
    "State.lua": ("StateDesktop.lua", "775b654aad065ae863cc1d770753543320350fe2a5bd8ec6e04b671422769bb1"),
    "Advisor.lua": ("AdvisorDesktop.lua", "bd706fbbf2fb0dddda3a02fb04f9733abcb6df8385959d8cfdb363574267b996"),
}

COUNT = """
CALLS = {}
for _, k in ipairs({ "GetRecipeInfo", "GetRecipeSchematic", "GetAllRecipeIDs" }) do
  local real = C_TradeSkillUI[k]
  C_TradeSkillUI[k] = function(...) CALLS[k] = (CALLS[k] or 0) + 1 return real(...) end
end
"""

TALENTS = """
SPENT = { 3, 20, 5 }
C_SpecializationInfo = { GetActiveSpecGroup = function() return 1 end, GetCombatConfigIDForSpecGroup = function(g) return g == 1 and 77 or nil end }
C_Traits = {
  GetConfigInfo = function(c) return c == 77 and { ID = 77, treeIDs = { 900 } } or nil end,
  GetGroupDisplayInfoByTreeID = function(t)
    return t == 900 and { { groupID = 12, orderIndex = 2, displayName = "B" }, { groupID = 11, orderIndex = 1, displayName = "A" },
                          { groupID = 13, orderIndex = 3, displayName = "C" } } or {}
  end,
  GetGroupCurrencyInfo = function(c, ids)
    local out = {}
    for i, id in ipairs(ids) do out[i] = { traitNodeGroupID = id, currencyInfos = { { spent = SPENT[id - 10] } } } end
    return out
  end,
}
"""


class SharedFiles(unittest.TestCase):
    def test_desktops_versions_follow_the_shared_ones(self):
        toc = (ROOT / "LevelSmith.toc").read_text(encoding="utf-8").splitlines()
        shared = (ROOT / "DSForever" / "LevelSmith.toc").read_text(encoding="utf-8").splitlines()
        for name, (own, want) in OWN.items():
            got = hashlib.sha256((ROOT / name).read_bytes()).hexdigest()
            self.assertEqual(got, want, "%s changed. Carry the change over to %s if it belongs there, then put the new sum in this test." % (name, own))
            self.assertIn(own, toc)
            self.assertNotIn(name, toc)
            self.assertIn(name, shared)
            self.assertNotIn(own, shared)


class Client(unittest.TestCase):
    def start(self, skill=60, cap=75, extra="", **me):
        d = Desktop(**me)
        d.lua.execute(COUNT + extra)
        d.learn(TAILORING, skill, cap)
        d.know("tailoring", skill)
        d.open(TAILORING)
        d.wait(3)
        return d

    def no_errors(self, d):
        self.assertIsNone(d.LS.lastError)
        self.assertEqual(list(d.errors), [])

    def calls(self, d, fn):
        d.lua.execute("CALLS = {}")
        fn()
        return dict(d.g.CALLS.items())

    def test_the_list_is_read_once_a_refresh(self):
        d = self.start()
        recipes = len(list(d.g.C_TradeSkillUI.GetAllRecipeIDs().values()))
        self.assertGreater(recipes, 50)
        d.wait(6)
        n = self.calls(d, d.LS.Refresh)
        self.assertLessEqual(n.get("GetRecipeInfo", 0), recipes + 5)
        self.assertEqual(n.get("GetRecipeSchematic", 0), 0)
        self.no_errors(d)

    def test_news_from_the_game_is_seen_at_once(self):
        d = self.start()
        ts, rid = d.LS.TS, list(d.g.C_TradeSkillUI.GetAllRecipeIDs().values())[0]
        d.wait(6)
        self.assertGreaterEqual(self.calls(d, lambda: ts.GetRecipeInfo(rid))["GetRecipeInfo"], 1)
        self.assertEqual(self.calls(d, lambda: ts.GetRecipeInfo(rid)), {})
        d.g.FIRE("SKILL_LINES_CHANGED")
        self.assertEqual(self.calls(d, lambda: ts.GetRecipeInfo(rid)).get("GetRecipeInfo"), 1)

    def test_an_empty_list_is_asked_for_again(self):
        d = self.start()
        d.lua.execute("REAL = C_TradeSkillUI.GetAllRecipeIDs; C_TradeSkillUI.GetAllRecipeIDs = function() return {} end")
        d.g.FIRE("TRADE_SKILL_LIST_UPDATE")
        self.assertEqual(len(list(d.LS.TS.GetAllRecipeIDs().values())), 0)
        d.lua.execute("C_TradeSkillUI.GetAllRecipeIDs = REAL")
        self.assertGreater(len(list(d.LS.TS.GetAllRecipeIDs().values())), 0)

    def test_an_extra_you_may_add_is_no_material(self):
        d = self.start()
        d.lua.execute("""C_TradeSkillUI.GetRecipeSchematic = function() return { reagentSlotSchematics = {
          { required = true, reagentType = 1, quantityRequired = 3, reagents = { { itemID = 2589 } } },
          { required = false, reagentType = 0, quantityRequired = 1, reagents = { { itemID = 4306 } } } } } end""")
        slots = list(d.LS.TS.GetRecipeSchematic(999999, False).reagentSlotSchematics.values())
        self.assertEqual([(s.reagents[1].itemID, s.quantityRequired) for s in slots], [(2589, 3)])

    def test_gear_you_can_craft_is_found(self):
        d = self.start(extra="""
          local info = C_Item.GetItemInfo
          C_Item.GetItemInfo = function(x)
            local n, l = info(x)
            if n then return n, l, 2, 20, 5, "Armor", "Cloth", 1, "INVTYPE_CHEST", 134400, 10, 4, 1, 2 end
          end
          C_Item.GetItemInfoInstant = function(x) if info(x) then return x, "", "", "INVTYPE_CHEST", 134400, 4, 1 end end
          C_Item.GetItemStats = function() return { ITEM_MOD_INTELLECT_SHORT = 9 } end
        """, level=20)
        self.assertEqual(d.g.GetItemInfo, None)
        gear = list(d.LS.GearUpgrades(3).values())
        self.assertTrue(gear)
        self.assertIn("chest", d.LS.GearUpgrades(3)[1].text)
        self.no_errors(d)

    def test_the_talents_say_your_spec(self):
        d = self.start(extra=TALENTS)
        d.g.FIRE("TRAIT_CONFIG_UPDATED", 77)
        i, _, how = d.LS.Spec()
        self.assertEqual((i, how), (2, "talents"))
        d.lua.execute("SPENT = { 0, 0, 9 }")
        d.g.FIRE("TRAIT_CONFIG_UPDATED", 77)
        self.assertEqual(d.LS.Spec()[0], 3)
        d.lua.execute("SPENT = { 0, 0, 0 }")
        d.g.FIRE("TRAIT_CONFIG_UPDATED", 77)
        self.assertEqual(d.LS.Spec()[2], "default")

    def test_the_other_recipe_is_never_the_grey_one(self):
        d = self.start()
        best = d.LS.LiveAlternative(None)
        self.assertIsNotNone(best)
        other = d.LS.LiveAlternative(best.id)
        self.assertNotEqual(other and other.id, best.id)

    def test_no_recipes_offered_in_chat_at_a_cap(self):
        d = self.start(skill=75, cap=75, level=20)
        before = len(d.g.CHAT)
        d.type("/ls advice chat")
        said = " ".join(d.g.CHAT[i] for i in range(before + 1, len(d.g.CHAT) + 1))
        self.assertIn("Train Journeyman first. No recipe gives points at 75 until you do.", said)
        self.assertNotIn("Do this next", said)

    def test_the_shopping_list_stays_quiet_on_a_gathering_route(self):
        d = self.start()
        d.type("/ls shop")
        d.g.SKILL(182, 20, 75)
        d.LS.SetProfession("herbalism")
        d.LS.ShopUpdate()
        for i in range(1, 5):
            self.assertIsNotNone(d.LS.ShopRange(i, "herbalism"))
        self.no_errors(d)

    def test_no_place_unknown_to_the_guide_is_named(self):
        d = self.start()
        d.lua.execute("""WHERE = function(LS) LS.FarmPlan = function() return { { ok = true, name = "Silk", missing = 3, label = "spiders", where = "" } } end
          LS.FarmTrips = nil end""")
        d.g.WHERE(d.LS)
        d.LS.Refresh()
        farm = d.LS.state.step.farm
        if farm:
            self.assertNotIn(" in .", farm)
        self.no_errors(d)

    def test_a_continents_map_is_read_over_several_frames(self):
        d = self.start()
        d.lua.execute("debugprofilestop = function() return os.clock() * 1000 end")
        d.LS.WalkForget()
        d.lua.execute("""FRAMES = function(LS) local h, n, fin = LS.WorldHere(), 0, false
          LS.WalkRun(function() return LS.PlanWay(h, { h[1], h[2] + 3000, h[3] }) end, function() fin = true end)
          while not fin and n < 3000 do ADVANCE(1 / 60); n = n + 1 end
          return n, fin end""")
        n, fin = d.g.FRAMES(d.LS)
        self.assertTrue(fin)
        self.assertGreater(n, 3)


if __name__ == "__main__":
    unittest.main()
