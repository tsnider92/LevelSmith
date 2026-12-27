"""The menu beside every window (Hub.lua) and the windows' looks (Looks.lua), in the stand-in for the game."""
import unittest

from test_desktop import MIDDLE, Desktop, login

PAGES = {"Professions": "LevelSmithPickerFrame", "Best move": "LevelSmithMovesFrame", "Next": "LevelSmithOptionsFrame", "Shopping": "LevelSmithShopFrame",
         "Pair": "LevelSmithPairFrame", "Alts": "LevelSmithAltsFrame", "Gear": "LevelSmithOptionsFrame", "Costs": "LevelSmithPlannerFrame", "Settings": "LevelSmithSettings"}


class Menu(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def start(self, **me):
        d = self.d = login(level=20, **me)
        d.learn(171, 15, 75)
        d.open(171)
        d.wait(1)
        if d.see("LevelSmithWelcome"):
            d.tap("Got it")
        return d

    def go(self, page):
        """Clicks a page in the menu ("Next" and "Settings" are also words elsewhere)."""
        for item in self.d.LS.menu["items"].values():
            if self.d.g.PLAIN(item.label.GetText(item.label)) == page:
                item._.scripts.OnClick(item)
                self.d.wait(1)

    def shown(self):
        return [n for n in MIDDLE + ["LevelSmithSettings"] if self.d.see(n)]

    def test_every_page_from_every_page(self):
        d = self.start()
        d.type("/ls")
        for first in PAGES:
            for then in PAGES:
                with self.subTest(first=first, then=then):
                    self.go(first)
                    x, y, w, h = d.rect(PAGES[first])
                    self.go(then)
                    self.assertEqual(self.shown(), [PAGES[then]])
                    x2, y2, w2, h2 = d.rect(PAGES[then])
                    self.assertAlmostEqual(x, x2, 1)
                    self.assertAlmostEqual(y + h, y2 + h2, 1)    # the same top left corner
                    mx, my, mw, mh = d.rect("LevelSmithMenu")
                    self.assertAlmostEqual(mx + mw, x2 + 1, 1)
                    self.assertAlmostEqual(mh, h2, 1)
                    self.assertGreaterEqual(mx, 0)

    def test_gear_and_next_are_named(self):
        d = self.start()
        d.LS.ShowMore("next")
        self.go("Gear")
        self.assertEqual(d.LS.optionsFrame.title.GetText(d.LS.optionsFrame.title), "Gear")

    def test_settings_beside_the_panel_has_no_menu(self):
        d = self.start()
        d.type("/ls settings")
        self.assertEqual(self.shown(), ["LevelSmithSettings"])
        self.assertIsNone(d.see("LevelSmithMenu"))

    def test_gathering_greys_out_what_it_has_not(self):
        d = self.d = login(level=20)
        d.learn(186, 40, 75)
        d.type("/ls prof mining")
        d.type("/ls")
        self.go("Shopping")
        self.assertEqual(self.shown(), ["LevelSmithPickerFrame"])
        self.go("Costs")
        self.assertEqual(self.shown(), ["LevelSmithPlannerFrame"])

    def test_looks(self):
        d = self.start()
        d.type("/ls settings")
        plain = list(d.g.LevelSmithFrame._.bg.values())
        for i, look in d.LS.LOOKS.items():
            b = d.LS.settings.looks[i]
            b._.scripts.OnClick(b)
            d.wait(1)
            bg = list(d.g.LevelSmithFrame._.bg.values())
            self.assertEqual(d.LS.DB().look, look.key)
            self.assertIn(look.name, d.see("LevelSmithSettings"))
            self.assertEqual(bg == plain, look.key == "slate", look.key)
            self.assertLess(max(bg[:3]), 0.16, look.key)         # dark enough for every text
            self.assertEqual(d.errors, [])

    def test_a_saved_look_is_back_after_login(self):
        d = self.d = Desktop(saved='LevelSmithDB = { welcomed = "x", newsSeen = "x", look = "class" }', level=20)
        self.assertEqual(d.LS.look, "class")
        self.assertAlmostEqual(d.LS.T.accent[2], 0.96 * 0.88 + 0.12, 2)


if __name__ == "__main__":
    unittest.main()
