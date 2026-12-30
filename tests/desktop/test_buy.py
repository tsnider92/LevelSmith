"""Buying materials at the open vendor (Buy.lua), in the stand-in for the game."""
import unittest

from desktop import Desktop

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.43.0" }'
VIAL, SILVERLEAF, SPRING = 3371, 765, 159
# A vendor: each slot is { item, price of a lot, lot, stock (-1 = no limit), wants more than gold, stack }. Goods arrive half a second later.
VENDOR = """
STOCK, SPENT, CALLS = {}, 0, {}
MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent)
MerchantFrame:SetSize(336, 447); MerchantFrame:SetPoint("LEFT", UIParent, "LEFT", 20, 80)
GetMerchantNumItems = function() return #STOCK end
GetMerchantItemID = function(i) return STOCK[i] and STOCK[i][1] end
GetMerchantItemMaxStack = function(i) return STOCK[i][6] or 20 end
C_MerchantFrame = { GetItemInfo = function(i) local s = STOCK[i]; return s and { name = "x", price = s[2], stackCount = s[3], numAvailable = s[4], hasExtendedCost = s[5] or false } end }
BuyMerchantItem = function(i, n)
  local s = STOCK[i]
  CALLS[#CALLS + 1] = { i, n }
  assert(n % s[3] == 0 and n <= (s[6] or 20), "a whole number of lots, a stack at most")
  if LOST then return end
  SPENT = SPENT + n / s[3] * s[2]
  C_Timer.After(0.5, function() ME.bags[s[1]] = (ME.bags[s[1]] or 0) + n; ME.money = ME.money - n / s[3] * s[2]; FIRE("BAG_UPDATE_DELAYED"); FIRE("PLAYER_MONEY") end)
end
"""


class Buy(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def at(self, stock, skill=1, money=100000, prices=None, locale=None, prof=("alchemy", 171)):
        d = self.d = Desktop(saved=SAVED, level=20, money=money, prices=prices, locale=locale)
        d.know(prof[0], skill)
        d.learn(prof[1], skill, 75)
        d.open(prof[1])
        d.g.ProfessionsFrame.Hide(d.g.ProfessionsFrame)
        d.lua.execute(VENDOR)
        for s in stock:
            d.lua.execute("STOCK[#STOCK + 1] = { %s }" % ", ".join(str(x).lower() for x in s))
        d.g.MerchantFrame.Show(d.g.MerchantFrame)
        d.g.FIRE("MERCHANT_SHOW")
        d.wait(1)
        return d

    def rows(self):
        return {r.id: r for r in self.d.LS.buyFrame.plan.rows.values()}

    def have(self, id):
        return self.d.g.C_Item.GetItemCount(id)

    def click(self):
        F = self.d.LS.buyFrame
        F.go._.scripts.OnClick(F.go)

    def test_shows_first_and_buys_on_a_click(self):
        d = self.at([(VIAL, 20, 5, -1)])
        row = self.rows()[VIAL]
        self.assertEqual(row.buy % 5, 0)
        self.assertGreaterEqual(row.buy, row.need)
        self.assertLess(row.buy - row.need, 5)
        self.assertIn("Empty Vial", d.see("LevelSmithBuy"))
        d.wait(5)
        self.assertEqual(d.g.SPENT, 0)                                    # nothing without a click
        before, total, want = self.have(VIAL), d.LS.buyFrame.plan.total, row.buy
        self.click()
        self.click()                                                      # a second click while it's on its way
        d.wait(8)
        self.click()
        d.wait(8)
        self.assertEqual(d.g.SPENT, total)
        self.assertEqual(self.have(VIAL), before + want)
        self.assertIn("Nothing left to buy here", d.see("LevelSmithBuy"))

    def test_only_what_the_route_needs_for_gold(self):
        d = self.at([(VIAL, 20, 5, -1, True), (2320, 10, 1, -1)])
        self.assertIsNone(d.see("LevelSmithBuy"))

    def test_gold_stock_and_bags(self):
        d = self.at([(VIAL, 20, 5, -1)], money=25)
        self.assertEqual((self.rows()[VIAL].buy, d.LS.buyFrame.plan.total, d.LS.buyFrame.plan.stop), (5, 20, "gold"))
        d = self.at([(VIAL, 20, 1, 3)])
        self.assertEqual((self.rows()[VIAL].buy, self.rows()[VIAL].limited), (3, True))
        d.lua.execute("C_Container.GetContainerNumFreeSlots = function() return 0, 0 end; FIRE('BAG_UPDATE_DELAYED')")
        d.wait(1)
        self.assertEqual((self.rows()[VIAL].buy, d.LS.buyFrame.plan.stop), (0, "bags"))

    def test_leave_one_out_and_cheaper_at_auction(self):
        d = self.at([(VIAL, 100, 1, -1), (SILVERLEAF, 100, 1, -1)], prices={SILVERLEAF: 5, VIAL: 500})
        r = self.rows()
        self.assertEqual((r[VIAL].off, r[SILVERLEAF].off, r[SILVERLEAF].buy), (False, True, 0))
        F = d.LS.buyFrame
        for b in F.rows.values():
            if b.r:
                b._.scripts.OnClick(b)
        r = self.rows()
        self.assertEqual((r[VIAL].buy, r[SILVERLEAF].off), (0, False))
        self.assertGreater(r[SILVERLEAF].buy, 0)

    def test_scope(self):
        d = self.at([(VIAL, 20, 1, -1)])
        step = self.rows()[VIAL].need
        d.LS.buyFrame.pick["items"][2]._.scripts.OnClick(d.LS.buyFrame.pick["items"][2])
        self.assertGreater(self.rows()[VIAL].need, step)
        self.assertEqual(d.LS.buyFrame.plan.to, 75)

    def test_price_that_goes_up_isnt_paid(self):
        d = self.at([(VIAL, 20, 1, -1, False, 5)])
        self.click()
        d.lua.execute("STOCK[1][2] = 900")
        d.wait(12)
        self.assertLessEqual(len(d.g.CALLS), 1)

    def test_stops_when_it_costs_more_than_shown(self):
        d = self.at([(VIAL, 20, 1, -1, False, 2)])
        d.lua.execute("local buy = BuyMerchantItem; BuyMerchantItem = function(i, n) buy(i, n); ME.money = ME.money - 500 end")
        self.click()
        d.wait(8)
        self.assertEqual(len(d.g.CALLS), 1)

    def test_lost_goods_and_walking_away(self):
        d = self.at([(VIAL, 20, 1, -1)])
        d.lua.execute("LOST = true")
        self.click()
        d.wait(15)
        self.assertIn("Not everything arrived", " ".join(str(x) for x in d.g.CHAT.values()))
        self.click()
        n = len(d.g.CALLS)
        d.g.FIRE("MERCHANT_CLOSED")
        d.wait(8)
        self.assertLessEqual(len(d.g.CALLS), n)
        self.assertIsNone(d.see("LevelSmithBuy"))

    def test_close_until_the_next_vendor(self):
        d = self.at([(VIAL, 20, 1, -1)])
        d.LS.buyFrame.close._.scripts.OnClick(d.LS.buyFrame.close)
        d.g.FIRE("BAG_UPDATE_DELAYED")
        d.wait(1)
        self.assertIsNone(d.see("LevelSmithBuy"))
        d.g.FIRE("MERCHANT_SHOW")
        d.wait(1)
        self.assertIsNotNone(d.see("LevelSmithBuy"))


if __name__ == "__main__":
    unittest.main()
