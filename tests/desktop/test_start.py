"""A new player's first minutes: the start card, the picker's hint, one tip at a time (Welcome.lua), in the stand-in for the game."""
import unittest

from desktop import Desktop

OLD = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.42.0" }'
CARD, PICKER, PANEL, TIP, MENU = "LevelSmithWelcome", "LevelSmithPickerFrame", "LevelSmithFrame", "LevelSmithTip", "LevelSmithMenu"


class Start(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def new(self, **me):
        me = {"level": 6, "map": 1429, "x": .42, "y": .65, **me}
        self.d = Desktop(**me)
        return self.d

    def tip(self, text):
        self.d.wait(1)
        self.assertIn(text, self.d.see(TIP) or "no tip")
        x, y, w, h = self.d.rect(TIP)
        self.assertTrue(x >= 0 and y >= 0 and x + w <= 1366 and y + h <= 769, (x, y, w, h))

    def test_from_login_to_the_second_step(self):
        d = self.new()
        self.assertIsNone(d.see(PICKER))
        d.wait(4)
        self.assertIn("Welcome to LevelSmith", d.see(CARD))
        d.tap("Choose a profession")
        self.assertIsNone(d.see(CARD))
        self.assertEqual(d.see(PICKER).count("Suits your class"), 2)
        self.assertNotIn("Compare costs", d.see(PICKER))
        self.assertIsNone(d.see(MENU))                           # first a profession
        d.tap("Alchemy")
        text = d.see(PANEL)
        self.assertEqual(text.count("Apprentice Alchemy"), 1)    # one card, one main button
        self.assertEqual(text.count("Go there"), 2)              # the button and the tip about it
        self.assertIn("Bring", text)
        self.assertIsNone(d.see(CARD))
        self.tip("Press Go there")
        d.LS.GoTrainer()
        self.tip("Follow the arrow")
        d.learn(171, 1, 75)
        self.tip("open its window once")
        self.assertIn("OPEN YOUR WINDOW FIRST", d.see(PANEL))
        self.assertNotIn("Learn or buy this recipe", d.see(PANEL))
        d.open(171)
        self.tip("You need this recipe first")
        self.assertIn("LEARN THIS FIRST", d.see(PANEL))
        d.know("alchemy", 20)
        d.learn(171, 2, 75)
        self.tip("Click a material")
        for m in d.LS.state.step.mats.values():
            d.g.ME.bags[m.id] = 50
        d.learn(171, 3, 75)
        self.tip("press Craft")
        d.learn(171, 12, 75)
        self.tip("First step done")
        d.type("/ls")
        self.assertIsNotNone(d.see(MENU))                        # everything else, from now on
        self.assertIn("Compare costs", d.see(PICKER))

    def test_later(self):
        d = self.new()
        d.wait(4)
        d.tap("Later")
        self.assertIsNone(d.see(CARD))
        self.assertIsNone(d.see(PICKER))
        self.assertTrue(any("minimap when you want to start" in c for c in d.g.CHAT.values()))
        d.LS.OfferStart()
        d.wait(6)
        self.assertIsNone(d.see(CARD))

    def test_the_x_ends_the_tips(self):
        d = self.new()
        d.type("/ls")
        d.tap("Tailoring")
        self.tip("Press Go there")
        x = d.LS.tipFrame.close
        x._.scripts.OnClick(x)
        d.learn(197, 1, 75)
        d.wait(1)
        self.assertIsNone(d.see(TIP))
        self.assertIsNotNone(d.see(PANEL))

    def test_knows_a_profession_already(self):
        d = self.new(level=20)
        d.g.SKILL(197, 40, 75)
        d.g.SKILL(171, 60, 75)
        d.wait(4)
        self.assertIn("Continue Alchemy", d.see(CARD))
        d.tap("Continue Alchemy")
        self.assertIn("OPEN YOUR WINDOW FIRST", d.see(PANEL))
        self.assertIsNone(d.see(PICKER))

    def test_opens_a_profession_window_first(self):
        d = self.new(level=20)
        d.learn(171, 60, 75)
        d.open(171)
        self.assertIsNotNone(d.see(PANEL))
        d.wait(6)
        self.assertIsNone(d.see(CARD))

    def test_gathering(self):
        d = self.new()
        d.type("/ls")
        d.tap("Mining")
        self.tip("Press Go there")
        d.learn(186, 1, 75)
        self.tip("Gather what the card lists")

    def test_players_who_have_levelsmith_see_none_of_it(self):
        d = self.new(saved=OLD)
        d.wait(6)
        self.assertIsNone(d.see(CARD))
        d.type("/ls")
        self.assertIsNotNone(d.see(MENU))
        d.tap("Alchemy")
        d.wait(1)
        self.assertIsNotNone(d.see(PANEL))
        self.assertIsNone(d.see(TIP))
        self.assertIsNone(d.see(CARD))

    def test_translated(self):
        for lang in ("deDE", "frFR", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW"):
            with self.subTest(lang=lang):
                d = self.new(locale=lang)
                en = d.LS.L10N.Tr
                d.wait(4)
                d.tap(en("Choose a profession"))
                d.LS.Choose("alchemy")
                d.wait(1)
                self.assertNotRegex(d.see(TIP), "Press|An arrow")
                self.assertIn(en("Press Go there."), d.see(TIP))


if __name__ == "__main__":
    unittest.main()
