"""Plays DS LevelSmith on the virtual Thor (thor.py): the top screen's half. Run from the repository root, with a checkout of DS Forever:

    DSFOREVER_DIR=../DS-Forever python tests/thor/test_thor.py

With THOR_OUT=<folder> the Alchemy run leaves a picture of the top screen for each step there, and the log and the words
BottomScreenTest.kt needs to draw and check the bottom screen for the same steps (tools/virtual_thor.sh does both).
"""
import json
import os
import sys
import unittest
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from thor import Thor  # noqa: E402

PACKAGE = os.environ.get("THOR_PACKAGE")            # another LevelSmith-DSForever zip, e.g. a release, instead of this checkout's
OUT = os.environ.get("THOR_OUT")
CARD, PICKER, ARROW = "LevelSmithStartCard", "LevelSmithPickerFrame", "LevelSmithWayArrow"
BUTTON, GUIDE = "LevelSmithGuideButton", "LevelSmithGuideWindow"
ALCHEMY, COOKING = 171, 185


class Case(unittest.TestCase):
    def thor(self, **me):
        self.t = Thor(PACKAGE, **me)
        self.addCleanup(self.t.dir.cleanup)
        return self.t

    def says(self, frame, *words):
        text = self.t.see(frame)
        self.assertIsNotNone(text, frame + " isn't on the top screen")
        for w in words:
            self.assertIn(w, text)

    def tearDown(self):
        if hasattr(self, "t"):
            self.assertEqual(self.t.errors, [], "the add-ons raised errors")


class Reported(Case):
    """What Tyler ran into on a real Thor with 1.20.0 (2026-12-23)."""

    def test_a_choice_shows_something(self):
        t = self.thor()
        t.type("/ls")
        t.tap("Alchemy")
        self.says(CARD, "Learn Alchemy", "Cyndra Kindwhisper")
        self.assertEqual(t.g.PolestarGuideFrame.GetAlpha(t.g.PolestarGuideFrame), 0, "Polestar's guide is still up beside ours")

    def test_ls_again_after_a_choice_opens_the_picker(self):
        """With the profession book open over a profession opened before: the choice was refused, and /ls closed the picker."""
        t = self.thor()
        t.learn(COOKING)
        t.open(COOKING)
        t.close()
        t.g.BOOK()
        t.type("/ls")
        t.tap("Alchemy")
        t.type("/ls")
        self.says(PICKER, "Choose a profession")
        t.tap("Tailoring")
        self.assertIsNone(t.see(PICKER), "the choice was refused")


class TopScreen(Case):
    def test_every_tile_can_be_tapped_and_shows_its_card(self):
        t = self.thor()
        for name in ("Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Herbalism", "Mining",
                     "Skinning", "Cooking", "First Aid", "Fishing"):
            t.type("/ls")
            t.tap(name)
            self.assertIsNone(t.see(PICKER), name)
            self.says(CARD, "Learn " + name)

    def test_learning_from_another_trainer_ends_the_arrow(self):
        t = self.thor()
        t.type("/ls")
        t.tap("Alchemy")
        t.tap("Show the way")
        self.says(ARROW, "Cyndra Kindwhisper")
        t.learn(ALCHEMY)
        self.assertIsNone(t.see(ARROW), "the arrow still leads to a trainer who has nothing left to teach")
        self.says(CARD, "Alchemy guide")

    def test_nothing_comes_up_by_itself_for_a_character_with_a_profession(self):
        t = self.thor()
        t.learn(ALCHEMY)
        t.type("/ls")
        t.tap("Alchemy")
        t.tap("Got it")
        t.wait(60)
        self.assertIsNone(t.see(CARD))
        self.assertEqual(t.g.PolestarGuideFrame.GetAlpha(t.g.PolestarGuideFrame), 1, "Polestar didn't come back")


