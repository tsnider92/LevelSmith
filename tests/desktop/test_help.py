"""The report box (Report.lua), quiet chat (Quiet.lua), prices from TradeSkillMaster (Prices.lua) and how often What's new shows."""
import unittest

from desktop import Desktop

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.46.0" }'
TSM = """ASKED = 0
TSM_API = { GetCustomPriceValue = function(src, item)
  ASKED = ASKED + 1
  if item == "i:765" then return src == "DBMinBuyout" and 42 or 99 end
  if item == "i:2447" then return src == "DBMarket" and 7 or nil end
  if item == "i:785" then error("TSM: no such source") end
end }"""


class Help(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def start(self, saved=SAVED, **me):
        d = self.d = Desktop(saved=saved, **{"level": 20, **me})
        d.know("alchemy", 30)
        d.learn(171, 30, 75)
        d.open(171)
        d.wait(1)
        return d

    def chat(self):
        return "\n".join(str(x) for x in self.d.g.CHAT.values())

    def me(self):
        n = self.d.g.UnitName("player")
        return n[0] if isinstance(n, tuple) else n

    def test_report(self):
        d = self.start()
        d.lua.execute('GetRealmName = function() return "Faerlina-X" end; GetGuildInfo = function() return "Best Guild" end')
        d.LS.lastError = "Foo.lua:1: bad %s of Faerlina-X in Best Guild for %s" % ("thing", self.me())
        d.type("/ls report")
        text = d.LS.reportFrame.text.edit.fixed
        for part in ("Profession: alchemy", "Skill: 30 of 75", "Game: 1.60.1 (71619), enUS", "level 20", "Foo.lua:1: bad thing", "Step: "):
            self.assertIn(part, text)
        for part in ("Faerlina", "Best Guild", self.me()):
            self.assertNotIn(part, text)
        self.assertIn("curseforge.com/wow/addons/levelsmith/comments", d.LS.reportFrame.url.edit.fixed)
        d.type("/ls report")
        self.assertIsNone(d.see("LevelSmithReport"))

    def test_report_before_a_profession(self):
        d = self.d = Desktop(saved=SAVED)
        d.LS.ShowReport()
        self.assertIn("LevelSmith: ", d.LS.reportFrame.text.edit.fixed)

    def test_an_error_leads_to_the_box(self):
        d = self.start(SAVED.replace(" }", ", quiet = true }"))
        d.lua.execute("geterrorhandler = nil")
        d.lua.eval("function(LS) local f = LS.GetState; LS.GetState = function() LS.GetState = f; error('boom') end end")(d.LS)
        d.LS.Refresh()
        self.assertEqual(self.chat().count("/ls report"), 1)
        self.assertNotIn("send me", self.chat())
        d.wait(3)
        self.assertIn("boom", d.LS.ReportText())

    def test_quiet(self):
        for quiet in (False, True):
            d = self.start(SAVED.replace(" }", ", quiet = %s }" % str(quiet).lower()))
            d.LS.version = "1.0.0"
            d.LS.OnVersionMessage("LevelSmith", "V:9.9.9", "GUILD")
            self.assertEqual("9.9.9 is out" in self.chat(), not quiet)
            self.assertEqual(" loaded" in self.chat(), not quiet)
            d.type("/ls quiet")
            self.assertIn("Quiet chat is " + ("off" if quiet else "on"), self.chat())

    def test_tsm_prices(self):
        d = self.start()
        self.assertIsNone(d.LS.AuctionPrice(765))
        d.lua.execute(TSM)
        self.assertEqual((d.LS.AuctionPrice(765), d.LS.PriceSource()), (42, "TradeSkillMaster"))
        self.assertEqual(d.LS.AuctionPrice(2447), 7)
        self.assertIsNone(d.LS.AuctionPrice(785))
        n = d.g.ASKED
        d.LS.AuctionPrice(765)
        self.assertEqual(d.g.ASKED, n)                                    # kept for a minute
        shop = d.LS.ShopList("alchemy", 30, 75)[2]
        self.assertGreater(shop.cost, 0)

    def test_auctionator_first(self):
        d = self.start(prices={765: 11})
        d.lua.execute(TSM)
        self.assertEqual((d.LS.AuctionPrice(765), d.LS.AuctionPrice(2447), d.LS.PriceSource()), (11, 7, "Auctionator"))

    def test_whats_new_once_a_week(self):
        now = self.start().g.GetServerTime()
        for ago, shown in ((None, True), (2, False), (8, True)):
            at = "" if ago is None else ", newsAt = %d" % (now - ago * 86400)
            d = self.start('LevelSmithDB = { welcomed = "x", newsSeen = "1.30.0"%s }' % at)
            self.assertEqual(d.see("LevelSmithWelcome") is not None, shown, ago)
        d = self.start('LevelSmithDB = { welcomed = "x", newsSeen = "1.30.0", quiet = true }')
        self.assertIsNone(d.see("LevelSmithWelcome"))
        d.type("/ls new")
        self.assertIsNotNone(d.see("LevelSmithWelcome"))


if __name__ == "__main__":
    unittest.main()
