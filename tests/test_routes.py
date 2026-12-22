"""Route logic, run against the addon's real Lua files. Start with: python -m unittest discover -s tests"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import lsdata  # noqa: E402

# The parts of the game's API the route logic reads, driven by the BAGS / AH / LEVEL / FACTION globals.
GAME = """
BAGS, AH, LEVEL, FACTION = {}, {}, 60, "Alliance"
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return AH[id] end } } }
function UnitLevel() return LEVEL end
function UnitFactionGroup() return FACTION end
function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end
"""


class RouteTest(unittest.TestCase):
    def setUp(self):
        self.lua, self.ls = lsdata.load(lsdata.ROUTE_FILES + ["Data.lua", "State.lua", "Gather.lua"], GAME)
        self.ls.T = self.lua.eval("{ Money = function(c) return tostring(c) end }")
        self.g = self.lua.globals()

    def at(self, prof, skill, cap=300):
        self.ls.SetProfession(prof)
        db = self.ls.PDB()
        db.skill, db.maxSkill = skill, cap
        self.ls.activeLoaded = True
        return self.ls.GetState()

    def shop(self, prof, skill, up_to=None):
        self.ls.SetProfession(prof)
        rows, _, totals = self.ls.ShopList(prof, skill, up_to)
        return {r.id: r.missing for r in rows.values()}, totals


class Routes(RouteTest):
    def test_all_eight_professions_cover_1_to_300_without_gaps(self):
        self.assertEqual(len(list(self.ls.PROFS.keys())), 8)
        for prof, p in self.ls.PROFS.items():
            at = 1
            for step in p.route.values():
                self.assertEqual(step[1], at, f"{prof}: gap or overlap at {at}")
                self.assertGreater(step[2], step[1], prof)
                self.assertGreater(step[4], 0, prof)
                at = step[2]
            self.assertEqual(at, 300, prof)

    def test_every_recipe_has_a_spell_id_and_materials(self):
        for r in lsdata.route_recipes(self.ls):
            self.assertTrue(r["spell"], f"{r['where']} {r['name']}: no recipe ID in Data.lua")
            self.assertTrue(r["m"], f"{r['where']}: no materials")

    def test_priced_alternatives_belong_to_a_step(self):
        for prof, alts in self.ls.ALTS.items():
            spans = {f"{s[1]}-{s[2]}" for s in self.ls.PROFS[prof].route.values()}
            for span in alts.keys():
                self.assertIn(span, spans, prof)

    def test_crafted_intermediates_are_used_later(self):
        for prof, p in self.ls.PROFS.items():
            used = set()
            for r in lsdata.route_recipes(self.ls):
                if r["prof"] == prof:
                    used |= set(r["m"])
            for step in p.route.values():
                if step.makes:
                    self.assertIn(step.makes, used, f"{prof} {step[1]}-{step[2]}")


class CraftCard(RouteTest):
    def test_step_changes_exactly_at_its_boundary(self):
        self.assertEqual(self.at("alchemy", 55).step.name, "Elixir of Minor Defense")
        self.assertEqual(self.at("alchemy", 56).step.name, "Minor Mana Potion")

    def test_every_skill_level_has_a_step(self):
        for prof in self.ls.PROFS.keys():
            for skill in range(1, 300):
                step = self.at(prof, skill).step
                self.assertTrue(step["from"] <= skill < step.to, f"{prof} {skill}")
                self.assertGreaterEqual(step.craftsLeft, 1)

    def test_300_is_complete(self):
        self.assertTrue(self.at("cooking", 300).complete)

    def test_crafts_left_shrink_with_skill(self):
        self.assertEqual(self.at("alchemy", 90).step.craftsLeft, 30)
        self.assertEqual(self.at("alchemy", 105).step.craftsLeft, 15)

    def test_materials_subtract_bags(self):
        self.g.BAGS[785] = 12
        mats = {m.id: m.missing for m in self.at("alchemy", 90).step.mats.values()}
        self.assertEqual(mats, {785: 18, 2450: 60, 3371: 30})

    def test_superior_mana_potion_uses_one_of_each_herb(self):
        alt = self.ls.ALTS.alchemy["265-300"]
        self.assertEqual(lsdata.reagents(lsdata.plain(alt.m)), {8838: 1, 8839: 1, 8925: 1})

    def test_cheaper_alternative_is_offered_only_when_it_is(self):
        for item, price in {13423: 5000, 8838: 1000, 8839: 1000}.items():
            self.g.AH[item] = price
        self.assertEqual(self.at("alchemy", 265).step.cheaperName, "Superior Mana Potion")
        self.g.AH[13423] = 10
        self.assertIsNone(self.at("alchemy", 265).step.cheaper)


class Training(RouteTest):
    def test_ready_soon_and_too_low_level(self):
        self.assertEqual(self.at("alchemy", 60, 75).training.status, "ready")
        self.assertEqual(self.at("alchemy", 40, 75).training.status, "soon")
        self.g.LEVEL = 5
        self.assertEqual(self.at("alchemy", 60, 75).training.status, "level")

    def test_nothing_to_train_once_trained(self):
        self.assertIsNone(self.at("alchemy", 60, 150).training)

    def test_trainers_match_faction(self):
        for faction in ("Alliance", "Horde"):
            self.g.FACTION = faction
            for prof in self.ls.PROFS.keys():
                self.ls.SetProfession(prof)
                for rank in ("Journeyman", "Expert", "Artisan"):
                    found = list(self.ls.TrainersFor(rank).values())
                    self.assertTrue(found, f"{prof} {rank}: no {faction} trainer")
                    self.assertTrue(all(t.side in ("both", faction.lower()) for t in found))


class Shopping(RouteTest):
    def test_crafted_intermediate_is_not_bought(self):
        need, _ = self.shop("alchemy", 130, 166)
        self.assertNotIn(6371, need)            # Fire Oil: the 20 crafts make 40, the elixirs use 32
        self.assertEqual(need[6359], 40)

    def test_shortfall_of_bolts_becomes_cloth(self):
        need, _ = self.shop("tailoring", 1)
        self.assertNotIn(14048, need)
        self.assertEqual(need[14047] % 5, 0)

    def test_costs_add_up_and_unpriced_items_are_counted(self):
        self.g.AH[785] = 100
        need, totals = self.shop("alchemy", 119, 120)
        self.assertEqual(set(need), {785, 2450, 3371})
        self.assertEqual((totals.cost, totals.priced, totals.unpriced), (104, 2, 1))   # Empty Vial: vendor, 4 copper

    def test_scope_stops_at_the_next_bracket(self):
        self.assertEqual([self.ls.NextBracket(s) for s in (1, 74, 75, 150, 225)], [75, 75, 150, 225, 300])


if __name__ == "__main__":
    unittest.main()
