"""RouteChoices.lua: the cheaper recipes the desktop craft card names. Start with: python -m unittest discover -s tests"""
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import lsdata  # noqa: E402
from test_routes import GAME, RouteTest  # noqa: E402

# what vendors pay (SELL) and which recipes the player knows (KNOWN), beside test_routes' bags and prices
SELLING = GAME + """
SELL, KNOWN = {}, {}
function GetItemInfo(id) return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, SELL[id] end
C_TradeSkillUI = { GetRecipeInfo = function(id) return { recipeID = id, learned = KNOWN[id] == true } end }
"""
THORIUM, MITHRIL, STAR_RUBY = 12359, 3860, 7910
RAPIER, RAPIER_PLAN, RAPIER_MADE = 10005, 7993, 7944


class Choices(RouteTest):
    def setUp(self):
        self.lua, self.ls = lsdata.load(lsdata.LOGIC_FILES, SELLING)
        self.ls.T = self.lua.eval("{ Money = function(c) return tostring(c) end }")
        self.g = self.lua.globals()
        self.crafts = lsdata.crafting(self.ls)
        for item, price in {THORIUM: 10000, MITHRIL: 6000, STAR_RUBY: 20000, 1206: 1000, 1705: 1000, 4338: 1000, 7909: 1000, 7966: 1000,
                            RAPIER_PLAN: 5000}.items():
            self.g.AH[item] = price
        self.g.SELL[self.made("blacksmithing", "imperial plate bracers")] = 9000
        self.g.SELL[RAPIER_MADE] = 14671

    def made(self, prof, name):
        return self.ls.OUTPUT[self.ls.RECIPEID[prof][name]][1]

    def test_data_matches_the_game(self):
        recipes = json.loads(lsdata.SNAPSHOT.read_text(encoding="utf-8"))["recipes"]
        for prof, choices in self.ls.CHOICES.items():
            for c in choices.values():
                r = recipes[str(c.spell)]
                with self.subTest(c.name):
                    self.assertEqual((r["prof"], r["name"], r["yellow"], r["grey"]), (prof, c.name, c.yellow, c.grey))
                    self.assertEqual({int(i): n for i, n in r["m"].items()}, lsdata.reagents(lsdata.plain(c.m)))
                    self.assertEqual(r["makes"], [c.out, c.makes or 1])
                    self.assertLess(c["from"], c.to)
                    self.assertLessEqual(c.to, c.grey)
                    self.assertEqual(c.price is None, c.npc is None)

    def test_counts_what_vendors_pay(self):
        c = self.ls.CheaperRecipes
        self.at("blacksmithing", 245)
        row = c(245)[1]
        self.assertEqual((row.name, row.to, row.recipe), ("Dazzling Mithril Rapier", 260, 5000))
        self.assertEqual(row.cost, row.crafts * (14 * 6000 + 2 * 1000 * 3 + 2 * 1000 - 14671) + 5000)
        self.g.SELL[RAPIER_MADE] = 1                                      # the same materials, but worthless to a vendor
        self.assertGreater(c(245)[1].cost, row.cost)

    def test_card_names_it_only_while_it_is_cheaper(self):
        step = self.at("blacksmithing", 245).step
        self.assertEqual((step.name, step.cheaperName, step.cheaperKnown), ("Imperial Plate Bracers", "Dazzling Mithril Rapier", False))
        self.assertIn("Buy its recipe on the auction house.", step.cheaper)
        self.g.KNOWN[RAPIER] = True
        self.assertIn("You know it", self.at("blacksmithing", 245).step.cheaper)
        self.g.AH[MITHRIL] = 60000
        self.assertIsNone(self.at("blacksmithing", 245).step.cheaper)

    def test_a_dear_or_missing_recipe_counts(self):
        self.g.AH[RAPIER_PLAN] = 100000000
        self.assertIsNone(self.at("blacksmithing", 245).step.cheaper)
        self.g.AH[RAPIER_PLAN] = None
        self.assertIsNone(self.at("blacksmithing", 245).step.cheaper)

    def test_materials_in_the_bags_count(self):
        self.g.BAGS[THORIUM], self.g.BAGS[STAR_RUBY] = 1000, 100    # enough for the guide's bracers
        self.assertIsNone(self.at("blacksmithing", 245).step.cheaper)

    def test_silent_when_the_guide_costs_nothing(self):
        for item in (THORIUM, STAR_RUBY, MITHRIL, 1206, 1705, 4338, 7909, 7966):       # enough for both
            self.g.BAGS[item] = 1000
        self.assertIsNone(self.at("blacksmithing", 245).step.cheaper)

    def test_one_side_only(self):
        for item in (4234, 4461, 4236, 2321):
            self.g.AH[item] = 100
        self.g.SELL[self.made("leatherworking", "barbaric shoulders")] = 1
        for side, count in (("Horde", 1), ("Alliance", 0)):
            self.g.FACTION = side
            self.at("leatherworking", 150)
            self.assertEqual(len(list(self.ls.CheaperRecipes(150).values())), count, side)

    def test_every_skill_of_every_profession(self):
        for prof in self.crafts:
            for skill in range(1, 300):
                self.at(prof, skill)


del RouteTest                                                       # its own tests run in test_routes.py

if __name__ == "__main__":
    unittest.main()
