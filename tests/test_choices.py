"""RouteChoices.lua: the cheaper recipes the desktop craft card names. Start with: python -m unittest discover -s tests"""
import json
import math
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
                    self.assertEqual(r.get("makes"), [c.out, c.makes or 1] if c.out else None)
                    self.assertLess(c["from"], c.to)
                    self.assertLessEqual(c.to, c.grey)
                    self.assertEqual(c.price is None, c.npc is None)
                    self.assertEqual(sum(map(bool, (c.trainer, c.npc, c.plan))) - bool(c.npc and c.plan), 1)

    def test_enchanting_route_matches_the_game(self):
        recipes = json.loads(lsdata.SNAPSHOT.read_text(encoding="utf-8"))["recipes"]
        for s in self.ls.PROFS.enchanting.route.values():
            r = recipes[str(s[3])]
            with self.subTest(s.name or r["name"]):
                self.assertIn(s.name, (None, r["name"]))
                self.assertEqual({int(i): n for i, n in r["m"].items()}, lsdata.reagents(lsdata.plain(s.m)))
                self.assertEqual(bool(s.enchant), "makes" not in r) if s[1] >= 21 else None
                n = sum(1 if k < r["yellow"] else (r["grey"] - r["yellow"]) / (r["grey"] - k) for k in range(s[1], s[2]))
                self.assertLessEqual(abs(s[4] - (n if n == s[2] - s[1] else math.ceil(n * 1.05))), 2)
                if "makes" in r:
                    self.assertEqual(lsdata.plain(self.ls.OUTPUT[s[3]]), r["makes"]) if self.ls.OUTPUT[s[3]] else None

    def test_mace_replaces_the_boots_and_the_belt(self):
        recipes = json.loads(lsdata.SNAPSHOT.read_text(encoding="utf-8"))["recipes"]
        route = list(self.ls.PROFS.blacksmithing.route.values())
        self.assertEqual([s[1] for s in route[1:]], [s[2] for s in route[:-1]])               # no gap where the belt was
        s = next(s for s in route if s[1] == 235)
        r = recipes[str(s[3])]
        self.assertEqual((s.name, s[2]), (r["name"], 245))
        self.assertEqual({int(i): n for i, n in r["m"].items()}, lsdata.reagents(lsdata.plain(s.m)))
        self.assertEqual(lsdata.plain(self.ls.OUTPUT[s[3]]), r["makes"])
        self.assertEqual(s.also[1].crafts, s[4])
        n = sum((r["grey"] - r["yellow"]) / (r["grey"] - k) for k in range(235, 245))
        self.assertEqual(s[4], math.ceil(n * 1.05))
        self.assertEqual(self.at("blacksmithing", 235).step.name, "Big Black Mace")

    def test_enchants_are_compared_though_they_leave_nothing(self):
        DREAM, ILLUSION = 11176, 16204
        self.g.AH[DREAM], self.g.AH[ILLUSION], self.g.AH[4625], self.g.AH[20755] = 3000, 1000, 100, 20000
        step = self.at("enchanting", 275).step
        self.assertEqual((step.name, step.cheaperName), ("Enchant Bracer - Greater Stamina", "Wizard Oil"))
        self.g.AH[ILLUSION] = 6000
        self.assertIsNone(self.at("enchanting", 275).step.cheaper)
        self.g.SELL[11287] = 110
        self.g.AH[10938], self.g.AH[10940] = 1000, 100                    # Lesser Magic Essence dear, Strange Dust cheap
        step = self.at("enchanting", 30).step
        self.assertEqual((step.name, step.cheaperName), ("Lesser Magic Wand", "Enchant Chest - Inferior Stamina"))
        self.assertIn("Your trainer teaches it.", step.cheaper)

    def test_counts_what_vendors_pay(self):
        c = self.ls.CheaperRecipes
        self.at("blacksmithing", 245)
        row = c(245)[1]
        self.assertEqual((row.name, row.to, row.recipe), ("Dazzling Mithril Rapier", 260, 5000))
        self.assertEqual(row.cost, row.crafts * (14 * 6000 + 2 * 1000 * 3 + 2 * 1000 - 14671) + 5000)
        self.ls.sells = self.lua.table()                                  # a vendor's price never changes in the game, so it's kept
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
        self.ls.sells = self.lua.table()                                  # a vendor's price never changes in the game, so it's kept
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
