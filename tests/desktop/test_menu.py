"""The menu beside every window (Hub.lua) and the windows' looks (Looks.lua), in the stand-in for the game."""
import unittest

from test_desktop import MIDDLE, Desktop, login

PAGES = {"Professions": "LevelSmithPickerFrame", "Best move": "LevelSmithMovesFrame", "Next": "LevelSmithOptionsFrame", "Shopping": "LevelSmithShopFrame", "Route": "LevelSmithRouteFrame",
         "Pair": "LevelSmithPairFrame", "Alts": "LevelSmithAltsFrame", "Earn gold": "LevelSmithEarnFrame", "Specialize": "LevelSmithPathsFrame", "Gear": "LevelSmithGearFrame", "Costs": "LevelSmithPlannerFrame", "Settings": "LevelSmithSettings"}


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
                    self.assertAlmostEqual(mx, x2 + w2 + 6, delta=2)   # the tabs hang on the right edge, and stay on the screen
                    self.assertLessEqual(mh, h2)
                    self.assertLessEqual(mx + mw, 1366)

    def test_a_page_takes_the_guides_place_and_gives_it_back(self):
        d = self.start()
        x, y, w, h = d.rect("LevelSmithFrame")
        self.assertTrue(d.see("LevelSmithMenu"))
        self.go("Settings")
        self.assertEqual(self.shown(), ["LevelSmithSettings"])
        self.assertIsNone(d.see("LevelSmithFrame"))
        x2, y2, w2, h2 = d.rect("LevelSmithSettings")
        self.assertAlmostEqual(x, x2, 1)
        self.assertAlmostEqual(y + h, y2 + h2, 1)
        self.go("Guide")
        self.assertEqual(self.shown(), [])
        self.assertIn("Learn this first", d.see("LevelSmithFrame"))
        d.type("/ls gear")
        self.assertIsNone(d.see("LevelSmithFrame"))
        d.LS.gearFrame.Hide(d.LS.gearFrame)
        d.wait(1)
        self.assertIn("Learn this first", d.see("LevelSmithFrame"))

    def test_the_guide_returns_when_a_page_is_dragged_away(self):
        d = self.start()
        self.go("Shopping")
        d.LS.shopFrame.StartMoving(d.LS.shopFrame)
        d.LS.shopFrame.StopMovingOrSizing(d.LS.shopFrame)
        self.assertIn("Learn this first", d.see("LevelSmithFrame"))
        self.assertEqual(self.shown(), ["LevelSmithShopFrame"])

    def test_the_small_view_has_no_tabs(self):
        d = self.start()
        d.type("/ls compact")
        d.wait(1)
        self.assertFalse(d.see("LevelSmithMenu"))

    def test_styles(self):
        d = self.start()
        self.go("Settings")
        self.assertEqual(d.LS.style, "forge")                    # what a new player sees
        for i, style in d.LS.STYLES.items():
            b = d.LS.settings.styles[i]
            b._.scripts.OnClick(b)
            d.wait(1)
            self.assertEqual((d.LS.DB().style, d.LS.style), (style.key, style.key))
            for page in PAGES:
                self.go(page)
                self.assertEqual(d.errors, [], (style.key, page))
            self.go("Guide")
            self.assertEqual(d.errors, [], style.key)
            self.go("Settings")

    def test_a_saved_style_is_back_after_login(self):
        d = self.d = Desktop(saved='LevelSmithDB = { welcomed = "x", newsSeen = "x", style = "book" }', level=20)
        self.assertEqual(d.LS.style, "book")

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
        d.LS.SetLook("slate")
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
        d = self.d = Desktop(saved='LevelSmithDB = { welcomed = "x", newsSeen = "x", look = "class", style = "plain" }', level=20)
        self.assertEqual(d.LS.look, "class")
        self.assertAlmostEqual(d.LS.T.accent[2], 0.96 * 0.88 + 0.12, 2)


if __name__ == "__main__":
    unittest.main()
