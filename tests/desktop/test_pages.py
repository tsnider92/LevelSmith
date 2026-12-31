"""How the pages look and read: no dead ends at 300 or with the window closed, one width, no names cut off, and tooltips on the checkboxes."""
import re
import unittest

from desktop import Desktop

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.48.0", style = "%s" }'
PAGES = {"earn": "LevelSmithEarnFrame", "paths": "LevelSmithPathsFrame", "guide": "LevelSmithFrame", "moves": "LevelSmithMovesFrame", "next": "LevelSmithOptionsFrame", "route": "LevelSmithRouteFrame",
         "picker": "LevelSmithPickerFrame", "pair": "LevelSmithPairFrame", "planner": "LevelSmithPlannerFrame", "shop": "LevelSmithShopFrame",
         "gear": "LevelSmithGearFrame", "alts": "LevelSmithAltsFrame", "settings": "LevelSmithSettings"}


class Pages(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def play(self, prof="tailoring", line=197, skill=128, cap=150, level=30, style="forge", window=True, **k):
        d = self.d = Desktop(saved=SAVED % style, level=level, money=54321, **k)
        d.know(prof, skill)
        d.learn(line, skill, cap)
        if window:
            d.open(line)
        else:
            d.LS.Choose(prof)
        d.wait(2)
        return d

    def page(self, name):
        self.d.LS.OpenPage(name)
        self.d.wait(1)
        return self.d.see(PAGES[name])

    def test_done_leads_to_the_next_profession(self):
        d = self.play(skill=300, cap=300, level=60)
        for name in ("guide", "next", "moves"):
            text = self.page(name)
            self.assertIn("Choose a profession", text)
            self.assertNotIn("Farm instead", text)
            d.tap("Choose a profession")
            d.wait(1)
            self.assertIn("Choose a profession", d.see(PAGES["picker"]))

    def test_window_closed(self):
        self.play(window=False)
        text = self.page("next")
        self.assertIn("Open your Tailoring window", text)
        self.assertIn("Open Tailoring", text)

    def test_a_new_player_is_not_told_to_follow_a_guide(self):
        d = self.d = Desktop(saved='LevelSmithDB = { newsSeen = "1.48.0" }', level=5)
        d.LS.OpenPage("moves")
        d.wait(1)
        self.assertIn("Choose a profession to start", d.see(PAGES["moves"]))

    def test_one_width(self):
        d = self.play()
        wide = set()
        for name in PAGES:
            self.page(name)
            wide.add(round(d.rect(PAGES[name])[2]))
        self.assertEqual(len(wide), 1, wide)

    def test_follow_this_advice_is_a_checkbox(self):
        d = self.play()
        self.page("next")
        box = d.LS.optionsFrame.auto
        before = d.LS.SmartOn()
        box._.scripts.OnClick(box)
        self.assertNotEqual(bool(before), bool(d.LS.SmartOn()))
        box._.scripts.OnEnter(box)
        for hook in box._.hooks.OnEnter.values():
            hook(box)
        self.assertIn("keeps to the route", " ".join(str(t) for t in d.g.GameTooltip._.lines.values()))

    def test_nothing_is_cut_in_english(self):
        for prof, line, skill, cap in (("tailoring", 197, 128, 150), ("engineering", 202, 60, 75), ("enchanting", 333, 230, 300)):
            for style in ("forge", "book", "classic", "plain"):
                d = self.play(prof, line, skill, cap, level=60, style=style)
                for name in PAGES:
                    self.page(name)
                    for e in d.g.DRAW().values():
                        if e["t"] == "text" and e["text"] and not e["wrap"] and e["w"]:
                            s = re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t", "", e["text"])
                            over = d.measure(s, e["size"], None, True)[0] - e["w"]
                            self.assertLess(over, 8, f"{prof} {style} {name}: {s}")
                self.assertEqual(d.errors, [])


if __name__ == "__main__":
    unittest.main()
