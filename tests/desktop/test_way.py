"""The way to a trainer with TomTom (Way.lua): something always shows it. TomTom here is a small copy of how it behaves, not the add-on."""
import unittest

from test_desktop import Desktop

TOMTOM = """
FAR = false                  -- TomTom can't measure the way (another continent): it hides its arrow by itself
TomTom = { db = { profile = { arrow = { enable = true, arrival = 15 } } }, points = {} }
CreateFrame("Button", "TomTomCrazyArrow", UIParent):Hide()
function TomTom:AddWaypoint(m, x, y, o)
  local key = m .. ":" .. x .. ":" .. y .. ":" .. tostring(o.title)
  if self.points[key] then return self.points[key] end             -- already there: the arrow isn't touched
  local uid = { m, x, y, title = o.title, key = key }
  self.points[key] = uid
  if o.crazy then self:SetCrazyArrow(uid, 15, o.title) end
  return uid
end
function TomTom:SetCrazyArrow(uid) self.active = uid; if self.db.profile.arrow.enable then TomTomCrazyArrow:Show() end end
function TomTom:RemoveWaypoint(uid) self.points[uid.key] = nil; if self.active == uid then self.active = nil; TomTomCrazyArrow:Hide() end end
function TomTom:GetDistanceToWaypoint() if not FAR then return 500 end end
C_Timer.NewTicker(0.1, function() if TomTom.active and FAR then TomTomCrazyArrow:Hide() end end)
"""
SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.44.0", nav = "tomtom" }'


class Way(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def login(self, more="", locale=None):
        d = self.d = Desktop(saved=SAVED + TOMTOM + more, level=20, side="Alliance", locale=locale)
        d.learn(171, 60, 75)
        d.open(171)
        d.wait(1)
        return d

    def shown(self):
        """TomTom's arrow, LevelSmith's arrow"""
        return tuple(bool(self.d.g[n] and self.d.g[n].IsVisible(self.d.g[n])) for n in ("TomTomCrazyArrow", "LevelSmithArrow"))

    def points(self):
        return len(list(self.d.g.TomTom.points.keys()))

    def test_tomtom_leads_when_it_can(self):
        d = self.login()
        d.LS.GoTrainer()
        d.wait(5)
        self.assertEqual(self.shown(), (True, False))
        d.LS.NavStop()
        d.wait(2)
        self.assertEqual((self.shown(), self.points()), ((False, False), 0))

    def test_far_away_our_arrow_leads_until_tomtom_can(self):
        d = self.login("FAR = true")
        d.LS.GoTrainer()
        target = d.LS.navTarget
        d.wait(2)
        self.assertEqual((self.shown(), self.points()), ((False, True), 1))
        self.assertEqual(d.LS.navTarget.name, target.name)
        self.assertEqual(d.LS.DB().nav, "tomtom")                                   # the player's own setting is left alone
        d.g.FAR = False                                                    # landed: TomTom brings its arrow back
        d.g.TomTomCrazyArrow.Show(d.g.TomTomCrazyArrow)
        d.wait(2)
        self.assertEqual(self.shown(), (True, False))
        d.LS.NavStop()
        d.wait(2)
        self.assertEqual((self.shown(), self.points()), ((False, False), 0))

    def test_arrow_under_another_name(self):
        d = self.login("TomTomCrazyArrow = nil; TomTom.SetCrazyArrow = function() end")
        d.LS.GoTrainer()
        d.wait(2)
        self.assertTrue(d.see("LevelSmithArrow"))

    def test_lost_on_the_way(self):
        d = self.login()
        d.LS.GoTrainer()
        d.wait(2)
        d.g.FAR = True
        d.wait(2)
        self.assertEqual(self.shown(), (False, True))

    def test_arrow_switched_off_in_tomtom(self):
        d = self.login("TomTom.db.profile.arrow.enable = false")
        d.LS.GoTrainer()
        d.wait(2)
        self.assertEqual(self.shown(), (False, True))

    def test_waypoint_that_was_already_there(self):
        d = self.login()
        d.LS.GoTrainer()
        d.wait(1)
        uid = d.g.TomTom.active
        d.LS.NavStop()
        d.g.TomTom.points[uid.key] = uid                                   # left from before, its arrow put away
        d.LS.GoTrainer()
        d.wait(2)
        self.assertEqual(self.shown(), (True, False))

    def test_put_away_by_the_player_stays_away(self):
        d = self.login()
        d.LS.GoTrainer()
        d.wait(2)
        d.g.TomTomCrazyArrow.Hide(d.g.TomTomCrazyArrow)
        d.wait(3)
        self.assertEqual(self.shown(), (False, False))

    def test_another_destination_replaces_the_first(self):
        d = self.login("FAR = true")
        d.LS.GoTrainer()
        d.wait(2)
        d.LS.GoTrainer("expert")
        d.wait(2)
        self.assertEqual((self.shown(), self.points()), ((False, True), 1))

    def test_says_why_in_german(self):
        d = self.login("FAR = true", locale="deDE")
        self.assertIn("der Pfeil von LevelSmith", d.LS.L10N.Tr("TomTom can't point there from here, so LevelSmith's arrow leads for now."))


if __name__ == "__main__":
    unittest.main()
