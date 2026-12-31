"""LevelSmith's own auction prices (Scan.lua), against a stand-in auction house."""
import unittest

from desktop import Desktop

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.48.0" }'
# An auction house: OFFERS[item] = { { amount, price each }, ... }, cheapest first. Answers come 0.2 seconds later; MUTE = no answers at all.
HOUSE = """
OFFERS, ASKS, DEEP, MUTE, MOST = {}, 0, 0, false, 0
AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
AuctionHouseFrame:SetSize(800, 538); AuctionHouseFrame:SetPoint("LEFT", UIParent, "LEFT", 20, 80)
local results, com = {}, {}
C_AuctionHouse = {
  MakeItemKey = function(id, level) return { itemID = id, itemLevel = level or 0, itemSuffix = 0, battlePetSpeciesID = 0 } end,
  IsThrottledMessageSystemReady = function() return not BUSY end,
  SearchForItemKeys = function(keys, sorts)
    ASKS = ASKS + 1; MOST = math.max(MOST, #keys)
    assert(#keys <= 100, "too many at once"); assert(type(sorts) == "table")
    if MUTE then return end
    BUSY = true
    C_Timer.After(0.2, function()
      BUSY = false; results = {}
      for _, k in ipairs(keys) do
        local o = OFFERS[k.itemID]
        if o and k.itemLevel == 0 then results[#results + 1] = { itemKey = k, totalQuantity = o[1][1], minPrice = o[1][2] } end
      end
      FIRE("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    end)
  end,
  GetBrowseResults = function() return results end,
  HasFullBrowseResults = function() return true end,
  RequestMoreBrowseResults = function() end,
  SendSearchQuery = function(key)
    DEEP = DEEP + 1
    if MUTE then return end
    C_Timer.After(0.1, function() FIRE("COMMODITY_SEARCH_RESULTS_UPDATED", key.itemID) end)
  end,
  GetNumCommoditySearchResults = function(id) return OFFERS[id] and #OFFERS[id] or 0 end,
  GetCommoditySearchResultInfo = function(id, i) local o = OFFERS[id][i]; return { itemID = id, quantity = o[1], unitPrice = o[2] } end,
}
"""
PEACE, SILVER, EARTH = 2447, 765, 2449


class Scan(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, offers, skill=1, prices=None, locale=None, saved=SAVED):
        d = self.d = Desktop(saved=saved, level=20, money=100000, prices=prices, locale=locale)
        d.know("alchemy", skill)
        d.learn(171, skill, 75)
        d.open(171)
        d.g.ProfessionsFrame.Hide(d.g.ProfessionsFrame)
        d.lua.execute(HOUSE)
        for id, o in offers.items():
            d.lua.execute("OFFERS[%d] = { %s }" % (id, ", ".join("{ %d, %d }" % x for x in o)))
        self.open()
        return d

    def open(self):
        d = self.d
        d.g.AuctionHouseFrame.Show(d.g.AuctionHouseFrame)
        d.g.FIRE("AUCTION_HOUSE_SHOW")
        d.wait(1)

    def click(self):
        F = self.d.LS.scanFrame
        F.go._.scripts.OnClick(F.go)

    def note(self):
        return self.d.LS.scanFrame.note.GetText(self.d.LS.scanFrame.note)

    def test_asks_only_on_a_click_and_fills_the_prices(self):
        d = self.at({PEACE: [(500, 40)], SILVER: [(500, 30)]})
        self.assertTrue(d.LS.scanFrame.IsShown(d.LS.scanFrame))
        self.assertEqual(d.g.ASKS, 0)
        self.assertIsNone(d.LS.AuctionPrice(PEACE))
        self.click()
        d.wait(60)
        self.assertGreater(d.g.ASKS, 0)
        self.assertLessEqual(d.g.MOST, 100)
        self.assertEqual(d.LS.AuctionPrice(PEACE), 40)
        self.assertEqual(d.LS.PriceSource(), "LevelSmith")
        self.assertIn("Found 2 prices.", self.note())
        self.assertEqual(d.LS.OwnPriceDays(), 0)

    def test_price_is_for_the_amount_you_need(self):
        d = self.at({PEACE: [(1, 5), (1000, 50)]})
        self.click()
        d.wait(60)
        self.assertGreater(d.g.DEEP, 0)
        self.assertGreater(d.LS.AuctionPrice(PEACE), 40)

    def test_gives_up_when_nothing_answers(self):
        d = self.at({PEACE: [(5, 40)]})
        d.g.MUTE = True
        self.click()
        d.wait(60)
        self.assertEqual(d.g.ASKS, 3)
        self.assertIn("stopped answering", self.note())
        self.assertIsNone(d.LS.ScanShare())

    def test_closing_the_house_stops_it(self):
        d = self.at({PEACE: [(5, 40)]})
        self.click()
        d.wait(0.5)
        d.g.FIRE("AUCTION_HOUSE_CLOSED")
        asked = d.g.ASKS
        d.wait(30)
        self.assertEqual(d.g.ASKS, asked)
        self.assertFalse(d.LS.scanFrame.IsShown(d.LS.scanFrame))
        self.assertEqual(d.LS.AuctionPrice(PEACE), 40)

    def test_old_prices_are_dropped(self):
        d = self.at({PEACE: [(500, 40)]})
        self.click()
        d.wait(60)
        for b in d.LS.DB().ah.values():
            b.d[PEACE] = b.d[PEACE] - 15
        self.assertIsNone(d.LS.AuctionPrice(PEACE))

    def test_other_price_addons_come_first(self):
        d = self.at({PEACE: [(500, 40)]}, prices={PEACE: 70})
        self.assertFalse(d.LS.scanFrame.IsShown(d.LS.scanFrame))
        self.assertEqual(d.LS.AuctionPrice(PEACE), 70)

    def test_says_when_a_material_is_cheap(self):
        d = self.at({PEACE: [(500, 100)]}, prices={PEACE: 100})
        for b in d.LS.DB().ah.values():
            day = int(b.h[PEACE].split(":")[0])
            b.h[PEACE] = ",".join("%d:%d" % (day - i, 300) for i in (4, 3, 2)) + ",%d:100" % day
        self.assertEqual(d.LS.UsualPrice(PEACE), 300)
        buys = list(d.LS.GoodBuys().values())
        self.assertEqual([b.id for b in buys], [PEACE])
        d.g.FIRE("AUCTION_HOUSE_CLOSED")
        self.open()
        F = d.LS.scanFrame
        self.assertTrue(F.IsShown(F))
        self.assertFalse(F.go.IsShown(F.go))
        self.assertIn("67%", F.rows[1].cost.GetText(F.rows[1].cost))

    def test_no_advice_from_few_days(self):
        d = self.at({}, prices={PEACE: 100})
        self.assertIsNone(d.LS.UsualPrice(PEACE))
        self.assertEqual(len(list(d.LS.GoodBuys().values())), 0)


if __name__ == "__main__":
    unittest.main()
