"""The Earn gold page (Earn.lua, Wares.lua), in the stand-in for the game."""
import json
import re
import unittest

from desktop import ROOT, Desktop
from test_alts import Account

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.45.0" }'
PAGE = "LevelSmithEarnFrame"
DATA = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]
TRANSMUTE, BAR = 17187, 12360                                  # Arcanite: once every 47 hours
WARES = re.findall(r"^(\d+),(\d+),(\d+),(\d+),(\d+),(\d+);([\d:,]+);(.*)$", (ROOT / "Wares.lua").read_text(encoding="utf-8"), re.M)
POTION, POTION_ITEM = next((int(i), r["makes"][0]) for i, r in DATA.items() if r["name"] == "Greater Mana Potion")


def cost(rid, p):
    return sum(p[int(k)] * n for k, n in DATA[str(rid)]["m"].items())


class Earn(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, extra=None, knows=(TRANSMUTE, POTION), skill=300, price=100, **me):
        p = {int(k): price for r in DATA.values() for k in r["m"]} if price else {}
        p.update(extra or {})
        self.p = p
        d = self.d = Desktop(saved=SAVED, prices=p or None, level=60, **me)
        for r in knows:
            d.g.KNOW(r)
        d.learn(171, skill, 300)
        d.open(171)
        d.wait(2)
        d.LS.OpenPage("earn")
        d.wait(1)
        return d

    def tab(self, i):
        b = self.d.LS.earnFrame.pick["items"][i]
        b._.scripts.OnClick(b)
        self.d.wait(1)
        return self.d.see(PAGE)

    def test_the_data_matches_the_game(self):
        self.d = Desktop(saved=SAVED)
        self.assertGreater(len(WARES), 1400)
        for rid, made, n, *_, mats, src in WARES:
            r = DATA[rid]
            self.assertEqual([int(made), int(n)], r["makes"])
            self.assertEqual(dict(x.split(":") for x in mats.split(",")), {k: str(v) for k, v in r["m"].items()})

    def test_profit(self):
        self.at({POTION_ITEM: 5000, BAR: 1})
        list_ = list(self.d.LS.EarnPlan(1).values())
        self.assertEqual([v.rid for v in list_][:1], [TRANSMUTE] if 5000 * .95 - cost(POTION, self.p) < 4800 else [POTION])
        v = next(v for v in list_ if v.rid == POTION)
        self.assertLessEqual(v.cost, cost(POTION, self.p))
        self.assertAlmostEqual(v.profit, 5000 * .95 - v.cost, 3)
        self.assertEqual((v.via, v.odd), ("auction", True))    # many times its materials: shown, but not first
        self.assertEqual(self.d.LS.EarnBest().rid, TRANSMUTE)  # a vendor pays 50 silver for the bar
        text = self.d.see(PAGE)
        self.assertIn("a vendor pays 50s", text)
        self.assertIn("every 47 hours", text)
        self.assertIn("check the price first", text)

    def test_a_loss_is_not_listed(self):
        self.at({POTION_ITEM: 1, BAR: 1, 12359: 9000, 12363: 9000})
        self.assertEqual(list(self.d.LS.EarnPlan(1).values()), [])
        self.assertIn("Nothing you can make brings more", self.d.see(PAGE))

    def test_worth_learning(self):
        sheet = next(int(s.split(",")[0]) for rid, *_, s in WARES if int(rid) == TRANSMUTE)
        self.at({sheet: 20000}, knows=(POTION,))
        v = next(v for v in self.d.LS.EarnPlan(3).values() if v.rid == TRANSMUTE)
        self.assertEqual((v.fee, v.back), (20000, 5))
        self.assertNotIn(POTION, [v.rid for v in self.d.LS.EarnPlan(3).values()])
        self.assertIn("Buy the recipe on the auction house, about 2g.", self.tab(3))
        self.d.LS.earnFrame.rows[1]._.scripts.OnClick(self.d.LS.earnFrame.rows[1])
        self.d.wait(2)

    def test_not_above_the_skill(self):
        self.at(knows=(POTION,), skill=260)
        for v in self.d.LS.EarnPlan(3).values():
            self.assertLessEqual(v.r.skill, 260)

    def test_no_prices(self):
        self.at(price=None)
        self.assertIn("Install Auctionator", self.d.see(PAGE))

    def test_gather(self):
        self.at()
        text = self.tab(4)
        self.assertIn("Farming round in", text)
        self.assertIn("each", text)

    def test_alts(self):
        a = Account()
        p = {int(k): 100 for r in DATA.values() for k in r["m"]}
        d = a.play("Bob", "Rogue", 60)
        d.g.KNOW(TRANSMUTE)
        d.learn(171, 300, 300)
        d.open(171)
        d.wait(2)
        a.leave(d)
        self.d = a.play("Cara", "Mage", 60, prices=p)
        self.d.LS.OpenPage("earn")
        self.d.wait(1)
        self.assertIn("Bob (Rogue 60)", self.tab(2))

    def test_every_tab_and_tip(self):
        self.at()
        for i in range(1, 5):
            self.tab(i)
            x, y, w, h = self.d.rect(PAGE)
            self.assertTrue(x >= 0 and x + w <= 1366 and y >= 0 and y + h <= 769)
            for r in self.d.LS.earnFrame.rows.values():
                if r.IsShown(r):
                    r._.scripts.OnEnter(r)
                    r._.scripts.OnLeave(r)

    def test_from_the_finished_guide(self):
        d = self.at()
        d.LS.OpenPage("guide")
        d.wait(1)
        d.tap("Earn gold with it")
        d.wait(1)
        self.assertTrue(d.see(PAGE))


if __name__ == "__main__":
    unittest.main()
