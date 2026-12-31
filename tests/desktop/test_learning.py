"""Recipes to learn (Learn.lua) and the shopping list by skill range (Shop.lua), in the stand-in for the game."""
import unittest

from test_desktop import LINES, Desktop, login

FORCE = 1245250                                                  # Elixir of Minor Force, the first Alchemy recipe


def amounts(list_):
    return {e.id: e.missing for e in list_.values()} if list_ else {}


class Learning(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def alchemy(self, skill=15, cap=75, knows=(FORCE,), **me):
        d = self.d = login(level=20, **me)
        for spell in knows:
            d.g.KNOW(spell)
        d.learn(171, skill, cap)
        d.open(171)
        d.wait(1)
        if d.see("LevelSmithWelcome"):
            d.tap("Got it")
        return d

    def test_card_says_learn_before_craft(self):
        d = self.alchemy()
        card = d.see("LevelSmithFrame")
        self.assertIn("Learn this first\nElixir of Minor Defense", card)
        self.assertIn("It's taught by", card)
        self.assertIn("Minor Mana Potion (by 56)", card)
        self.assertIn("Go learn it", card)
        self.assertNotIn("Craft now", card)
        d.LS.ShowMore("next")
        self.assertIn("Learn this first\nElixir of Minor Defense", d.see("LevelSmithOptionsFrame"))

    def test_following_the_advice_keeps_learning_first(self):
        d = self.alchemy()
        d.LS.DB().smart = True
        d.LS.Refresh()
        d.wait(1)
        self.assertIn("Learn this first\nElixir of Minor Defense", d.see("LevelSmithFrame"))

    def test_learning_it_turns_the_card_to_craft(self):
        d = self.alchemy()
        d.g.KNOW(7183)
        d.g.FIRE("NEW_RECIPE_LEARNED", 7183)
        d.wait(3)
        card = d.see("LevelSmithFrame")
        self.assertIn("Craft now\nElixir of Minor Defense", card)
        self.assertNotIn("Learn this first", card)

    def test_a_cap_still_says_train(self):
        card = self.alchemy(75, 75).see("LevelSmithFrame")
        self.assertIn("Train first", card)
        self.assertNotIn("Learn this first", card)

    def test_ranges_add_up_to_the_whole_route(self):
        for prof, line in LINES.items():
            for skill, cap in ((1, 75), (40, 75), (110, 150), (240, 300)):
                with self.subTest(prof=prof, skill=skill):
                    d = self.d = login(level=60)
                    d.learn(line, skill, cap)
                    d.open(line)
                    total = {}
                    for i in range(1, 5):
                        got = d.LS.ShopRange(i)
                        for item, n in amounts(got[0] if isinstance(got, tuple) else got).items():
                            total[item] = total.get(item, 0) + n
                    whole = amounts(d.LS.ShopList(None, None, 300)[0])
                    self.assertEqual({k: v for k, v in total.items() if v}, {k: v for k, v in whole.items() if v})
                    self.assertEqual(d.errors, [])

    def test_shopping_by_range(self):
        d = self.alchemy()
        d.LS.ShowMore("shop")
        d.wait(1)
        shop = d.see("LevelSmithShopFrame")                      # opens on the range you're in
        self.assertIn("skill 15 to 75", shop)
        self.assertIn("Recipes to learn\nElixir of Minor Defense\nnow  trainer\nMinor Mana Potion\nby skill 56", shop)
        self.assertIn("Auction house\n", shop)
        d.tap("75-150")
        shop = d.see("LevelSmithShopFrame")
        self.assertIn("skill 75 to 150", shop)
        self.assertIn("x60\nBriarthorn", shop)
        self.assertIn("Elixir of Wisdom\nby skill 90", shop)
        self.assertNotIn("Elixir of Minor Fortitude", [e.name for e in d.LS.shopLearn.values()])      # already listed under 1-75
        d.tap("All")
        self.assertIn("skill 15 to 300", d.see("LevelSmithShopFrame"))

    def test_a_range_behind_you(self):
        d = self.alchemy(200, 225)
        d.LS.ShowMore("shop")
        d.wait(1)
        self.assertIn("skill 200 to 225", d.see("LevelSmithShopFrame"))
        d.tap("1-75")
        shop = d.see("LevelSmithShopFrame")
        self.assertIn("past this range", shop)
        self.assertNotIn("Recipes to learn", shop)


if __name__ == "__main__":
    unittest.main()
