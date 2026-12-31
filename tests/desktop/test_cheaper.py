"""Switching to cheaper recipes and back (Cheaper.lua), and what recipes cost, in the stand-in for the game."""
import json
import random
import re
import unittest

from desktop import ROOT, Desktop
from test_desktop import LINES

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.47.0" }'
PAGE = "LevelSmithRouteFrame"


def prices(seed):
    """Every material and recipe has a price; another seed, another auction house."""
    rnd = random.Random(seed)
    data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]
    out = {int(k): int(200 * 30 ** rnd.random()) for r in data.values() for k in r["m"]}
    text = (ROOT / "RouteChoices.lua").read_text(encoding="utf-8")
    out.update({int(i): rnd.randint(500, 9000) for i in re.findall(r"plan = (\d+)", text)})
    out.update({11225: 4000, 16215: 7000, 20754: 9000})
    return out


CHEAP = {**prices(1), 14048: 60, 11176: 60, 7910: 60}         # Wizardweave costs next to nothing


class Cheaper(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, prof, skill, seed=1, p=None, **me):
        d = self.d = Desktop(saved=SAVED, prices=p or prices(seed), level=60, **me)
        d.learn(LINES[prof], skill, 300)
        d.open(LINES[prof])
        d.wait(1)
        return d

    def route(self):
        return [(s[1], s[2], s.name, s[4]) for s in self.d.LS.route.values()]

    def test_in_and_out_again(self):
        found = 0
        for prof in ("blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring"):
            for seed in range(4):
                with self.subTest(prof=prof, seed=seed):
                    d = self.at(prof, 100, seed)
                    before = self.route()
                    R = d.LS.CheaperRoute()
                    if not R:
                        continue
                    found += 1
                    d.LS.UseCheaper(True)
                    after = self.route()
                    self.assertNotEqual(before, after)
                    self.assertEqual((after[0][0], after[-1][1]), (1, 300))
                    for a, b in zip(after, after[1:]):
                        self.assertEqual(a[1], b[0])
                    self.assertTrue(all(s[3] >= 1 for s in after))
                    d.LS.GetState()
                    self.assertEqual(self.route(), after)
                    self.assertGreater(d.LS.SwapWorth(), 0)
                    self.assertEqual(self.route(), after)
                    again = d.LS.CheaperRoute()                # nothing is offered twice
                    for c in (again.list.values() if again else []):
                        self.assertNotIn(c.name, [s[2] for s in after if s[0] <= c.at < s[1]])
                    d.LS.UseCheaper(False)
                    self.assertEqual(self.route(), before)
                    self.assertEqual(d.errors, [])
        self.assertGreater(found, 5)

    def test_training_stays_in(self):
        for prof in ("blacksmithing", "enchanting", "leatherworking", "tailoring", "engineering"):
            d = self.at(prof, 1, 2)
            train = [s.train for s in d.LS.route.values() if s.train]
            if d.LS.CheaperRoute():
                d.LS.UseCheaper(True)
            self.assertEqual([s.train for s in d.LS.route.values() if s.train], train)

    def test_kept_for_the_character(self):
        d = self.at("tailoring", 230, p=CHEAP)
        self.assertTrue(d.LS.CheaperRoute())
        d.LS.UseCheaper(True)
        after = self.route()
        d.LS.SetProfession("cooking")
        d.LS.SetProfession("tailoring")
        d.LS.GetState()
        self.assertEqual(self.route(), after)

    def test_page(self):
        d = self.at("tailoring", 230, p=CHEAP)
        d.LS.OpenPage("route")
        d.wait(1)
        self.assertIn("Other recipes would save about", d.see(PAGE))
        x, y, w, h = d.rect(PAGE)
        self.assertTrue(y >= 0 and y + h <= 769)
        d.tap("Use the cheaper recipes")
        d.wait(2)
        text = d.see(PAGE)
        while "Other recipes would save" in text:              # what they leave may have a cheaper one of its own
            d.tap("Use the cheaper recipes")
            d.wait(2)
            text = d.see(PAGE)
        self.assertIn("Back to the guide's route", text)
        d.tap("Back to the guide's route")
        d.wait(1)
        self.assertIn("Use the cheaper recipes", d.see(PAGE))

    def test_said_once(self):
        d = self.at("tailoring", 230, p=CHEAP)
        d.wait(30)
        said = [t for t in d.g.CHAT.values() if "other recipes would save" in t]
        self.assertEqual(len(said), 1)
        d.LS.CheaperNotice()
        self.assertEqual(len([t for t in d.g.CHAT.values() if "other recipes would save" in t]), 1)

    def test_quiet_chat_keeps_it_quiet(self):
        d = self.at("tailoring", 230, p=CHEAP)
        d.LS.SetQuiet(True)
        d.wait(30)
        self.assertEqual([t for t in d.g.CHAT.values() if "other recipes would save" in t], [])

    def test_recipes_have_a_price(self):
        d = self.at("alchemy", 195)
        costs = {e.name: e.cost for e in d.LS.RouteRecipes(1, 300).values() if e.cost}
        self.assertEqual(costs.get("Elixir of Greater Defense"), 13000)
        for prof in LINES:
            d.LS.SetProfession(prof)
            for s in d.LS.route.values():
                self.assertNotRegex(s.formulaName or "", r"\d+ gold")

    def test_shopping_counts_them(self):
        d = self.at("enchanting", 250)
        d.LS.OpenPage("shop")
        d.wait(1)
        rec = sum(e.cost or 0 for e in d.LS.RouteRecipes(250, 300).values() if not e.known)
        self.assertGreater(rec, 0)
        mats = d.LS.ShopList(None, None, 300)[2].cost
        self.assertIn(d.g.PLAIN(d.LS.T.Money(mats + rec)), d.see("LevelSmithShopFrame"))
        self.assertIn("The recipes to buy are included.", d.see("LevelSmithShopFrame"))


if __name__ == "__main__":
    unittest.main()
