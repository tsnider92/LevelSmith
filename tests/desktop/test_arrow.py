"""The looks of LevelSmith's arrow (ArrowLooks.lua) and their pictures."""
import math
import unittest

from desktop import ROOT, Desktop

SAVED = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.42.0" } '
LOOKS = ("forged", "compass", "chevrons", "slim")
REGIONS = """function(file) for _, f in ipairs(MADE) do if f:IsVisible() then for _, r in ipairs(f._.regs) do
  if r._.tex == "Interface\\\\AddOns\\\\LevelSmith\\\\Arrows\\\\" .. file then local p = f
    while p do if p == LevelSmithArrow then return r._.shown, r._.rot, r._.coord end p = p:GetParent() end end end end end end"""


class Arrow(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def login(self, extra="", facing=0.0, **me):
        d = self.d = Desktop(saved=SAVED + "function GetPlayerFacing() return %f end " % facing + extra, level=30, side="Alliance", map=1438, x=0.5, y=0.5, **me)
        d.LS.WALK = None                                                  # no walking maps: the arrow points straight there
        d.learn(171, 60, 75)
        d.wait(1)
        return d

    def go(self, x, y):
        self.d.LS.NavTo(self.d.lua.table_from({"name": "Tester", "zone": "Near", "map": 1438, "x": x, "y": y}))
        self.d.wait(1)

    def region(self, file):
        return self.d.lua.eval(REGIONS)(file)

    def test_every_look_points_the_way(self):
        for look in LOOKS:
            self.login('LevelSmithDB.arrowLook = "%s"' % look)
            self.go(60, 50)                                                 # due east, facing north: a quarter turn to the right
            shown, turn, coord = self.region({"forged": "forged", "compass": "needle", "chevrons": "chevrons", "slim": "pointer"}[look])
            self.assertTrue(shown)
            if look == "forged":
                col, row = round(coord[1] * 8), math.floor(coord[3] * 8)
                self.assertAlmostEqual(row * 8 + col, 16, delta=1)
            else:
                self.assertAlmostEqual(math.remainder(turn, math.tau), -math.pi / 2, delta=0.05)
            self.assertIn("Tester", self.d.see("LevelSmithArrow"))

    def test_nothing_behind_the_arrow(self):
        """No box: the frame has no backdrop and no picture of its own, also after the colors change."""
        for look in LOOKS:
            d = self.login('LevelSmithDB.arrowLook = "%s"' % look)
            self.go(60, 50)
            for change in ("", "LS.SetLook('forge')", "LS.T.SetAccent({ 1, 0, 0 })"):
                d.g.LS = d.LS
                d.lua.execute(change)
                left = d.lua.eval("""function() local n = LevelSmithArrow._.backdrop and 1 or 0
                  for _, r in ipairs(LevelSmithArrow._.regs) do
                    if r._.otype == "Texture" and r._.shown and (r._.tex or r._.color) and #(r._.pts or {}) > 0 then n = n + 1 end end return n end""")()
                self.assertEqual(left, 0, (look, change))

    def test_choosing_by_picture(self):
        d = self.login()
        self.go(60, 50)
        self.assertTrue(self.region("forged")[0])
        self.assertIsNone(self.region("needle"))
        d.type("/ls settings")
        for i, look in enumerate(LOOKS, 1):
            b = d.g.LevelSmithSettings.arrows[i]
            b.GetScript(b, "OnClick")(b, "LeftButton")
            self.assertEqual(d.LS.ArrowLook(), look)
            d.wait(1)
            self.assertIn("Tester", d.see("LevelSmithArrow"))
        self.assertIsNone(self.region("forged"))
        self.assertTrue(self.region("pointer")[0])

    def test_ring_fills(self):
        d = self.login('LevelSmithDB.arrowLook = "slim"')
        self.go(60, 50)
        step = lambda: round(self.region("ring")[2][3] * 4) * 8 + round(self.region("ring")[2][1] * 8)
        self.assertEqual(step(), 0)
        d.g.ME.x = 0.57
        d.wait(1)
        self.assertGreater(step(), 15)

    def test_no_direction(self):
        d = self.login('LevelSmithDB.arrowLook = "compass" function GetPlayerFacing() end')
        self.go(60, 50)
        self.assertFalse(self.region("needle")[0])
        self.assertTrue(self.region("compass")[0])
        d.LS.NavStop()
        self.assertIsNone(d.see("LevelSmithArrow"))

    def test_moved_arrow_keeps_its_middle(self):
        d = self.login("LevelSmithDB.arrowLeft, LevelSmithDB.arrowTop = 300, 500")
        self.go(60, 50)
        x, _, w, _ = d.rect("LevelSmithArrow")
        self.assertAlmostEqual(x, 300, delta=1)
        d.LS.SetArrowLook("slim")
        x2, _, w2, _ = d.rect("LevelSmithArrow")
        self.assertAlmostEqual(x + w / 2, x2 + w2 / 2, delta=1)

    def test_pictures_are_there(self):
        self.login()
        for name in ("forged", "compass", "needle", "chevrons", "round", "pointer", "ring"):
            head = (ROOT / "Arrows" / (name + ".tga")).read_bytes()[:18]
            w, h = head[12] + 256 * head[13], head[14] + 256 * head[15]
            self.assertEqual((head[2], head[16], head[17], w & (w - 1), h & (h - 1)), (2, 32, 8, 0, 0))


if __name__ == "__main__":
    unittest.main()
