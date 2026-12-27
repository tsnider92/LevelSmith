"""The Gear page (Gear.lua), in the stand-in for the game: what the professions of a character and its alts can make."""
import json
import re
import unittest

from desktop import ROOT
from test_alts import BELT, BELT_ITEM, ITEMS, OLD, VEST, Account, item, recipe

DATA = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]
STAMINA = 7457                                                       # Enchant Bracer - Minor Stamina
CHEST = next(int(k) for k, r in DATA.items() if r["name"] == "Enchant Chest - Minor Intellect" or r["name"] == "Enchant Chest - Lesser Intellect")
WAND, WAND_ITEM = recipe("Lesser Magic Wand")
SCOPE, SCOPE_ITEM = recipe("Crude Scope")
BRACER, ROBE, BOW = 900011, 900012, 900013
GEAR = {**ITEMS, BRACER: item("WRIST", 4, 1, ARMOR=5), ROBE: item("ROBE", 4, 1, ARMOR=9), BOW: item("RANGED", 2, 2, DPS=4),
        WAND_ITEM: item("RANGEDRIGHT", 2, 19, level=5, DPS=12)}


class Gear(unittest.TestCase):
    def setUp(self):
        self.a = Account(GEAR)

    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def play(self, *who, **k):
        self.d = self.a.play(*who, **k)
        return self.d

    def also(self, prof, line, *knows, skill=60):
        for r in knows:
            self.d.g.KNOW(r)
        self.d.learn(line, skill, 75)
        self.d.open(line)
        self.d.wait(2)

    def page(self):
        self.d.g.CLOSE()
        self.d.wait(1)
        self.d.LS.gearFrame.Hide(self.d.LS.gearFrame)
        self.d.type("/ls gear")
        return self.d.see("LevelSmithGearFrame")

    def test_every_profession_with_its_window_closed(self):
        self.play("Cara", "Mage", 20, prof="tailoring", knows=[BELT], wears={9: BRACER, 5: ROBE})
        self.also("enchanting", 333, STAMINA, WAND)
        text = self.page()
        for name in ("Linen Belt", "Lesser Magic Wand", "Enchant Bracer - Minor Stamina"):
            self.assertIn(name, text)
        self.assertIn("CRAFT FOR YOURSELF", text)
        self.assertIn("ENCHANT YOUR GEAR", text)

    def test_only_enchants_you_know(self):
        self.play("Cara", "Mage", 40, prof="enchanting", knows=[STAMINA], wears={9: BRACER, 5: ROBE})
        for guide in ("enchanting", "tailoring", "alchemy"):
            self.d.type("/ls prof " + guide)
            self.assertEqual(re.findall(r"Enchant \w+ - [\w ]+", self.page()), ["Enchant Bracer - Minor Stamina"])
        self.assertNotIn("ask", self.d.see("LevelSmithGearFrame"))

    def test_no_enchants_without_an_enchanter(self):
        self.play("Cara", "Mage", 40, prof="tailoring", knows=[BELT], wears={9: BRACER, 5: ROBE})
        text = self.page()
        self.assertNotIn("Enchant", text)
        self.assertNotIn("ENCHANT", text)

    def test_a_profession_not_read_yet(self):
        d = self.play("Cara", "Mage", 20)
        d.learn(333, 60, 75)
        d.g.KNOW(STAMINA)
        self.assertIn("Click your professions above once", self.page())
        b = d.LS.gearFrame.crafts[1]
        b._.scripts.OnClick(b)
        d.wait(2)
        self.assertNotIn("Click your professions above once", d.see("LevelSmithGearFrame"))

    def test_an_enchanter_saved_by_an_older_version(self):
        d = self.play("Cara", "Mage", 20, prof="enchanting", knows=[STAMINA], wears={9: BRACER})
        d.LS.CharDB().enchants = None
        self.assertIn("read the recipes you know", self.page())

    def test_materials(self):
        d = self.play("Cara", "Mage", 20, prof="tailoring", knows=[BELT])
        self.assertIn("needs materials", self.page())
        self.assertRegex(d.LS.gearFrame.rows[1].tip2, r"You still need: \d+ ")
        for i, n in DATA[str(BELT)]["m"].items():
            d.g.GIVE(int(i), n)
        self.assertIn("can make now", self.page())
        d.g.GIVE(BELT_ITEM, 1)
        self.assertIn("you have one", self.page())

    def test_click_opens_the_right_window(self):
        d = self.play("Cara", "Mage", 20, prof="tailoring", knows=[BELT])
        self.also("alchemy", 171)
        self.page()
        d.lua.execute("SHOWN = nil; LevelSmithTestOpen = C_TradeSkillUI.OpenRecipe; C_TradeSkillUI.OpenRecipe = function(id) SHOWN = id end")
        r = d.LS.gearFrame.rows[1]
        r._.scripts.OnClick(r)
        d.wait(2)
        self.assertEqual(d.g.SHOWN, BELT)
        self.assertEqual(d.LS.prof, "tailoring")

    def test_alts_both_ways(self):
        self.a.leave(self.play("Bob", "Mage", 23, wears={6: OLD}))
        self.a.leave(self.play("Grim", "Warrior", 23, prof="blacksmithing", knows=[VEST]))
        self.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])
        self.assertIn("Send to Bob (Mage 23)", self.page())
        self.a.leave(self.d)
        self.play("Tank", "Paladin", 20)
        text = self.page()
        self.assertIn("Craft on Grim", text)
        self.assertIn("Craft on Cara", text)

    def test_a_soulbound_item_or_an_enchant_is_not_for_alts(self):
        self.a = Account({**GEAR, BELT_ITEM: {**GEAR[BELT_ITEM], "bind": 1}})
        self.a.leave(self.play("Bob", "Mage", 23, wears={6: OLD, 9: BRACER}))
        self.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])
        self.also("enchanting", 333, STAMINA)
        text = self.page()
        self.assertIn("Linen Belt", text)
        self.assertNotIn("Bob", text)

    def test_a_scope_for_a_hunter(self):
        d = self.play("Hank", "Hunter", 20, prof="engineering", knows=[SCOPE], wears={18: BOW})
        self.assertIn("Crude Scope", self.page())
        d.lua.execute('WORN[18] = nil')
        d.wait(1)
        self.assertNotIn("Crude Scope", self.page())

    def test_the_games_language(self):
        self.play("Cara", "Mage", 20, prof="enchanting", knows=[STAMINA], wears={9: BRACER}, locale="deDE")
        self.assertIn("Armschiene", self.page())

    def test_every_enchant_is_one_the_advisor_knows_by_name(self):
        d = self.play("Cara", "Mage", 20)
        known = {(w, e[1]) for w, l in d.LS.ENCHANTS.items() for e in l.values()}
        mine = {(e[1], e[2]) for e in d.LS.ENCHANTOF.values()}
        self.assertEqual(mine, {tuple(re.match(r"Enchant (.+?) - (.+)$", r["name"]).groups()) for r in DATA.values()
                                if r["prof"] == "enchanting" and r["name"].startswith("Enchant ") and " - " in r["name"]})
        self.assertLess(len(mine - known), 12, mine - known)

    def test_the_fullest_page_fits(self):
        self.a.leave(self.play("Grim", "Warrior", 60, prof="blacksmithing", knows=[VEST]))
        for i in range(3):
            self.a.leave(self.play("Bob%d" % i, "Mage", 23, wears={6: OLD}))
        self.play("Cara", "Paladin", 20, prof="tailoring", knows=[BELT], wears={9: BRACER, 5: ROBE})
        self.also("enchanting", 333, STAMINA, CHEST)
        self.page()
        F = self.d.LS.gearFrame
        for r in F.rows.values():
            r.Show(r)
        self.assertLess(F.GetHeight(F) + 38 * (12 - sum(1 for r in F.rows.values() if r.rid or r.tipTitle)), 730)


if __name__ == "__main__":
    unittest.main()
