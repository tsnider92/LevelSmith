"""The desktop windows, played in the stand-in for the game. Run: python -m unittest discover -s tests/desktop
Needs tools/requirements.txt, pillow and a Liberation or DejaVu font (the texts are really measured)."""
import unittest

from desktop import Desktop

SEEN = 'LevelSmithDB = { welcomed = "x", newsSeen = "x" }'
LINES = {"alchemy": 171, "blacksmithing": 164, "cooking": 185, "enchanting": 333, "engineering": 202, "firstaid": 129,
         "leatherworking": 165, "tailoring": 197}
MIDDLE = ["LevelSmithPickerFrame", "LevelSmithMovesFrame", "LevelSmithPairFrame", "LevelSmithAltsFrame", "LevelSmithGearFrame", "LevelSmithPlannerFrame", "LevelSmithOptionsFrame", "LevelSmithShopFrame", "LevelSmithRouteFrame", "LevelSmithEarnFrame", "LevelSmithPathsFrame"]


def login(**me):
    d = Desktop(saved=SEEN, **me)
    if d.see("LevelSmithWelcome"):
        d.tap("Got it")
    return d


class Windows(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, prof, skill, cap, **me):
        d = self.d = login(**me)
        d.know(prof, skill)
        d.learn(LINES[prof], skill, cap)
        d.open(LINES[prof])
        if d.see("LevelSmithWelcome"):
            d.tap("Got it")
        return d

    def fits(self, name):
        x, y, w, h = self.d.rect(name)
        self.assertTrue(x >= 0 and y >= 0 and x + w <= 1365.5 and y + h <= 768.5, f"{name} leaves the screen: {(x, y, w, h)}")

    def test_next_at_a_cap_says_train(self):
        for prof in LINES:
            for cap in (75, 150, 225):
                with self.subTest(prof=prof, cap=cap):
                    d = self.at(prof, cap, cap, level=60)
                    rank = {75: "Journeyman", 150: "Expert", 225: "Artisan"}[cap]
                    d.type("/ls more")
                    text = d.see("LevelSmithOptionsFrame")
                    self.assertIn("Train first\n" + rank, text)
                    self.assertNotIn("Do this next", text)
                    self.assertNotIn("Other recipes that give points", text)
                    self.fits("LevelSmithOptionsFrame")
                    self.assertEqual(d.errors, [])

    def test_next_once_trained_says_craft(self):
        d = self.at("alchemy", 75, 75, level=60)
        d.type("/ls more")
        d.learn(171, 75, 150)
        text = d.see("LevelSmithOptionsFrame")
        self.assertIn("Do this next\nElixir of Minor Fortitude", text)
        self.assertNotIn("Train first", text)

    def test_next_level_too_low(self):
        d = self.at("engineering", 225, 225, level=30)
        d.type("/ls more")
        self.assertIn("needs character level 35, and you are level 30", d.see("LevelSmithOptionsFrame"))

    def test_next_not_learned(self):
        d = self.d = login(level=7)
        d.type("/ls")
        d.tap("Alchemy")
        if d.see("LevelSmithWelcome"):
            d.tap("Got it")
        d.type("/ls more")
        text = d.see("LevelSmithOptionsFrame")
        self.assertIn("Train first\nApprentice Alchemy", text)
        self.assertNotIn("Open your", text)
        use = d.LS.optionsFrame.best.use                         # the panel has a Go there of its own: this is More's
        use.Click(use)
        d.wait(1)
        self.assertIsNotNone(d.LS.navTarget)
        self.assertIn("Stop navigation", d.see("LevelSmithOptionsFrame"))

    def test_one_window_in_the_middle(self):
        d = self.at("tailoring", 140, 150, level=30)
        for command in ("/ls", "/ls plan", "/ls more", "/ls shop", "/ls plan", "/ls"):
            d.type(command)
            shown = [n for n in MIDDLE if d.see(n)]
            self.assertEqual(len(shown), 1, f"after {command}: {shown}")
            self.fits(shown[0])

    def test_settings(self):
        d = self.d = login(level=7)
        d.type("/ls plan")
        d.type("/ls settings")                                   # no panel: it opens in the middle too
        self.assertIsNone(d.see("LevelSmithPlannerFrame"))
        self.assertIsNotNone(d.see("LevelSmithSettings"))
        d = self.at("alchemy", 40, 75, level=12)
        d.type("/ls settings")                                   # it takes the guide's place, and one page is open at a time
        self.assertIsNone(d.see("LevelSmithFrame"))
        self.fits("LevelSmithSettings")
        d.type("/ls more")
        self.assertIsNone(d.see("LevelSmithSettings"))
        self.fits("LevelSmithOptionsFrame")

    def test_room_beside_the_window(self):
        """At the game's own size on a full HD screen there is less room beside the profession window than the guide is wide."""
        d = self.at("alchemy", 40, 75, level=12)
        self.assertNotEqual(d.LS.frame.layoutMode, "compact")
        self.assertGreaterEqual(d.LS.frame.fit, 0.72)
        self.fits("LevelSmithFrame")
        self.fits("LevelSmithMenu")


if __name__ == "__main__":
    unittest.main()
