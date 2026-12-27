"""Farm now (FarmRun.lua, FarmLoops.lua): leads to a round for a material and round it, stop by stop, until it is stopped."""
import unittest

import test_journey
from test_desktop import Desktop

PEACEBLOOM, COPPER, TIN, TIN_BAR, WOOL, SUNGRASS = 2447, 2770, 2771, 2841, 2592, 8838


class Farm(unittest.TestCase):
    move, lines = test_journey.Journey.move, test_journey.Journey.lines

    def start(self, herb=0, mine=0, **me):
        me = {"level": 24, "side": "Alliance", "map": 1433, "x": 0.30, "y": 0.45, **me}
        d = self.d = Desktop(saved=test_journey.SAVED, **me)
        d.lua.execute(f"FARMSKILLS = {{ Herbalism = {herb}, Mining = {mine} }}")
        d.LS.GatherSkill = d.lua.eval("function(name) local v = FARMSKILLS[name] return v and v > 0 and v or nil end")
        d.learn(171, 60, 75)
        d.wait(1)
        return d

    def tearDown(self):
        self.assertEqual(self.d.errors, [])
        self.assertIsNone(self.d.LS.walkError)

    def test_round(self):
        d = self.start(mine=100)
        self.assertEqual(d.LS.FarmNow(TIN), "Redridge Mountains")
        d.LS.GoFarm(TIN)
        d.wait(9)
        self.assertEqual(d.LS.FarmingNow(), TIN)
        self.assertEqual(d.LS.navTarget.zone, "Redridge Mountains")
        loop = d.LS.WayLoop()
        n, seen = len(loop), []
        for _ in range(n + 3):                                                         # once round and on into the next
            t = d.LS.navTarget
            seen.append(t.name + str(round(t.x)))
            self.move(t.c, t.wx, t.wy)
            d.wait(1)
            self.assertEqual(d.LS.FarmingNow(), TIN)
        self.assertEqual(len(set(seen)), n)
        self.assertEqual(seen[:3], seen[n:n + 3])
        d.LS.GoFarm(TIN)                                                               # pressed again
        d.wait(1)
        self.assertIsNone(d.LS.navTarget)
        self.assertIsNone(d.LS.wayLegs)

    def test_whole_round_on_the_map(self):
        d = self.start(mine=100)
        d.LS.GoFarm(TIN)
        d.wait(9)
        t = d.LS.navTarget
        self.move(t.c, t.wx, t.wy)
        d.wait(9)
        whole = len(list(d.LS.wayLegs.values()))
        for _ in range(3):
            t = d.LS.navTarget
            self.move(t.c, t.wx, t.wy)
            d.wait(1)
        self.assertEqual(len(list(d.LS.wayLegs.values())), whole)
        d.g.WorldMapFrame.Show(d.g.WorldMapFrame)
        d.g.WorldMapFrame.SetMapID(d.g.WorldMapFrame, 1433)
        d.wait(1)
        self.assertGreater(len(self.lines("world")), 10)

    def test_far_off_comes_back(self):
        d = self.start(mine=100)
        d.LS.GoFarm(TIN)
        d.wait(9)
        t = d.LS.navTarget
        self.move(t.c, t.wx, t.wy)
        d.wait(2)
        self.move(0, -9000, 400)                                                       # hearthed to Stormwind
        d.wait(15)
        self.assertEqual(d.LS.FarmingNow(), TIN)
        self.assertEqual(d.LS.navTarget.zone, "Redridge Mountains")

    def test_what_is_mined_for_a_bar(self):
        d = self.start(mine=100)
        self.assertEqual(d.LS.FarmNow(TIN_BAR), "Redridge Mountains")

    def test_only_what_you_can(self):
        d = self.start()
        self.assertIsNone(d.LS.FarmNow(TIN))
        d.LS.GoFarm(TIN)
        d.wait(2)
        self.assertIsNone(d.LS.navTarget)

    def test_own_side_and_level(self):
        d = self.start(herb=300, mine=300, level=12)
        for id in list(d.LS.FARM.keys()):
            rounds = d.LS.FarmRounds(id)
            for r in (rounds[0] if isinstance(rounds, tuple) else rounds).values():
                self.assertNotIn(r.zone, ("Mulgore", "Tirisfal Glades", "The Barrens", "Durotar", "Tanaris"))
                self.assertNotEqual(r.zone, "Duskwood")
                self.assertLessEqual(d.LS.ZONE_LV[r.zone][1], 14)

    def test_cloth(self):
        d = self.start()
        d.LS.GoFarm(WOOL)
        d.wait(9)
        self.assertEqual((d.LS.navTarget.name, d.LS.navTarget.zone), ("Render's Valley", "Redridge Mountains"))

    def test_own_spots_needed(self):
        d = self.start(herb=300, level=60)
        for i in list(d.LS.LOOPS.keys()):
            d.LS.LOOPS[i] = None
        d.LS.GoFarm(SUNGRASS)
        d.wait(2)
        self.assertIsNone(d.LS.navTarget)

    def test_whole_zone(self):
        d = self.start(mine=1, level=8, map=1429, x=0.4, y=0.6)
        d.LS.GoFarm(COPPER)
        d.wait(9)
        self.assertEqual(d.LS.navTarget.zone, "Elwynn Forest")
        self.assertIn("all over Elwynn Forest", " ".join(d.g.CHAT.values()))

    def test_every_round(self):
        d = self.start(herb=300, mine=300, level=60)
        for loop in d.LS.LOOPS.values():
            self.assertIsNotNone(d.LS.LOOPZONES[loop[1]], loop[1])
            self.assertTrue(d.LS.ZONE_LV[loop[1]] or loop[1] == "Duskwood", loop[1])
        for id, item in d.LS.FARM.items():
            rounds = d.LS.FarmRounds(id)
            for r in (rounds[0] if isinstance(rounds, tuple) else rounds).values():
                self.assertGreaterEqual(len(r.stops), 3)

    def test_own_spots(self):
        d = self.start(herb=300, level=60, map=1448, x=0.5, y=0.5)
        self.move(1, 5483, -850)
        c, x, y = 1, 5483, -850
        d.g.OWN = d.lua.table_from([d.lua.table_from([c, x + 45 * i, y + 60 * (i % 2), "Bloodvenom River"]) for i in range(6)])
        d.lua.execute("LevelSmithDB.farmAt = { [8838] = { [1448] = OWN } }; LevelSmithDB.farm2 = { [8838] = { [1448] = { zone = 'Felwood', n = 6, k = 6, src = {}, x = .5, y = .5 } } }")
        d.wait(6)
        d.LS.GoFarm(SUNGRASS)
        d.wait(9)
        self.assertEqual(d.LS.FarmingNow(), SUNGRASS)
        self.assertEqual(len(d.LS.WayLoop()), 6)


if __name__ == "__main__":
    unittest.main()
