"""The shopping list while you craft: a part you make yourself is never bought, and the cost only rises for a reason (Tyler, 2026-12-31)."""
import json
import unittest

from desktop import ROOT, Desktop
from test_desktop import LINES

RECIPES = {int(k): v for k, v in json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"].items()}
POWDER, BOLTS, COPPER, STONE = 4357, 4359, 2840, 2835


def start(prof, skill, cap, prices=None, **k):
    d = Desktop(saved='LevelSmithDB={welcomed="x",newsSeen="1.48.0"}', level=60, money=10**7,
                prices=prices or {i: 100 + i * 37 % 900 for r in RECIPES.values() for i in map(int, r["m"])} | {POWDER: 5, BOLTS: 5}, **k)
    train(d, prof, skill, cap)
    d.open(LINES[prof]); d.wait(1)
    return d


def train(d, prof, skill, cap):
    for k, r in RECIPES.items():
        if r["prof"] == prof and r.get("learn") is not None and r["learn"] <= skill:
            d.g.KNOW(k)
    d.learn(LINES[prof], skill, cap)


class Cost(unittest.TestCase):
    def test_it_never_rises_while_crafts_give_their_points(self):
        for prof, span, lo, hi, cap in (("engineering", 1, 1, 75, 75), ("tailoring", 2, 75, 150, 150), ("blacksmithing", 3, 150, 225, 225)):
            with self.subTest(prof):
                d = start(prof, lo, cap)
                for e in d.LS.ShopRange(span)[0].values():
                    d.g.GIVE(e.id, e.missing)
                for skill in range(lo, hi):
                    s = d.LS.GetState().step
                    r = RECIPES[s.spell]
                    for m, n in r["m"].items():
                        self.assertGreaterEqual(d.LS.Have(int(m)), n, f"{skill} {s.name}: {m}")
                        d.g.GIVE(int(m), -n)
                    if r.get("makes"):
                        d.g.GIVE(*r["makes"])
                    if skill + 1 < hi:
                        train(d, prof, skill + 1, cap); d.wait(0.1)
                        self.assertEqual([(e.name, e.missing) for e in d.LS.ShopRange(span)[0].values()], [], skill + 1)
                self.assertEqual(d.errors, [])

    def test_parts_you_make_are_listed_as_their_materials(self):
        d = start("engineering", 60, 75)
        rows = {e.id: e for e in d.LS.ShopRange(1)[0].values()}
        self.assertNotIn(POWDER, rows); self.assertNotIn(BOLTS, rows)
        self.assertIn(STONE, rows)
        self.assertEqual([g.name for g in rows[COPPER].goes.values()], ["Rough Copper Bomb", "Handful of Copper Bolts"])

    def test_stones_a_later_step_makes_itself_do_not_turn_the_rest_into_shopping(self):
        d = start("blacksmithing", 205, 225)
        rows = {e.id: e.missing for e in d.LS.ShopRange(3)[0].values()}
        self.assertNotIn(7966, rows); self.assertIn(7912, rows)

    def test_leather_beyond_the_scraps_step_is_bought(self):
        d = start("leatherworking", 60, 75)
        rows = {e.id: e.missing for e in d.LS.ShopRange(1)[0].values()}
        self.assertIn(2318, rows); self.assertNotIn(2934, rows)

    def test_the_card_stays_on_a_part_until_there_is_enough(self):
        d = start("engineering", 36, 75)
        d.g.GIVE(POWDER, 40)
        s = d.LS.GetState().step
        self.assertEqual((s.name, s.craftsLeft, s.holdFor), ("Rough Blasting Powder", 16, "Rough Copper Bomb"))
        d.g.GIVE(POWDER, 16)
        self.assertEqual(d.LS.GetState().step.name, "Handful of Copper Bolts")

    def test_the_page_says_why_it_went_up(self):
        d = start("engineering", 36, 75)
        d.g.GIVE(COPPER, 20)
        d.LS.OpenPage("shop"); d.LS.ShopUpdate()
        self.assertNotIn("more than before", d.see("LevelSmithShopFrame"))
        d.g.GIVE(COPPER, -5); d.LS.ShopUpdate()
        self.assertIn("more than before: some crafts gave no skill point", d.see("LevelSmithShopFrame"))

    def test_a_few_pieces_at_a_vendor_are_no_source(self):
        d = start("engineering", 1, 75)
        d.lua.execute("LS_STOCK = %s" % '{ { 4357, 16, 3 }, { 2880, 100, -1 }, { 2835, 7, -1 } }')
        d.lua.execute("""GetMerchantNumItems = function() return #LS_STOCK end
          GetMerchantItemID = function(i) return LS_STOCK[i][1] end
          C_MerchantFrame = C_MerchantFrame or {}
          C_MerchantFrame.GetItemInfo = function(i) return { price = LS_STOCK[i][2], stackCount = 1, numAvailable = LS_STOCK[i][3], hasExtendedCost = false } end
          C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, 7, 0 end""")
        d.LS.LearnMerchant()
        self.assertFalse(d.LS.IsVendorItem(POWDER))
        self.assertTrue(d.LS.IsVendorItem(STONE))

    def test_what_older_versions_remembered_from_such_a_vendor_is_ignored(self):
        d = start("engineering", 1, 75)
        d.lua.execute('LevelSmithDB.vendor = { [4357] = 16, [2880] = 90 }')
        self.assertFalse(d.LS.IsVendorItem(POWDER)); self.assertEqual(d.LS.VendorPrice(2880), 90)


if __name__ == "__main__":
    unittest.main()
