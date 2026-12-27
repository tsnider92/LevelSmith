"""Trainer.lua: trainer recipes in the route, vendor recipes only when needed, known or chosen."""
import json
import math
import pathlib
import unittest

from test_desktop import Desktop

DATA = json.loads((pathlib.Path(__file__).parents[2] / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]


class Trainer(unittest.TestCase):
    def setUp(self):
        self.d = Desktop(level=60, side="Alliance", map=1453, x=0.6, y=0.6)

    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def steps(self, prof):
        return [(s[1], s[2], s.name) for s in self.d.LS.PROFS[prof].route.values()]

    def test_no_gaps(self):
        for prof in ("cooking", "alchemy", "enchanting"):
            for far in (None, True):
                self.d.LS.DB().vendorRecipes = far
                self.d.LS.TrainerFirst(prof)
                steps = self.steps(prof)
                self.assertEqual((steps[0][0], steps[-1][1]), (1, 300))
                for a, b in zip(steps, steps[1:]):
                    self.assertEqual(a[1], b[0], (prof, far, a, b))

    def test_against_the_game(self):
        for prof, swaps in self.d.LS.TRAINERSWAPS.items():
            for swap in swaps.values():
                self.assertTrue(len(swap.old), (prof, swap[1]))
                for s in swap.new.values():
                    r = DATA[str(s[3])]
                    self.assertEqual((r["name"], r["prof"]), (s.name, prof))
                    self.assertEqual(r["m"], {str(m[1]): m[2] for m in s.m.values()}, s.name)
                    self.assertGreater(r["grey"], s[2] - 1, s.name)
                    if r.get("makes"):
                        self.assertEqual(list(self.d.LS.OUTPUT[s[3]].values()), r["makes"], s.name)
                    n = sum(1 if k < r["yellow"] else (r["grey"] - r["yellow"]) / (r["grey"] - k) for k in range(s[1], s[2]))
                    self.assertLessEqual(abs(s[4] - math.ceil(n * 1.05)), 1, (s.name, s[1], n))

    def test_choice(self):
        d = self.d
        d.learn(185, 180, 225)
        d.open(185)
        d.wait(1)
        self.assertIn((175, 200, "Goblin Deviled Clams"), self.steps("cooking"))
        d.LS.DB().vendorRecipes = True
        d.LS.Refresh()
        self.assertIn((175, 225, "Roast Raptor"), self.steps("cooking"))
        d.LS.DB().vendorRecipes = None
        d.LS.Refresh()
        self.assertIn((200, 225, "Spider Sausage"), self.steps("cooking"))

    def test_known_vendor_recipe_stays(self):
        d = self.d
        pd = d.LS.PDB("cooking")
        pd.known, pd.looked = d.lua.eval('{ ["roast raptor"] = true }'), True
        d.LS.TrainerFirst("cooking")
        self.assertIn((175, 225, "Roast Raptor"), self.steps("cooking"))
        self.assertIn((1, 50, "Roasted Boar Meat"), self.steps("cooking"))


if __name__ == "__main__":
    unittest.main()
