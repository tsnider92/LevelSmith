"""The way to a far trainer (Journey.lua) and its lines on the maps (Path.lua), on the game's real map sizes."""
import math
import unittest

from test_desktop import Desktop

SAVED = """LevelSmithDB = { welcomed = "x", newsSeen = "1.42.0" }
Minimap = CreateFrame("Frame", "Minimap", UIParent); Minimap:SetSize(140, 140); Minimap:SetPoint("TOPRIGHT", -20, -20)
function Minimap:GetZoom() return 0 end"""
DARKSHIRE = (1431, 77.6, 44.4)
LINES = """function() local out = {}
  for _, f in ipairs(MADE) do if f:IsVisible() then for _, r in ipairs(f._.regs) do
    if r._.otype == "Line" and r._.shown and r._.from then
      out[#out + 1] = { f:GetParent() == Minimap and "minimap" or "world", r._.from[1], r._.from[2], r._.to[1], r._.to[2] } end
  end end end return out end"""


class Journey(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])

    def login(self, side="Alliance", map=1438, x=0.56, y=0.60, level=30, locale=None, saved=SAVED):
        d = self.d = Desktop(saved=saved, level=level, side=side, map=map, x=x, y=y, locale=locale)
        d.learn(171, 60, 75)
        d.wait(1)
        return d

    def go(self, target=DARKSHIRE):
        d = self.d
        t = d.lua.table_from({"name": "Tester", "zone": "Far away", "map": target[0], "x": target[1], "y": target[2]})
        d.LS.NavTo(t)
        d.wait(1)
        return t

    def legs(self):
        return [(leg.kind, leg.name) for leg in self.d.LS.wayLegs.values()]

    def move(self, c, x, y):
        """Puts the player at a place in the world, on the smallest map that has it."""
        maps = [(m, i) for m, i in self.d.g.WORLDMAPS.items() if i[2] == 3 and i[4] == c and i[5] <= x <= i[7] and i[6] <= y <= i[8]]
        if not maps:                                                                  # at sea
            maps = [(m, i) for m, i in self.d.g.WORLDMAPS.items() if i[2] == 2 and i[4] == c]
        m, i = min(maps, key=lambda e: (e[1][7] - e[1][5]) * (e[1][8] - e[1][6]))
        self.d.g.ME.map, self.d.g.ME.x, self.d.g.ME.y = m, (i[8] - y) / (i[8] - i[6]), (i[7] - x) / (i[7] - i[5])

    def lines(self, where):
        return [tuple(v.values())[1:] for v in self.d.lua.eval(LINES)().values() if v[1] == where]

    def fly_everywhere(self):
        d = self.d
        d.LS.PlanWay(d.lua.table_from([1, 0, 0]), d.lua.table_from([1, 1, 1]))
        known = list(d.LS.DB().flights.values())[0]
        for i in d.LS.FLIGHTS.keys():
            known[i] = True

    def test_boats_from_teldrassil(self):
        d = self.login()
        t = self.go()
        self.assertEqual(self.legs(), [("walk", None), ("boat", "Auberdine"), ("walk", None), ("boat", "Stormwind City"), ("walk", None)])
        self.assertEqual((d.LS.navTarget.name, d.LS.navTarget.map), (t.name, t.map))
        self.assertIn("Take the portal to Rut'theran Village", d.see("LevelSmithArrow"))
        self.move(1, 8790, 980)                                                       # not through the portal: planned again
        d.wait(5)
        self.assertIn("Take the boat to Auberdine", d.see("LevelSmithArrow"))

    def test_sides(self):
        self.login(side="Horde", map=1454, x=0.55, y=0.40)
        self.go((1458, 50, 50))
        self.assertEqual(self.legs(), [("walk", None), ("zeppelin", "Undercity"), ("walk", None)])

    def test_flights_count_once_seen(self):
        d = self.login(side="Horde", map=1454, x=0.55, y=0.40)
        self.go((1446, 52, 28))
        self.assertNotIn("fly", [k for k, _ in self.legs()])
        d.lua.execute("""C_TaxiMap = { GetAllTaxiNodes = function() return { { nodeID = 23, state = 0 }, { nodeID = 25, state = 1 }, { nodeID = 40, state = 1 },
          { nodeID = 22, state = 2 } } end }""")
        d.g.FIRE("TAXIMAP_OPENED")
        d.wait(1)
        self.go((1446, 52, 28))
        self.assertEqual(self.legs(), [("walk", None), ("fly", "Gadgetzan, Tanaris"), ("walk", None)])

    MAP = """C_TaxiMap = { GetTaxiNodesForMap = function(map)
          if map ~= 1414 then return {} end
          return { { nodeID = 23, name = "Orgrimmar, Durotar" }, { nodeID = 25, name = "Crossroads" }, { nodeID = 40, name = "Gadgetzan" },
                   { nodeID = 22, name = "Thunder Bluff", isUndiscovered = %s }, { nodeID = 39, name = "Alliance", isUndiscovered = true } } end }"""

    def test_flights_the_game_knows(self):
        """No flight master's map opened: the game's own map tells which flights were discovered."""
        d = self.login(side="Horde", map=1454, x=0.55, y=0.40)
        d.lua.execute(self.MAP % "true")
        d.g.FIRE("PLAYER_ENTERING_WORLD")
        d.wait(3)
        self.go((1446, 52, 28))
        self.assertEqual(self.legs(), [("walk", None), ("fly", "Gadgetzan, Tanaris"), ("walk", None)])
        self.assertEqual(sorted(list(d.LS.DB().flights.values())[0].keys()), [23, 25, 40])
        self.assertNotIn("Flying", " ".join(d.g.CHAT.values()))

    def test_a_map_that_marks_nothing_is_not_believed(self):
        d = self.login(side="Horde", map=1454, x=0.55, y=0.40)
        d.lua.execute(self.MAP % "false")
        d.g.FIRE("PLAYER_ENTERING_WORLD")
        d.wait(3)
        self.go((1446, 52, 28))
        self.assertNotIn("fly", [k for k, _ in self.legs()])
        self.assertRegex(" ".join(d.g.CHAT.values()), r"Flying could save about \d+ min. Open the flight map at Orgrimmar, Durotar once")
        hints = set()
        for _ in range(12):
            d.wait(1)
            hints.add(d.see("LevelSmithArrow").split("\n")[-1])
        self.assertIn("Open a flight map once, so flights count", hints)
        self.assertGreater(len(hints), 1)
        d.lua.execute(self.MAP % "true")                                              # and now they are known: the way changes at once
        d.g.FIRE("TAXI_NODE_STATUS_CHANGED")
        d.wait(1)
        self.assertEqual(self.legs()[1], ("fly", "Gadgetzan, Tanaris"))

    def test_flights_not_discovered(self):
        d = self.login(side="Horde", map=1454, x=0.55, y=0.40)
        d.lua.execute("""C_TaxiMap = { GetTaxiNodesForMap = function(map) return map == 1414 and { { nodeID = 23, name = "Orgrimmar" },
          { nodeID = 40, name = "Gadgetzan", isUndiscovered = true } } or {} end }""")
        d.g.FIRE("PLAYER_ENTERING_WORLD")
        d.wait(3)
        self.go((1446, 52, 28))
        self.assertEqual([k for k, _ in self.legs()], ["walk"])                       # past the flight master, not two walks in a row
        self.assertIn("you haven't discovered those flights yet", " ".join(d.g.CHAT.values()))

    def test_the_older_flight_window(self):
        """It gives names and no numbers, and may not say which map it shows."""
        d = self.login(side="Horde", map=1454, x=0.55, y=0.40)
        d.lua.execute("""C_TaxiMap = { GetAllTaxiNodes = function(map) assert(map, "bad argument") return {} end }
          local N = { { "Orgrimmar, Durotar", "CURRENT" }, { "Gadgetzan, Tanaris", "REACHABLE" }, { "Thunder Bluff, Mulgore", "DISTANT" } }
          function NumTaxiNodes() return #N end function TaxiNodeName(i) return N[i][1] end function TaxiNodeGetType(i) return N[i][2] end""")
        d.g.FIRE("TAXIMAP_OPENED")
        d.wait(1)
        self.assertEqual(sorted(list(d.LS.DB().flights.values())[0].keys()), [23, 40])

    def test_the_whole_way(self):
        """Walks, waits, crosses and arrives: each step follows the last, and the end puts everything away."""
        d = self.login()
        self.go()
        seen = []
        for _ in range(12):
            if not d.LS.wayLegs:
                break
            leg = d.LS.wayLegs[d.LS.wayAt]
            seen.append((leg.kind, leg.name))
            if leg.kind == "walk":
                self.move(*list(leg.to.values())[:3])
                d.wait(1)
                if d.LS.wayLegs:
                    self.assertIn("Wait here", d.see("LevelSmithArrow"))
            else:
                line = list(leg.lines[1].values())
                self.move(line[0], line[3], line[4]) if len(line) > 6 else None        # aboard, on the ship's own line
                d.wait(10)
                self.assertEqual(self.legs()[d.LS.wayAt - 1], (leg.kind, leg.name))
                self.move(*list(leg.to.values())[:3])
                d.wait(1)
        self.assertEqual(seen, [("walk", None), ("boat", "Auberdine"), ("walk", None), ("boat", "Stormwind City"), ("walk", None)])
        self.assertIsNone(d.LS.navTarget)
        self.assertIsNone(d.see("LevelSmithArrow"))
        self.assertEqual(self.lines("minimap"), [])

    def test_in_the_air_nothing_changes(self):
        d = self.login(side="Horde", map=1454, x=0.55, y=0.40)
        self.fly_everywhere()
        self.go((1446, 52, 28))
        leg = d.LS.wayLegs[1]
        self.move(*list(leg.to.values())[:3])
        d.wait(1)
        self.assertIn("Fly to Gadgetzan, Tanaris", d.see("LevelSmithArrow"))
        d.g.ME.flying = True
        self.move(1, -2000, -3000)
        d.wait(20)
        self.assertEqual((d.LS.wayAt, d.LS.wayLegs[2].kind), (2, "fly"))
        self.assertIn("On the way", d.see("LevelSmithArrow"))
        d.g.ME.flying = False
        self.move(*list(d.LS.wayLegs[2].to.values())[:3])
        d.wait(1)
        self.assertEqual(d.LS.wayLegs[d.LS.wayAt].kind, "walk")

    def test_walking_away_from_the_dock_plans_again(self):
        d = self.login()
        self.go()
        self.move(*list(d.LS.wayLegs[1].to.values())[:3])
        d.wait(1)
        self.assertEqual(d.LS.wayAt, 2)
        self.move(1, 9900, 2000)
        d.wait(1)
        self.assertEqual((d.LS.wayAt, d.LS.wayLegs[1].kind), (1, "walk"))

    def test_arrow_points_the_right_way(self):
        d = self.login(map=1429, x=0.5, y=0.5)
        d.LS.WALK = None                                                              # straight there
        for facing, target, turn in ((0, (1429, 50, 10), 0), (0, (1429, 10, 50), math.pi / 2), (math.pi / 2, (1429, 10, 50), 0), (0, (1429, 50, 90), math.pi)):
            d.g.ME.facing = facing
            d.lua.execute("TURN = nil")
            self.go(target)
            arrow = d.g.LevelSmithArrow
            d.g.ARROW = arrow
            d.lua.execute("ARROW.tex.SetRotation = function(_, r) TURN = r end")
            d.wait(1)
            self.assertAlmostEqual(math.cos(d.g.TURN), math.cos(turn), 2)
            self.assertAlmostEqual(math.sin(d.g.TURN), math.sin(turn), 2)

    def test_lines_on_the_maps(self):
        d = self.login()
        world = d.g.WorldMapFrame
        world.Show(world)
        self.go()
        self.assertTrue(self.lines("world"))
        for x1, y1, x2, y2 in self.lines("world"):
            for x, y in ((x1, y1), (x2, y2)):
                self.assertTrue(-0.1 <= x <= 1002.1 and -668.1 <= y <= 0.1)
        edge = d.g.Minimap.GetWidth(d.g.Minimap) / 2
        self.assertTrue(self.lines("minimap"))
        for x1, y1, x2, y2 in self.lines("minimap"):
            self.assertLessEqual(max(math.hypot(x1, y1), math.hypot(x2, y2)), edge)
        world.map = 1446                                                              # a zone the way doesn't touch
        d.wait(1)
        self.assertEqual(self.lines("world"), [])
        d.LS.NavStop()
        d.wait(1)
        self.assertEqual(self.lines("minimap"), [])

    def test_lines_on_openmap(self):
        """OpenMap covers the game's map with its own, and says itself where a place is (its docs/api.md)."""
        d = self.login(saved=SAVED + """ TOLD, STITCHED = {}, true
          OpenMapAPI = { major = 1, version = 7, IsStitched = function() return STITCHED end, ArtTopLevel = function() return 2600 end,
            CanvasFromWorldPos = function(c, x, y) return 3 - y / 1000, 2 - x / 1000 end, RegisterCallback = function(_, e, fn) TOLD[e] = fn end }""")
        world = d.g.WorldMapFrame
        world.Show(world)
        world.map = 1446                                                              # a zone the way doesn't touch: OpenMap still shows it
        self.go()
        self.assertTrue(self.lines("world"))
        self.assertTrue(any(not 0 <= x <= 1002 for l in self.lines("world") for x in l[::2]))
        d.g.CANVAS = world.GetCanvas()
        self.assertGreater(d.lua.eval("(function() for _, f in ipairs(MADE) do if f._.parent == CANVAS and f.Piece then return f:GetFrameLevel() end end end)()"), 2600)
        before = self.lines("world")
        d.lua.execute("local old = OpenMapAPI.CanvasFromWorldPos; OpenMapAPI.CanvasFromWorldPos = function(...) local x, y = old(...) return x + 0.1, y end; TOLD.OpenMap_ViewChanged()")
        self.assertAlmostEqual(self.lines("world")[0][0] - before[0][0], 100.2, 1)      # moved with the view at once
        d.lua.execute("STITCHED = false; TOLD.OpenMap_StitchedChanged()")               # back on the game's own map
        self.assertEqual(self.lines("world"), [])

    def test_path_can_be_switched_off(self):
        d = self.login()
        d.type("/ls settings")
        d.tap("Path on the map and minimap")
        self.go()
        self.assertEqual(self.lines("minimap"), [])
        self.assertTrue(d.see("LevelSmithArrow"))

    def test_no_position_still_gives_directions(self):
        d = self.login()
        d.lua.execute("C_Map.GetPlayerMapPosition = function() end")
        self.go()
        self.assertIsNone(d.LS.wayLegs)
        self.assertTrue(d.see("LevelSmithArrow"))

    def test_our_arrow_leads_with_tomtom_installed(self):
        d = self.login(saved=SAVED + """ LevelSmithDB.nav = "auto"
          TomTom = { AddWaypoint = function() ASKED = true return {} end, RemoveWaypoint = function() end }""")
        self.go()
        self.assertIsNone(d.g.ASKED)
        self.assertTrue(d.see("LevelSmithArrow"))
        self.assertNotIn("TomTom", " ".join(d.g.CHAT.values()))

    def test_german(self):
        d = self.login(locale="deDE")
        self.go()
        self.assertIn("Nimm das Portal nach Rut'theran", d.see("LevelSmithArrow"))
        self.assertIn("Schritt 1 von 5", d.see("LevelSmithArrow"))


if __name__ == "__main__":
    unittest.main()
