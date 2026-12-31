"""The Route page (RoutePage.lua): steps, costs, training stops and how far the gold goes, in the stand-in for the game."""
import unittest

from desktop import Desktop
from test_desktop import LINES

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.45.0" }'
PAGE = "LevelSmithRouteFrame"




class Route(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, prof, skill, cap, price=100, **me):
        items = [int(i) for i in Desktop(saved=SAVED).g.ITEMS.keys()] if price else []
        d = self.d = Desktop(saved=SAVED, prices={i: price for i in items} or None, **{"level": 60, **me})
        d.know(prof, skill)
        d.learn(LINES[prof], skill, cap)
        d.open(LINES[prof])
        return d

    def steps(self, to):
        R = self.d.LS.RouteTo(to)
        return R, list(R.steps.values())

    def test_same_cost_as_the_shopping_list(self):
        for prof in LINES:
            with self.subTest(prof=prof):
                d = self.at(prof, 30, 75)
                for to in (75, 150, 225, 300):
                    R, steps = self.steps(to)
                    crafts = [s for s in steps if not s.train]
                    shop = d.LS.ShopList(d.LS.prof, 30, to)[2]
                    self.assertAlmostEqual(sum(s.cost for s in crafts), shop.cost, delta=max(1, shop.cost * .05))
                    self.assertEqual(R.cost, crafts[-1].total)
                    self.assertEqual(crafts[0]["from"], 30)
                    self.assertEqual(crafts[-1].to, to)
                    for a, b in zip(crafts, crafts[1:]):
                        self.assertEqual(a.to, b["from"])
                    self.assertEqual([s.train for s in steps if s.train], ["Journeyman", "Expert", "Artisan"][:(to - 1) // 75])
                self.assertEqual(d.errors, [])

    def test_training_comes_before_the_step_that_needs_it(self):
        self.at("blacksmithing", 120, 150)
        _, steps = self.steps(300)
        i = next(i for i, s in enumerate(steps) if s.train == "Expert")
        self.assertGreater(steps[i + 1].to, 150)
        self.assertLessEqual(steps[i - 1].to, 150)

    def test_gold(self):
        d = self.at("alchemy", 40, 75, money=0)
        R, steps = self.steps(75)
        self.assertEqual(R.reach, 40)
        d.g.ME.money = steps[0].cost
        self.assertEqual(self.steps(75)[0].reach, steps[0].to)
        d.g.ME.money = R.cost
        self.assertEqual(self.steps(75)[0].reach, 75)
        d.g.ME.money = R.cost - 1
        self.assertLess(self.steps(75)[0].reach, 75)

    def test_bags_make_it_cheaper(self):
        d = self.at("alchemy", 40, 75)
        before = self.steps(75)[0].cost
        for m in self.steps(75)[1][0].mats.values():
            d.g.ME.bags[m.id] = m.need
        R, steps = self.steps(75)
        self.assertEqual(steps[0].cost, 0)
        self.assertLess(R.cost, before)

    def test_page(self):
        d = self.at("alchemy", 40, 75, money=5000)
        b = d.LS.ui.route.all
        b._.scripts.OnClick(b)
        d.wait(1)
        text = d.see(PAGE)
        self.assertIn("40-56\n16x Elixir of Minor Defense", text)
        self.assertIn("Your gold reaches", text)
        d.tap("To 300")
        self.assertIn("by 75\nTrain\nJourneyman Alchemy", d.see(PAGE))
        for r in d.LS.routeFrame.rows.values():
            if r.IsShown(r):
                r._.scripts.OnEnter(r)
                r._.scripts.OnLeave(r)
        x, y, w, h = d.rect(PAGE)
        self.assertTrue(x >= 0 and x + w <= 1366 and y >= 0 and y + h <= 769)
        d.tap("Compare professions")
        self.assertIsNone(d.see(PAGE))
        self.assertIn("What each profession costs", d.see("LevelSmithPlannerFrame"))

    def test_without_prices(self):
        d = self.at("tailoring", 30, 75, price=None)
        d.type("/ls route")
        self.assertIn("Install Auctionator", d.see(PAGE))

    def test_old_prices(self):
        d = self.at("alchemy", 40, 75)
        d.lua.execute("Auctionator.API.v1.GetAuctionAgeByItemID = function() return 3 end")
        d.type("/ls route")
        self.assertIn("Some prices are 3 days old", d.see(PAGE))

    def test_past_and_finished(self):
        d = self.at("alchemy", 300, 300)
        d.type("/ls route")
        d.tap("To 75")
        self.assertIn("past this range", d.see(PAGE))

    def test_gathering_has_none(self):
        d = self.d = Desktop(saved=SAVED, level=20)
        d.learn(186, 40, 75)
        d.LS.Choose("mining")
        d.type("/ls route")
        self.assertIsNone(d.see(PAGE))
        self.assertNotIn("›", d.see("LevelSmithFrame"))


if __name__ == "__main__":
    unittest.main()
