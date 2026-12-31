"""Learn and craft: the Gear page's second tab (Study.lua, Patterns.lua), and the one question about the route (Welcome.lua)."""
import re
import unittest

from desktop import ROOT, Desktop
from test_alts import BELT, BELT_ITEM, ITEMS, OLD, Account, item

LINES = [m.groups() for m in re.finditer(r"^(\d+),(\d+),(\d+),(\d+),(\d+),(\w)(b?):?(.*)$", (ROOT / "Patterns.lua").read_text(encoding="utf-8"), re.M)]


def pick(kind, prof="tailoring", bound=None, has="", top=60):
    text = (ROOT / "Patterns.lua").read_text(encoding="utf-8")
    part = text.split(prof + " = [==[")[1].split("]==]")[0]
    for m in re.finditer(r"^(\d+),(\d+),(\d+),(\d+),(\d+),(\w)(b?):?(.*)$", part, re.M):
        rid, made, skill, level, sheet, k, b, more = m.groups()
        if k == kind and int(skill) <= top and int(level) <= 20 and has in more and (bound is None or bool(b) == bound):
            return int(rid), int(made), int(skill), int(sheet), more
    raise LookupError(kind)


class Study(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def page(self, gear, skill=60, alts=(), side="Alliance", learn=True, **k):
        a = Account({**ITEMS, **gear})
        for who in alts:
            a.leave(a.play(*who, wears={6: OLD}, side=side))
        self.d = d = a.play("Cara", "Mage", 20, prof="tailoring", knows=[BELT], wears={6: BELT_ITEM}, side=side, **k)
        if skill != 60:
            d.learn(197, skill, 150)
            d.open(197)
            d.wait(1)
        d.g.CLOSE()
        d.wait(1)
        d.LS.gearFrame.Hide(d.LS.gearFrame)
        d.type("/ls gear")
        if learn:
            self.press(d.LS.gearFrame.tabs[2])
        return d.see("LevelSmithGearFrame")

    def press(self, b):
        b._.scripts.OnClick(b)
        self.d.wait(2)

    def test_from_a_trainer_for_you(self):
        rid, made, *_ = pick("T")
        text = self.page({made: item("CHEST", 4, 1, INT=8)})
        self.assertIn("Learn and craft for yourself", text)
        self.assertIn("Learn the recipe from a trainer.", text)
        self.press(self.d.LS.gearFrame.rows[1])
        self.assertTrue(self.d.LS.navTarget or self.d.g.LevelSmithChoice.IsShown(self.d.g.LevelSmithChoice))

    def test_for_an_alt_by_name(self):
        rid, made, *_ = pick("T")
        text = self.page({made: item("CHEST", 4, 1, STR=1, STA=9)}, alts=[("Bob", "Rogue", 19)])
        self.assertIn("Learn and craft for your alts", text)
        self.assertIn("For Bob (Rogue 19)", text)
        self.assertRegex(text, r"For Bob \(Rogue 19\)\n.*Stamina.*\nLearn the recipe from a trainer")      # two lines a row

    def test_nothing_soulbound_for_an_alt(self):
        rid, made, *_ = pick("T")
        self.assertNotIn("For Bob", self.page({made: item("CHEST", 4, 1, bind=1, STA=9)}, alts=[("Bob", "Rogue", 19)]))

    def test_sellers_of_your_side(self):
        rid, made, skill, sheet, _ = pick("V", bound=True, has="F/")
        for side, name in (("Alliance", "Mivin Shadowweave, Redridge Mountains"), ("Horde", "Jim'bek, The Barrens")):
            text = self.page({made: item("CHEST", 4, 1, INT=8)}, side=side)
            self.assertRegex(text, r"Buy the recipe from %s, for \d+ Merchant's Favor\." % re.escape(name))

    def test_drops_and_quests_say_so(self):
        rid, made, skill, sheet, more = pick("D")
        self.assertIn("The recipe drops from %s." % more, self.page({made: item("CHEST", 4, 1, INT=8)}))

    def test_known_recipes_and_smaller_gains_are_left_out(self):
        rid, made, *_ = pick("T")
        self.assertIn("No recipe you could learn now", self.page({made: item("WAIST", 4, 1, INT=4)}))

    def test_far_above_your_skill(self):
        rid, made, *_ = next(l for l in ((int(a), int(b), int(c), int(e)) for a, b, c, e, *_ in LINES) if 100 < l[2] < 130 and l[3] <= 20)
        self.assertIn("No recipe you could learn now", self.page({made: item("CHEST", 4, 1, INT=8)}))

    def test_opens_there_when_nothing_can_be_made(self):
        rid, made, *_ = pick("T")
        self.assertIn("Learn and craft for yourself", self.page({made: item("CHEST", 4, 1, INT=8)}, learn=False))

    def test_every_line_is_read(self):
        self.page({})
        self.assertGreater(len(LINES), 850)
        self.assertEqual({l[5] for l in LINES}, set("TVDQA"))
        self.assertIsNone(self.d.LS.PATTERNS)


class Asked(unittest.TestCase):
    def start(self, extra=""):
        d = self.d = Desktop(saved='LevelSmithDB = { welcomed = "x", newsSeen = "%s"%s }' % (self.version(), extra), level=20)
        d.learn(197, 74, 150)
        d.open(197)
        d.wait(2)
        return d

    def version(self):
        return re.search(r'version = "([\d.]+)"', (ROOT / "Welcome.lua").read_text(encoding="utf-8"))[1]

    def grow(self, n):
        self.d.learn(197, n, 150)
        self.d.open(197)
        self.d.wait(2)

    def test_once_and_only_when_a_mark_is_passed(self):
        d = self.start()
        self.assertFalse(d.see("LevelSmithTip"))
        self.grow(75)
        self.assertIn("Skill 75 reached.", d.see("LevelSmithTip"))
        d.tap("Tell us")
        text = d.see("LevelSmithReport")
        self.assertIn("How was the route?", text)
        self.assertNotIn("Select the details", text)
        self.assertFalse(d.see("LevelSmithTip"))
        d.LS.ShowReport()
        self.grow(149)
        self.grow(150)
        self.assertFalse(d.see("LevelSmithTip"))
        d.type("/ls report")
        self.assertIn("Something wrong?", d.see("LevelSmithReport"))
        self.assertEqual(d.errors, [])

    def test_not_with_quiet_chat(self):
        d = self.start(", quiet = true")
        self.grow(75)
        self.assertFalse(d.see("LevelSmithTip"))


if __name__ == "__main__":
    unittest.main()
