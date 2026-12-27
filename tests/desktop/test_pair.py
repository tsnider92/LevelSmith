"""Two professions side by side (Pair.lua), in the stand-in for the game."""
import unittest

from test_desktop import login

MINING, HERBALISM, SKINNING, FISHING, SMITHING, ALCHEMY = 186, 182, 393, 356, 164, 171


class Pair(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def page(self, skills, **me):
        d = self.d = login(level=30, **me)
        for line, skill, cap in skills:
            d.learn(line, skill, cap)
        d.type("/ls pair")
        return d.see("LevelSmithPairFrame")

    def test_the_pair_you_have_learned_opens(self):
        self.assertIn("Herbalism + Alchemy", self.page([(HERBALISM, 40, 75), (ALCHEMY, 30, 75)]))

    def test_gathering_too_low(self):
        page = self.page([(MINING, 70, 75), (SMITHING, 90, 150)])
        self.assertIn("Level Mining to 125 first", page)
        self.assertIn("Still out of reach: Silver Bar, Heavy Stone, Iron Bar.", page)
        self.assertIn("needs Mining 125", page)
        self.assertIn("SKILL 90 TO 150", page)

    def test_gathering_high_enough(self):
        self.assertIn("You can gather all of this", self.page([(MINING, 130, 150), (SMITHING, 90, 150)]))

    def test_gathering_not_learned(self):
        self.assertIn("Learn Herbalism first", self.page([(ALCHEMY, 30, 75)]))

    def test_ranges_pairs_and_the_choice_is_kept(self):
        self.page([(MINING, 70, 75), (SMITHING, 90, 150)])
        d = self.d
        d.tap("1-75")
        self.assertIn("past this range", d.see("LevelSmithPairFrame"))
        for i, pair in d.LS.PAIRS.items():
            b = d.LS.pairFrame.pairs[i]
            for r in range(1, 5):
                b._.scripts.OnClick(b)
                d.LS.pairFrame.range = r
                d.LS.PairUpdate()
                plan = d.LS.PairPlan(i, r)
                self.assertLessEqual(len(list(plan.list.values())), 10, (pair[1], pair[2], r))
                self.assertIn(d.LS.PROFS[pair[2]].name, d.see("LevelSmithPairFrame"))
                self.assertEqual(d.errors, [])
        d.type("/ls pair")
        d.type("/ls pair")
        self.assertIn("Fishing + Cooking", d.see("LevelSmithPairFrame"))

    def test_it_leaves_the_guide_on_screen_alone(self):
        d = self.d = login(level=30)
        d.learn(SMITHING, 90, 150)
        d.open(SMITHING)
        d.LS.CharDB().pair = 3
        d.type("/ls pair")
        self.assertIn("Herbalism + Alchemy", d.see("LevelSmithPairFrame"))
        self.assertEqual(d.LS.prof, "blacksmithing")

    def test_amounts_match_the_shopping_list(self):
        d = self.d = login(level=30)
        d.learn(SMITHING, 90, 150)
        d.learn(MINING, 130, 150)
        d.open(SMITHING)
        shop = {e.name: e.missing for e in d.LS.ShopRange(2)[0].values()}
        for e in d.LS.PairPlan(1, 2).list.values():
            self.assertEqual(e.missing, shop[e.name])

    def test_guide_button(self):
        self.page([(MINING, 70, 75), (SMITHING, 90, 150)])
        d = self.d
        d.tap("Mining guide")
        self.assertIsNone(d.see("LevelSmithPairFrame"))
        self.assertEqual(d.LS.prof, "mining")


if __name__ == "__main__":
    unittest.main()
