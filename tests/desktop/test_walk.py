"""Walking paths (Walk.lua, WalkMaps.lua): round walls and cliffs, over bridges, up lifts, and what the arrow does along them."""
import math
import unittest

import test_journey
from test_desktop import Desktop


GATE, LUCAN = (0, -9050, 440), (0, -8742, 976)                                        # Stormwind's gate and the enchanting trainer inside


def length(path):
    return sum(math.dist(path[i], path[i + 1]) for i in range(len(path) - 1))


def points(path):
    flat = [v for k, v in path.items() if k != "jump"]
    return list(zip(flat[::2], flat[1::2]))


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
        path = points(r[0])
        over = r[0].jump                                                              # a portal's jump isn't walked
        self.assertAlmostEqual(r[1], length(path) - (math.dist(path[over - 2], path[over - 1]) if over else 0), delta=1)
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

    def test_through_the_portal_to_darnassus(self):
        """Off the boat, through the portal and to the trainer in the Craftsmen's Terrace: always the way the arrow shows."""
        d = self.d
        self.move(1, 8560, 1000)
        self.go(1457, 64.4, 21.2)
        d.wait(2)
        leg = d.LS.wayLegs[d.LS.wayAt]
        path = points(leg.path)
        self.assertEqual(len(d.LS.wayLegs), 1)
        self.assertLess(leg.rest[1], 1100)                                            # without the 2,000 yards the portal saves
        gate, top = path[leg.path.jump - 2], path[leg.path.jump - 1]
        self.assertLess(math.dist(top, (9947, 2617)), 20)
        self.assertIn("Take the portal to Darnassus", d.see("LevelSmithArrow"))
        d.g.WorldMapFrame.Show(d.g.WorldMapFrame)
        d.g.WorldMapFrame.map = 1438
        d.wait(1)
        for x1, y1, x2, y2 in self.lines("world"):
            self.assertLess(math.dist((x1, y1), (x2, y2)), 150)                       # no line across the sea
        d.g.WorldMapFrame.Hide(d.g.WorldMapFrame)
        for x, y in path[:leg.path.jump - 1]:
            self.move(1, x, y)
            d.wait(1)
        self.assertEqual(points(leg.path)[leg.next - 1], gate)                        # at the portal the arrow stays on it
        self.move(1, *top)
        d.wait(1)
        self.assertGreater(leg.next, leg.path.jump)
        self.assertNotIn("portal", d.see("LevelSmithArrow"))
        for x, y in path[leg.path.jump:]:
            self.move(1, x, y)
            d.wait(1)
        self.assertIsNone(d.LS.navTarget)

    def test_the_trainer_you_reach_first(self):
        """The trainers outside Darnassus' far gate are nearer in a straight line, the ones inside are nearer on foot."""
        d = self.d
        for prof, inside in (("leatherworking", "Darianna"), ("skinning", "Eladriel"), ("cooking", "Alegorn")):
            for x, y in ((8560, 1000), (6594, 760)):                                  # Rut'theran Village, Auberdine
                with self.subTest(prof=prof, x=x):
                    d.LS.SetProfession(prof)
                    self.move(1, -2000, -3000)
                    rank = "Journeyman" if prof == "cooking" else "Apprentice"
                    d.LS.PickTrainer(rank)
                    d.wait(8)
                    self.move(1, x, y)
                    d.wait(65)
                    d.LS.SetProfession(prof)
                    d.LS.PickTrainer(rank)
                    d.wait(8)
                    d.LS.SetProfession(prof)
                    self.assertEqual(d.LS.PickTrainer(rank)[0].name, inside)
        d.LS.SetProfession("leatherworking")
        d.LS.NextTrainer("Apprentice")                                                # the player's own choice stays
        chosen = d.LS.PDB().trainer["Apprentice"]
        self.assertEqual(d.LS.PickTrainer("Apprentice")[1], chosen)
        d.LS.PDB().trainer = None

    def test_pressed_before_it_was_worked_out(self):
        d = self.d
        d.LS.SetProfession("skinning")
        self.move(1, 1300, -4400)
        d.LS.PickTrainer("Apprentice")
        self.move(1, 8560, 1000)
        d.LS.GoTrainer("apprentice")
        self.assertEqual(d.LS.navTarget.name, "Eladriel")
        d.LS.NavStop()
        d.LS.SetProfession("cooking")                                                 # a recipe to learn: not Zarrin in Dolanaar
        self.move(1, 1300, -4400)
        e = next(e for e in d.LS.RouteRecipes(100, 225).values() if e.rank == "Journeyman")
        self.move(1, 8560, 1000)
        d.LS.GoLearn(e)
        self.assertEqual(d.LS.navTarget.name, "Alegorn")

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
