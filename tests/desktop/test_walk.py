"""Walking paths (Walk.lua, WalkMaps.lua): round walls and cliffs, over bridges, up lifts, and what the arrow does along them."""
import math
import unittest

import test_journey
from test_desktop import Desktop


GATE, LUCAN = (0, -9050, 440), (0, -8742, 976)                                        # Stormwind's gate and the enchanting trainer inside


def length(path):
    return sum(math.dist(path[i], path[i + 1]) for i in range(len(path) - 1))


class Walk(unittest.TestCase):
    move, lines = test_journey.Journey.move, test_journey.Journey.lines

    @classmethod
    def setUpClass(cls):
        cls.d = Desktop(saved=test_journey.SAVED, level=30, side="Alliance", map=1429, x=0.32, y=0.49)
        cls.d.learn(171, 60, 75)
        cls.d.wait(1)

    def setUp(self):
        self.d.g.ME.facing = 0

    def tearDown(self):
        self.d.LS.NavStop()
        self.assertEqual(self.d.errors, [])
        self.assertIsNone(self.d.LS.walkError)

    def place(self, p):
        return self.d.lua.table_from(p)

    def find(self, a, b):
        r = self.d.LS.WalkFind(self.place(a), self.place(b))
        if not r:
            return None
        flat = list(r[0].values())
        path = list(zip(flat[::2], flat[1::2]))
        self.assertAlmostEqual(r[1], length(path), delta=1)
        return path

    def go(self, map, x, y):
        self.d.LS.NavTo(self.d.lua.table_from({"name": "Tester", "zone": "Inside", "map": map, "x": x, "y": y}))

    def test_into_the_cities(self):
        for a, b, most in ((GATE, LUCAN, 1000), ((0, -5000, -880), (0, -4802, -1193), 700), ((1, 1300, -4400), (1, 1916, -4432), 900),
                           ((1, 9860, 960), (1, 10089, 2420), 1800), ((0, 1900, 240), (0, 1630, 240), 900), ((1, -2350, -380), (1, -1117, 47), 1900)):
            path = self.find(a, b)
            self.assertIsNotNone(path, (a, b))
            self.assertEqual((path[0], path[-1]), (a[1:], b[1:]))
            self.assertGreater(length(path), math.dist(a[1:], b[1:]) * 1.05)               # there are walls in between
            self.assertLess(length(path), most)

    def test_no_way_on_foot(self):
        self.assertIsNone(self.find((1, 8644, 841), (1, 6341, 558)))                       # Teldrassil is an island
        flood = self.d.LS.WalkFlood(self.place((1, 6341, 558)))
        self.assertEqual(self.d.LS.WalkYards(flood, self.place((1, 8644, 841))), math.inf)
        self.assertIsNone(self.find((2521, 0, 0), (2521, 100, 100)))                       # no map of that land

    def test_every_place_has_a_way(self):
        """Flight masters and docks: yards between them are known, and zero only over the sea."""
        W = self.d.LS.WALKS
        self.assertGreater(W[2][4], 1700)                                                 # Stormwind to Sentinel Hill
        self.assertEqual(W[26][27], 0)                                                    # Auberdine to Rut'theran Village
        for a, row in W.items():
            for b, yards in row.items():
                f, g = self.d.LS.FLIGHTS[a], self.d.LS.FLIGHTS[b]
                if yards == 0 and f and g:
                    self.assertTrue({a, b} & {27, 41}, (f[1], g[1]))

    def test_following_the_arrow(self):
        """Walks where the arrow points, step by step, through Stormwind to the trainer: it gets there without leaving the path."""
        d = self.d
        self.move(*GATE)
        self.go(1453, 53.0, 74.2)
        d.wait(2)
        leg = d.LS.wayLegs[d.LS.wayAt]
        self.assertEqual((leg.kind, len(d.LS.wayLegs)), ("walk", 1))
        flat = list(leg.path.values())
        path = list(zip(flat[::2], flat[1::2]))
        d.g.ARROW = d.g.LevelSmithArrow
        d.lua.execute("ARROW.tex.SetRotation = function(_, r) TURN = r end")
        x, y, walked = GATE[1], GATE[2], 0
        while d.LS.navTarget and walked < 1500:
            turn = d.g.TURN if walked else math.atan2(path[1][1] - y, path[1][0] - x)
            x, y, walked = x + 4 * math.cos(turn), y + 4 * math.sin(turn), walked + 4
            self.move(0, x, y)
            d.wait(0.6)
        self.assertIsNone(d.LS.navTarget)
        self.assertLess(walked, length(path) * 1.15)

    def test_leaving_the_path(self):
        d = self.d
        self.move(*GATE)
        self.go(1431, 77.6, 44.4)
        d.wait(2)
        before = list(d.LS.wayLegs[1].path.values())
        self.move(0, -9260, 330)
        d.wait(6)
        after = list(d.LS.wayLegs[1].path.values())
        self.assertNotEqual(before[:2], after[:2])
        self.assertLess(math.dist(after[:2], (-9260, 330)), 30)

    def test_drawn_with_its_bends(self):
        d = self.d
        self.move(*GATE)
        self.go(1453, 53.0, 74.2)
        d.wait(2)
        self.assertGreater(len(self.lines("minimap")), 3)
        self.assertIn("yd", d.see("LevelSmithArrow"))

    def test_a_few_milliseconds_a_frame(self):
        """A long way is found over many frames, none of them with more than its share."""
        d = self.d
        d.lua.execute("CLOCK = 0; PROFILE = debugprofilestop; function debugprofilestop() CLOCK = CLOCK + 0.2 return CLOCK end")
        try:
            d.g.FOUND = None
            d.LS.WalkPath(self.place(GATE), self.place((0, -14440, 480)), d.lua.eval("function(p) FOUND = p and #p or 0 end"))
            n = 0
            while d.g.FOUND is None and n < 3000:
                d.wait(0.02)
                n += 1
        finally:
            d.lua.execute("debugprofilestop = PROFILE")
        self.assertGreater(d.g.FOUND, 40)
        self.assertGreater(n, 10)


if __name__ == "__main__":
    unittest.main()
