"""Go there through the add-on Shortest Path Forever (Shortest.lua), played here by a stand-in with the functions its docs describe."""
import unittest

from test_desktop import Desktop

SEEN = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.33.0" } '
SPF = """ SPF = { calls = {}, accept = true }
ShortestPathForever = { API = {
  Navigate = function(owner, map, x, y, title) SPF.calls[#SPF.calls + 1] = { owner, map, x, y, title }
    if SPF.accept and not SPF.silent then SPF.j = { owner = owner, guided = not SPF.held } end return SPF.accept end,
  Journey = function() return SPF.j end,
  Pause = function(owner) SPF.paused = owner; if SPF.j then SPF.j.guided = false end return true end } }"""


class Shortest(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def login(self, extra="", locale=None):
        d = self.d = Desktop(saved=SEEN + extra, level=30, side="Alliance", map=1438, x=0.56, y=0.60, locale=locale)
        d.learn(171, 60, 75)
        d.wait(1)
        d.LS.NavTo(d.lua.table_from({"name": "Tester", "zone": "Far away", "map": 1431, "x": 77.6, "y": 44.4}))
        d.wait(1)
        return d

    def said(self):
        return " ".join(self.d.g.CHAT.values())

    def ours(self):
        return bool(self.d.see("LevelSmithArrow"))

    def test_it_leads(self):
        d = self.login(SPF)
        owner, map, x, y, title = d.g.SPF.calls[1].values()
        self.assertEqual((owner, map, title), ("LevelSmith", 1431, "Tester"))
        self.assertAlmostEqual(x, 0.776); self.assertAlmostEqual(y, 0.444)
        d.wait(20)
        self.assertFalse(self.ours())
        self.assertIsNone(d.LS.wayLegs)
        self.assertEqual(d.LS.navTarget.name, "Tester")
        self.assertIn("with Shortest Path Forever", self.said())
        d.LS.NavStop()
        self.assertEqual(d.g.SPF.paused, "LevelSmith")
        self.assertIsNone(d.LS.navTarget)

    def test_arrival_and_other_journeys(self):
        d = self.login(SPF)
        d.lua.execute("SPF.j = { guided = true }")                      # the player's own journey took over
        d.wait(4)
        self.assertIsNone(d.LS.navTarget)
        self.assertIsNone(d.g.SPF.paused)

    def test_refused(self):
        self.login(SPF + " SPF.accept = false")
        self.assertTrue(self.ours())

    def test_never_starts(self):
        for how in (" SPF.silent = true", " SPF.held = true"):
            d = self.login(SPF + how)
            self.assertFalse(self.ours())
            d.wait(12)
            self.assertTrue(self.ours())
            self.assertEqual(d.LS.navTarget.name, "Tester")
            self.assertIn("can't lead there", self.said())

    def test_choices(self):
        for off in ("LevelSmithDB.shortest = false", 'LevelSmithDB.nav = "blizzard"'):
            d = self.login(SPF + off)
            self.assertEqual(len(d.g.SPF.calls), 0)
            self.assertNotIn("Want paths", self.said())

    def test_suggested_once(self):
        d = self.login()
        self.assertTrue(self.ours())
        d.LS.NavStop()
        d.LS.NavTo(d.lua.table_from({"name": "Tester", "zone": "Far away", "map": 1431, "x": 77.6, "y": 44.4}))
        self.assertEqual(self.said().count("Want paths"), 1)

    def test_broken_version(self):
        self.login("ShortestPathForever = { API = { Navigate = function() error('changed') end, Journey = function() end } }")
        self.assertTrue(self.ours())

    def test_german(self):
        self.login(SPF, locale="deDE")
        self.assertIn("mit Shortest Path Forever", self.said())


if __name__ == "__main__":
    unittest.main()
