"""The craft card holds to the plan you shopped for (Plan.lua): Engineering from 1 to 150, buying what the list says and crafting what the card says."""
import json
import random
import unittest

from desktop import ROOT, Desktop
from test_desktop import LINES

GAME = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
RECIPES = {int(k): v for k, v in GAME["recipes"].items()}
ROUTE = ["Rough Blasting Powder", "Handful of Copper Bolts", "Arclight Spanner", "Rough Copper Bomb", "Coarse Blasting Powder", "Coarse Dynamite",
         "Silver Contact", "Bronze Tube", "Standard Scope", "Whirring Bronze Gizmo"]


class Plan(unittest.TestCase):
    def run_to_150(self, seed, saved=""):
        random.seed(seed)
        prices = {int(i): 100 + (int(i) * 37) % 900 for i in GAME["items"]}
        d = Desktop(saved='LevelSmithDB={welcomed="x",newsSeen="1.48.0"%s}' % saved, level=20, prices=prices, money=10**7)
        skill, cap, seen, plans, offers = 1, 75, [], set(), 0
        def learn():
            for k, r in RECIPES.items():
                if r["prof"] == "engineering" and r.get("learn") is not None and r["learn"] <= skill:
                    d.g.KNOW(k)
        learn(); d.learn(LINES["engineering"], skill, cap); d.open(LINES["engineering"]); d.wait(1)
        for i, top in ((1, 75), (2, 150)):
            for e in d.LS.ShopRange(i)[0].values():
                d.g.GIVE(e.id, e.missing)
            while skill < top:
                s = d.LS.GetState().step
                if s.name not in seen:
                    seen.append(s.name)
                plans.add(s.plan); offers += bool(s.cheaper)
                r = RECIPES[s.spell]
                for m, n in r["m"].items():
                    d.g.GIVE(int(m), -min(n, d.LS.Have(int(m))))
                if r.get("makes"):
                    d.g.GIVE(*(r["makes"] + [1])[:2])
                if random.random() < (1 if skill < r["yellow"] else max(0.05, (r["grey"] - skill) / (r["grey"] - r["yellow"]))):
                    skill += 1
                    cap = 150 if skill >= 75 else 75
                    learn(); d.learn(LINES["engineering"], skill, cap); d.open(LINES["engineering"])
                d.LS.recipeNews = (d.LS.recipeNews or 0) + 1
                d.wait(0.1)
        self.assertEqual(d.errors, [])
        self.assertIsNone(d.LS.lastError)
        return seen, plans, offers

    def test_the_card_never_leaves_the_list_you_bought(self):
        for seed in (1, 2):
            seen, plans, offers = self.run_to_150(seed)
            self.assertEqual(seen, ROUTE)
            self.assertIn("Later crafts on your route use what this makes, so your list counts on it.", plans)
            print(plans, offers) if __name__ == "__main__" else None


if __name__ == "__main__":
    unittest.main()