class GuideWindow(Case):
    """Everything a finger can do with the guide on the top screen, starting from its button."""

    def picture(self, name):
        if OUT:
            Path(OUT).mkdir(parents=True, exist_ok=True)
            self.t.draw(Path(OUT) / ("guide-%s-top.png" % name))

    def test_the_button_with_no_profession_opens_the_picker(self):
        t = self.thor()
        t.tap(BUTTON)
        self.says(PICKER, "Choose a profession")
        t.tap("Alchemy")
        self.says(CARD, "Learn Alchemy")
        t.tap(BUTTON)
        self.assertIsNone(t.see(CARD), "tapped again, it goes away")
        t.tap(BUTTON)
        self.says(CARD, "Learn Alchemy")

    def test_step_recipes_and_shopping(self):
        t = self.thor()
        t.learn(ALCHEMY, 30, 75)
        t.tap(BUTTON)
        self.says(GUIDE, "Alchemy", "Skill 30 / 75", "MORE", "Open Alchemy")
        self.assertEqual(t.g.PolestarGuideFrame.GetAlpha(t.g.PolestarGuideFrame), 0)
        self.picture("1-step")
        t.tap("Recipes")
        self.says(GUIDE, "Open Alchemy to choose")
        for r, d in t.g.RECIPES.items():
            if d["prof"] == "alchemy" and 30 < d["grey"] < 110:
                t.g.KNOW(r)
        for name in ("Silverleaf", "Peacebloom", "Earthroot", "Mageroyal", "Empty Vial", "Briarthorn", "Minor Healing Potion"):
            t.g.GIVE(next(i for i, n in t.g.ITEMS.items() if n == name), 60)
        t.tap("Open Alchemy")
        self.says(GUIDE, "The guide's recipe", "In use")
        self.picture("2-recipes")
        guide = t.guide()["step"]["name"]
        other = next(o["name"] for o in t.guide()["opts"] if not o.get("cur"))
        t.tap(other)
        self.assertEqual(t.guide()["step"]["name"], other, "the bottom screen didn't follow")
        self.says(GUIDE, "Your pick")
        t.tap(guide)
        self.assertEqual(t.guide()["step"]["name"], guide)
        t.tap("Shopping")
        self.says(GUIDE, "To skill 75", "To 300", "1 / ")
        whole = t.see(GUIDE)
        t.tap("To skill 75")
        self.assertNotEqual(t.see(GUIDE), whole)
        t.tap("To 300")
        t.tap("Next")
        self.says(GUIDE, "2 / ")
        self.picture("3-shopping")
        t.tap("Step")
        made = t.guide()["skill"]
        t.tap(next(x for x in t.see(GUIDE).split("\n") if x.startswith("Craft ")))
        t.wait(3)
        self.assertGreater(t.guide()["skill"], made, "Craft crafted nothing")
        t.tap(BUTTON)
        self.assertIsNone(t.see(GUIDE))
        self.assertEqual(t.g.PolestarGuideFrame.GetAlpha(t.g.PolestarGuideFrame), 1)

    def test_at_a_cap_it_leads_to_the_trainer(self):
        t = self.thor(level=20)
        t.learn(ALCHEMY, 75, 75)
        t.tap(BUTTON)
        self.says(GUIDE, "TRAIN FIRST", "Learn Journeyman Alchemy", "Show the way")
        self.picture("4-train")
        t.tap("Other trainer")
        t.tap("Show the way")
        self.assertIsNotNone(t.see(ARROW))
        t.tap(BUTTON)
        t.tap("Stop the arrow")
        self.assertIsNone(t.see(ARROW))

    def test_changing_profession_from_the_window(self):
        t = self.thor()
        t.learn(ALCHEMY, 30, 75)
        t.learn(COOKING, 10, 75)
        t.tap(BUTTON)
        t.tap("Professions")
        t.tap("Cooking")
        self.says(GUIDE, "Cooking", "Skill 10")
        t.tap("Professions")
        t.tap("Mining")
        self.assertIsNone(t.see(GUIDE))
        self.says(CARD, "Learn Mining")
        t.tap("Change")
        t.tap("Alchemy")
        self.says(CARD, "Alchemy guide")
        t.tap("Open the guide")
        self.says(GUIDE, "Alchemy")

    def test_hiding_the_button(self):
        t = self.thor()
        t.learn(ALCHEMY, 30, 75)
        t.tap(BUTTON)
        t.tap("Hide button")
        self.assertIsNone(t.see(BUTTON))
        t.type("/ls button")
        self.assertIsNotNone(t.see(BUTTON))
        t.type("/ls reset")
        self.assertIsNotNone(t.see(BUTTON))
        self.assertIsNone(t.see(GUIDE))


