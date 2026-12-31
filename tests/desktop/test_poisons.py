"""The Poisons page for rogues (Poisons.lua)."""
import unittest

from desktop import Desktop

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.47.0" }'


class Poisons(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, level, skill=None, **me):
        d = self.d = Desktop(saved=SAVED, level=level, money=100000, **me)
        d.know("alchemy", 1)
        if skill:
            d.LS.CharDB().poisons = skill
        d.LS.OpenPage("poisons")
        d.wait(1)
        return d

    def test_before_the_quest(self):
        d = self.at(12)
        s = d.see("LevelSmithPoisonsFrame")
        self.assertIn("level 20", s)
        self.assertIn("Master Mathias Shaw", s)
        d.LS.poisonsFrame.go._.scripts.OnClick(d.LS.poisonsFrame.go)
        d.wait(2)
        self.assertEqual(d.LS.navTarget and d.LS.navTarget.map, 1453)

    def test_plan_reaches_the_cap(self):
        d = self.at(60, 1)
        steps, at = d.LS.PoisonPlan(1, 300, 60)
        steps = list(steps.values())
        self.assertEqual(at, 300)
        self.assertEqual(steps[0]["from"], 1)
        for a, b in zip(steps, steps[1:]):
            self.assertEqual(a.to, b["from"])
        for level in range(20, 61):
            _, at = d.LS.PoisonPlan(1, level * 5, level)
            self.assertEqual(at, level * 5, "level %d" % level)

    def test_page_with_skill(self):
        d = self.at(30, 40)
        s = d.see("LevelSmithPoisonsFrame")
        self.assertIn("Skill 40. Your cap at level 30 is 150.", s)
        self.assertIn("40-", s)
        self.assertTrue(d.LS.poisonsFrame.buy)
        self.assertGreater(len(list(d.LS.Sellers(2928).values())), 0)

    def test_only_for_rogues(self):
        d = self.at(30, **{"class": "Mage"})
        self.assertFalse(d.see("LevelSmithPoisonsFrame"))


if __name__ == "__main__":
    unittest.main()
