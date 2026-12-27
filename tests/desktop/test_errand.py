"""Errands (Errand.lua, Vendors.lua): a click on a material leads to the vendor who sells it, or else to the auction house."""
import unittest

import test_journey
from test_desktop import Desktop

FLOUR, HOT, CLAM, VIAL = 30817, 2692, 5503, 3371


class Errand(unittest.TestCase):
    move, lines = test_journey.Journey.move, test_journey.Journey.lines

    def start(self, **me):
        me = {"level": 30, "side": "Alliance", "map": 1453, "x": 0.60, "y": 0.60, **me}
        self.d = Desktop(saved=test_journey.SAVED, **me)
        self.d.learn(185, 130, 150)
        self.d.open(185)
        self.d.wait(1)
        return self.d

    def tearDown(self):
        self.assertEqual(self.d.errors, [])
        self.assertIsNone(self.d.LS.walkError)

    def test_vendor(self):
        d = self.start()
        d.LS.GoBuy(HOT, 10)
        d.wait(9)
        self.assertEqual((d.LS.navTarget.name, d.LS.navTarget.zone), ("Edna Mullby", "Stormwind City"))
        self.assertEqual(d.LS.navTarget.title, "Buy Hot Spices")
        d.LS.GoBuy(HOT, 10)                                                           # the same click again stops it
        d.wait(9)
        self.assertIsNone(d.LS.navTarget)

    def test_auction_house(self):
        d = self.start()
        d.LS.GoBuy(CLAM, 10)
        d.wait(9)
        self.assertEqual((d.LS.navTarget.zone, d.LS.navTarget.x), ("Stormwind City", 61.1))
        d.g.FIRE("MERCHANT_SHOW")
        self.assertIsNotNone(d.LS.navTarget)
        d.g.FIRE("AUCTION_HOUSE_SHOW")                                                  # there
        self.assertIsNone(d.LS.navTarget)

    def test_own_side(self):
        d = self.start(side="Horde", map=1454, x=0.5, y=0.6)
        for id in d.LS.VENDOR_ITEMS:
            for v in d.LS.Sellers(id).values():
                self.assertIn(v.side, ("horde", "both"))
        d.LS.GoBuy(CLAM, 1)
        d.wait(9)
        self.assertEqual(d.LS.navTarget.name, "Auctioneer Wabang")

    def test_far_vendor_is_a_choice(self):
        """In Gadgetzan nobody sells Hot Spices: the goblins' auction house next door comes first, the vendor in Ratchet second."""
        d = self.start(map=1446, x=0.52, y=0.28)
        d.LS.GoBuy(HOT, 10)
        d.wait(9)
        self.assertIsNone(d.LS.navTarget)
        rows = d.g.LevelSmithChoice.rows
        self.assertEqual([rows[i].name.GetText(rows[i].name) for i in (1, 2)], ["Goblin auction house, Gadgetzan, Tanaris", "Ranik, The Barrens"])
        d.tap("Ranik, The Barrens")
        self.assertEqual(d.LS.navTarget.name, "Ranik")
        self.assertFalse(d.g.LevelSmithChoice.IsShown(d.g.LevelSmithChoice))

    def test_learned_vendor(self):
        d = self.start()
        d.lua.execute("""UnitName = function() return "Someone" end
            GetMerchantNumItems = function() return 2 end
            GetMerchantItemID = function(i) return ({ 2692, 5503 })[i] end
            GetMerchantItemInfo = function() return "x", 1, 40, 1, -1 end""")
        d.g.FIRE("MERCHANT_SHOW")
        self.assertIn("Someone", [v.name for v in d.LS.Sellers(HOT).values()])
        self.assertEqual(len(d.LS.Sellers(CLAM)), 0)                                  # not a vendor's usual goods

    def test_tooltip(self):
        d = self.start()
        d.LS.ShowMore("shop")
        frame = d.g.LevelSmithShopFrame
        row = next(r for r in frame.rows.values() if r.itemID and r.IsShown(r))
        row.GetScript(row, "OnEnter")(row)
        text = lambda: " ".join(str(t) for t in d.g.GameTooltip._.lines.values())
        self.assertIn("Click: the way to the nearest", text())
        d.g.GameTooltip.ClearLines(d.g.GameTooltip)
        d.wait(9)
        self.assertRegex(text(), r"Click: the way to .*about \d+ min\)")

    def test_data(self):
        d = self.start()
        for v in list(d.LS.VENDORS.values()) + list(d.LS.AUCTIONS.values()):
            self.assertIn(v.map, range(1411, 1459))
            self.assertTrue(0 < v.x < 100 and 0 < v.y < 100, v.name)
        for v in d.LS.VENDORS.values():
            for id in v.goods:
                self.assertIsInstance(id, int)


if __name__ == "__main__":
    unittest.main()
