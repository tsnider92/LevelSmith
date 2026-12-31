"""The best move (Moves.lua) in many situations, in the stand-in for the game: what is in the bags, prices, skills and other characters."""
import time
import unittest

from test_alts import Account

LINEN, WOOL, SILK, THREAD, FINE = 2589, 2592, 4306, 2320, 2321
PEACE, SILVER, VIAL = 2447, 765, 3371
TAILORING, FIRSTAID, ALCHEMY, MINING, HERBS = 197, 129, 171, 186, 182


class Moves(unittest.TestCase):
    def setUp(self):
        self.a = Account({})

    def tearDown(self):
        self.assertEqual(self.d.errors, [])
        self.assertIsNone(self.d.LS.lastError)

    def play(self, who="Cara", cls="Priest", level=20, skills=(), bags=None, **k):
        d = self.d = self.a.play(who, cls, level, **k)
        for i, n in (bags or {}).items():
            d.g.GIVE(i, n)
        for line, skill, cap in skills:
            d.learn(line, skill, cap)
        d.g.FIRE("BAG_UPDATE_DELAYED")
        d.wait(3)
        return d

    def seen(self, *a, **k):
        self.a.leave(self.play(*a, **k))

    def moves(self, d):
        return [(m.kind, m.title, m.why) for m in d.LS.Moves(True).values()]

    def kind(self, d, kind):
        return next((m for m in self.moves(d) if m[0] == kind), None)

    def test_craft_what_the_bags_hold(self):
        d = self.play(skills=[(TAILORING, 1, 75)], bags={LINEN: 60, THREAD: 40})
        top = self.moves(d)[0]
        self.assertEqual(top[:2], ("craft", "Make 30 Bolt of Linen Cloth"))
        self.assertIn("Tailoring 1 to 55", top[2])                  # the bolts go into belts

    def test_vendor_goods_are_named_not_a_reason_to_stop(self):
        self.assertIn("from a vendor is missing", self.kind(self.play(skills=[(TAILORING, 1, 75)], bags={LINEN: 60}), "craft")[2])

    def test_half_a_craft_is_nothing(self):
        self.assertIsNone(self.kind(self.play(skills=[(TAILORING, 1, 75)], bags={LINEN: 1}), "craft"))

    def test_train_at_the_cap(self):
        self.assertEqual(self.moves(self.play(skills=[(TAILORING, 75, 75)], bags={WOOL: 60}))[0][:2], ("train", "Train Journeyman Tailoring"))

    def test_too_low_a_level_says_wait_and_switches(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 90, 150)])
        d = self.play(level=5, skills=[(ALCHEMY, 75, 75)])
        got = self.moves(d)
        self.assertEqual(got[0][:2], ("switch", "Switch to Bob (Mage 30)"))
        self.assertIn("Bob's Tailoring is at 90", got[0][2])
        self.assertIn("Alchemy waits for level 10", self.kind(d, "level")[1])

    def test_switch_to_an_alt_with_materials(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)], bags={LINEN: 60, THREAD: 40})
        self.assertIn("Tailoring 1 to 55", self.kind(self.play(skills=[(ALCHEMY, 10, 75)]), "switch")[2])

    def test_send_what_an_alt_can_use(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)])
        d = self.play(skills=[(ALCHEMY, 10, 75), (FIRSTAID, 300, 300)], bags={LINEN: 60}, prices={LINEN: 100})
        send = self.kind(d, "send")
        self.assertEqual(send[1], "Send 60 Linen Cloth to Bob")
        self.assertIn("Bob's Tailoring goes from 1 to 55", send[2])
        self.assertIsNone(self.kind(d, "sell"))                     # the same cloth isn't sold as well

    def test_keep_what_my_own_route_needs(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)])
        d = self.play(skills=[(TAILORING, 1, 75)], bags={LINEN: 60}, prices={LINEN: 100})
        self.assertIsNone(self.kind(d, "send"))
        self.assertIsNone(self.kind(d, "sell"))

    def test_sell_what_nobody_needs(self):
        d = self.play(skills=[(ALCHEMY, 10, 75), (FIRSTAID, 300, 300), (MINING, 1, 75)], bags={SILK: 40}, prices={SILK: 500})
        sell = self.kind(d, "sell")
        self.assertEqual(sell[1], "Sell 40 Silk Cloth")
        self.assertIn("None of your professions need them", sell[2])

    def test_no_price_no_selling(self):
        self.assertIsNone(self.kind(self.play(skills=[(ALCHEMY, 10, 75), (FIRSTAID, 300, 300), (MINING, 1, 75)], bags={SILK: 40}), "sell"))

    def test_a_new_profession_for_spare_cloth(self):
        d = self.play(skills=[(ALCHEMY, 10, 75), (HERBS, 10, 75)], bags={LINEN: 100})
        self.assertEqual(self.kind(d, "start")[1], "Learn First Aid")

    def test_the_cheapest_profession_to_buy_for(self):
        prices = {i: 5000 for i in self.play().g.ITEMS.keys()}
        prices.update({PEACE: 1, SILVER: 1, 2449: 1, 785: 1, 2450: 1})
        d = self.play(skills=[(TAILORING, 10, 75), (ALCHEMY, 10, 75)], prices=prices)
        self.assertEqual(self.moves(d)[0][:2], ("buy", "Buy for Alchemy 10 to 75"))
        self.assertIn("cheapest of your professions", self.moves(d)[0][2])

    def test_sell_dear_materials_and_make_something_cheaper(self):
        prices = {i: 20 for i in self.play().g.ITEMS.keys()}
        prices[LINEN] = 9000
        d = self.play(skills=[(TAILORING, 1, 75)], bags={LINEN: 20}, prices=prices)
        d.know("tailoring", 1)
        d.open(TAILORING)
        got = self.moves(d)
        self.assertEqual(got[0][0], "swap", got)
        self.assertIn("Sell your Linen Cloth, make ", got[0][1])
        prices[LINEN] = 20
        d = self.play(skills=[(TAILORING, 1, 75)], bags={LINEN: 20}, prices=prices)
        d.know("tailoring", 1)
        d.open(TAILORING)
        self.assertIsNone(self.kind(d, "swap"))

    def test_the_page_and_the_card(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 90, 150)])
        d = self.play(level=5, skills=[(ALCHEMY, 75, 75)])
        d.LS.Choose("alchemy")
        d.wait(2)
        self.assertIn("Better now   Switch to Bob (Mage 30)", d.see("LevelSmithFrame"))
        d.type("/ls best")
        self.assertIn("Switch character", d.see("LevelSmithMovesFrame"))

    def card(self, linen=20, smart=None):
        """Tailoring 1 with the route's bolts to buy for, and the materials for another orange recipe in the bags."""
        prices = {i: 20 for i in Account({}).play("X", "Mage", 1).g.ITEMS.keys()}
        d = self.d = self.a.play("Cara", "Priest", 20, prices=prices)
        if smart is not None:
            d.LS.DB().smart = smart
        d.know("tailoring", 60)
        d.learn(TAILORING, 60, 75)
        other = next(o for o in self.options(d) if o.diff == "optimal" and o.id != d.LS.state.step.guideSpell and o.cost)
        for m in other.mats.values():
            d.g.GIVE(m.id, m.per * 3)
            prices[m.id] = linen
        d.g.PRICES = d.lua.table_from(prices)
        d.LS.AdviceReset()
        d.LS.Refresh()
        d.wait(2)
        return d.LS.state.step, other

    def options(self, d):
        d.open(TAILORING)
        d.wait(1)
        return list(d.LS.CraftOptions().values())

    def test_the_card_keeps_to_the_plan(self):
        step, _ = self.card()                                       # the default: buying materials never changes the recipe
        self.assertEqual(step.spell, step.guideSpell)
        self.assertFalse(step.smart)
        self.assertIn("On plan", self.d.see("LevelSmithFrame"))

    def test_following_advice_leaves_the_route_its_materials(self):
        step, other = self.card(smart=True)
        need = self.d.LS.NeedsOf(self.d.LS.CharDB(), "tailoring")
        if step.smart:
            pick = next(o for o in self.options(self.d) if o.id == step.spell)
            for m in pick.mats.values():
                if not self.d.LS.IsVendorItem(m.id):
                    self.assertGreaterEqual(self.d.LS.Have(m.id) - (need[m.id] or 0), m.per)

    def test_the_card_keeps_the_guide_when_yours_sell_for_more(self):
        step, _ = self.card(linen=90000, smart=True)
        self.assertEqual(step.spell, step.guideSpell)

    def test_the_card_stays_off_when_turned_off(self):
        step, _ = self.card(smart=False)
        self.assertEqual(step.spell, step.guideSpell)

    def test_nobody_and_nothing(self):
        d = self.play()
        d.type("/ls best")
        self.assertIn("Choose a profession to start", d.see("LevelSmithMovesFrame"))

    def test_the_guide_on_screen_stays(self):
        d = self.play(skills=[(TAILORING, 10, 75), (ALCHEMY, 10, 75)], bags={LINEN: 60})
        d.LS.Choose("alchemy")
        self.moves(d)
        self.assertEqual(d.LS.prof, "alchemy")

    def test_quick_enough(self):
        for i in range(8):
            self.seen("Alt%d" % i, "Mage", 60, skills=[(TAILORING, 100 + i, 300), (FIRSTAID, 50, 300), (185, 20, 300), (ALCHEMY, 60, 300)], bags={LINEN: 200, SILK: 400, WOOL: 200})
        d = self.play(level=60, skills=[(TAILORING, 1, 300), (FIRSTAID, 1, 300), (185, 1, 300), (333, 1, 300)], bags={LINEN: 900, SILK: 900, WOOL: 900, 4338: 900, 14047: 900})
        t = time.time()
        d.LS.Moves(True)
        took = time.time() - t
        print("moves: %.0f ms" % (took * 1000))
        self.assertLess(took, 0.5)


if __name__ == "__main__":
    unittest.main()
