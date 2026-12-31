"""The Specialize page: paths, what to bring, and the way there (Specialize.lua)."""
import os, sys, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desktop import Desktop

W = "LevelSmithPathsFrame"


def game(prof=164, skill=210, level=41, **k):
    d = Desktop(saved='LevelSmithDB = { welcomed = "x", newsSeen = "1.48.0" }', level=level, **k)
    d.learn(prof, skill, 300)
    d.open(prof)
    d.wait(2)
    d.LS.OpenPage("paths")
    d.wait(1)
    return d


class Specialize(unittest.TestCase):
    def test_blacksmith_can_choose_and_go(self):
        d = game()
        s = d.see(W)
        for t in ("Armorsmith", "Weaponsmith", "You can choose now.", "Ironforge"):
            self.assertIn(t, s)
        self.assertNotIn("Tribal", s)
        d.tap("Go there")
        self.assertEqual(d.LS.navTarget.name, "Myolor Sunderfury")
        self.assertFalse(d.errors)

    def test_too_early_says_what_is_missing(self):
        s = game(skill=120, level=25).see(W)
        self.assertIn("You can choose at skill 200 and level 40.", s)
        self.assertIn("You are at skill 120, level 25.", s)

    def test_leatherworkers_have_three_paths(self):
        s = game(prof=165, skill=230).see(W)
        for t in ("Dragonscale", "Elemental", "Tribal"):
            self.assertIn(t, s)

    def test_chosen_path_is_marked(self):
        d = game()
        d.lua.execute("local old = IsPlayerSpell; IsPlayerSpell = function(id) return id == 9788 or (old and old(id)) end")
        d.LS.PathsUpdate()
        self.assertIn("This is your path.", d.see(W))
        self.assertIn("You have chosen your path.", d.see(W))


if __name__ == "__main__":
    unittest.main()