class AlchemyRun(Case):
    """A level 7 night elf who knows nothing, from /ls to a trained Journeyman, doing only what the guide says."""

    def step(self, name, top=(), bottom=(), page="overview", hidden=()):
        for frame, *words in top:
            self.says(frame, *words)
        self.steps.append({"name": name, "page": page, "says": list(bottom), "not": list(hidden)})
        if OUT:
            stem = "%02d-%s" % (len(self.steps), name)
            self.t.draw(Path(OUT) / (stem + "-top.png"))
            log = self.t.log()
            (Path(OUT) / (stem + ".log")).write_text("\n".join(log[self.sent:]) + "\n", encoding="utf-8")
            self.sent = len(log)

    def test_from_ls_to_journeyman(self):
        self.steps, self.sent = [], 0
        if OUT:
            Path(OUT).mkdir(parents=True, exist_ok=True)
        t = self.thor()
        self.step("logged-in", [(CARD, "Choose a profession")])
        t.type("/ls")
        self.step("picker", [(PICKER, "Not learned yet")])
        t.tap("Alchemy")
        self.step("chose-alchemy", [(CARD, "START HERE", "Learn Alchemy")], hidden=["Alchemy"])
        t.tap("Show the way")
        self.step("on-the-way", [(ARROW, "Cyndra Kindwhisper")])
        t.g.GO(1438, "Teldrassil", 0.576, 0.606)
        t.wait(1)
        self.assertIsNone(t.see(ARROW), "arrived, and the arrow is still up")
        t.learn(ALCHEMY)
        self.step("learned", [(CARD, "ON THE BOTTOM SCREEN", "Alchemy guide")], ["Alchemy", "1 / 75"])
        t.tap("Got it")

        g = self.learn_step()
        t.open(ALCHEMY)
        g = t.guide()
        self.assertEqual((g["prof"], g["skill"]), ("Alchemy", 1))
        self.step("guide", bottom=["LevelSmith", g["step"]["name"], "Craft %d more" % g["step"]["n"], "Silverleaf", "0/%d" % g["mats"][0]["need"]],
                  page="guide")

        crafts = self.craft_to(75)
        self.assertLess(crafts, 130, "far more crafts than a point each and some bad luck")
        g = t.guide()
        self.assertNotIn("n", g["step"], "still says to craft at the cap")
        self.assertIn("train Journeyman first (level 10)", g["step"]["alt"])
        self.step("cap-75-too-low-a-level", bottom=["75 / 75", "At the skill cap", "level 10"], page="guide", hidden=["Craft "])

        t.g.ME.level = 10
        t.g.FIRE("PLAYER_LEVEL_UP", 10)
        t.wait(2)
        self.assertEqual(t.guide()["train"]["st"], "ready")
        self.step("cap-75-ready-to-train", bottom=["75 / 75", "At the skill cap", t.guide()["train"]["who"].split()[0]],
                  page="guide", hidden=["Craft "])

        t.learn(ALCHEMY, 75, 150)
        self.learn_step()
        g = t.guide()
        self.assertGreater(g["step"]["n"], 0)
        self.step("journeyman", bottom=["75 / 150", g["step"]["name"], "Craft %d more" % g["step"]["n"]], page="guide", hidden=["At the skill cap"])
        self.craft_to(90)
        if OUT:
            (Path(OUT) / "steps.json").write_text(json.dumps({"profession": ALCHEMY, "steps": self.steps}, indent=1), encoding="utf-8")

    def learn_step(self):
        """What the trainer teaches for the step the guide is on."""
        t = self.t
        g = t.guide()
        if g["step"].get("rid"):
            t.g.KNOW(g["step"]["rid"])
            t.g.FIRE("TRADE_SKILL_LIST_UPDATE")
            t.wait(2)
        return t.guide()

    def craft_to(self, skill):
        """Buys what the guide lists and crafts what it says, until [skill]."""
        t, crafts = self.t, 0
        for _ in range(60):
            g = self.learn_step()
            if g["skill"] >= skill:
                return crafts
            s = g["step"]
            self.assertTrue(s.get("n"), "the guide stopped at %s: %s" % (g["skill"], s))
            for m in g["mats"]:
                if m["need"] > m["have"]:
                    t.g.GIVE(m["id"], m["need"] - m["have"])
            made = t.g.CRAFT(s["rid"], min(s["n"], 5))
            self.assertGreater(made, 0, "the guide's own materials weren't enough for " + s["name"])
            crafts += made
            t.wait(2)
        self.fail("never reached %d: %s" % (skill, t.guide()))


if __name__ == "__main__":
    unittest.main()
