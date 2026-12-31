"""The recording helper (tools/getready): its steps, what it moves and that everything goes back."""
import unittest

import desktop
from desktop import Desktop

ROOT = desktop.ROOT
HELPER = ROOT / "tools" / "getready" / "LevelSmith_GetReady"
WORLD = """
Minimap = CreateFrame("Frame", "Minimap", UIParent); Minimap:SetSize(140, 140); Minimap:SetPoint("TOPRIGHT", -20, -20)
function Minimap:GetZoom() return 0 end
CV = { UnitNameOwn = "1", chatBubbles = "1", UnitNameFriendlyPlayerName = "1" }
C_CVar = { GetCVar = function(n) return CV[n] end, SetCVar = function(n, v) assert(CV[n], n); CV[n] = tostring(v) end, GetCVarBool = function() return false end }
ZOOMED = 15
function GetCameraZoom() return ZOOMED end
function CameraZoomIn(d) ZOOMED = ZOOMED - d end
function CameraZoomOut(d) ZOOMED = ZOOMED + d end
function SetView() end
function GetUnitSpeed() return SPEED or 0 end
function ReloadUI() RELOADED = true end
ChatFrame1 = CreateFrame("Frame", "ChatFrame1", UIParent)
function DUMP(v)
  if type(v) ~= "table" then return type(v) == "string" and string.format("%q", v) or tostring(v) end
  local o = {}
  for k, x in pairs(v) do o[#o + 1] = "[" .. DUMP(k) .. "]=" .. DUMP(x) end
  return "{" .. table.concat(o, ",") .. "}"
end
"""
LSDB = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.42.0", scale = 0.9, left = 700, top = 600, nav = "tomtom", mode = "float" }\n'


class Game(Desktop):
    def load(self, folders):
        super().load({**folders, "LevelSmith_GetReady": HELPER})


class GetReady(unittest.TestCase):
    def tearDown(self):
        self.assertEqual(self.d.errors, [])
        self.assertIsNone(self.d.g.LevelSmithGetReadyDB.error)

    def login(self, saved=LSDB, **me):
        me = {"level": 6, "side": "Alliance", "map": 1455, "x": .15, "y": .86, **me}
        self.d = Game(saved=WORLD + saved, **me)
        self.d.wait(1)
        return self.d

    def reload(self, **me):
        g = self.d.g
        g.FIRE("PLAYER_LOGOUT")
        saved = "LevelSmithDB = %s\nLevelSmithGetReadyDB = %s\n" % (g.DUMP(g.LevelSmithDB), g.DUMP(g.LevelSmithGetReadyDB))
        d = self.login(saved, **me)
        d.wait(3)
        return d

    def begin(self, clip="Test take", **me):
        d = self.login(**me)
        d.type("/ls getready")
        d.tap(clip)
        self.assertTrue(d.g.RELOADED)
        return self.reload(**me)

    def says(self, text):
        self.assertIn(text, self.d.see("LevelSmithGetReady"))

    def in_strip(self, name):
        left, _, w, _ = self.d.rect(name)
        W, H = self.d.g.SCREEN_W, self.d.g.SCREEN_H
        self.assertGreaterEqual(left, (W - H * 9 / 16) / 2 - 1, name)
        self.assertLessEqual(left + w, (W + H * 9 / 16) / 2 + 1, name)

    def outside(self, name):
        left, _, w, _ = self.d.rect(name)
        W, H = self.d.g.SCREEN_W, self.d.g.SCREEN_H
        self.assertTrue(left + w <= (W - H * 9 / 16) / 2 or left >= (W + H * 9 / 16) / 2, name)

    def to_map(self, d):
        d.wait(8)
        self.says("Set your camera")
        d.tap("Looks good")
        self.says("Start recording")
        self.outside("LevelSmithGetReady")
        d.tap("I'm recording")
        self.says("Hold still")
        d.g.SPEED = 7                               # moving starts the count again
        d.wait(4)
        self.says("Hold still")
        d.g.SPEED = 0
        d.wait(4)
        self.says("Click Blacksmithing")
        self.in_strip("LevelSmithPickerFrame")
        d.tap("Blacksmithing")
        d.wait(2)
        self.says("Click Go there")
        self.in_strip("LevelSmithFrame")
        d.tap("Go there")
        d.wait(1)
        self.says("Open your map")
        self.in_strip("LevelSmithArrow")
        arrow, card = d.rect("LevelSmithArrow"), d.rect("LevelSmithFrame")
        self.assertGreaterEqual(arrow[1], card[1] + card[3])    # the arrow doesn't cover the card
        d.g.WorldMapFrame.Show(d.g.WorldMapFrame)
        d.wait(1)
        self.says("Leave the map open")
        d.wait(3)
        self.says("Close the map")
        d.g.WorldMapFrame.Hide(d.g.WorldMapFrame)
        d.wait(1)
        self.outside("LevelSmithFrame")

    def back(self, d):
        db = d.g.LevelSmithDB
        self.assertEqual((db.scale, db.left, db.top, db.nav, db.mode), (0.9, 700, 600, "tomtom", "float"))
        self.assertEqual((d.g.CV.UnitNameOwn, d.g.CV.chatBubbles), ("1", "1"))
        self.assertIsNone(d.g.LevelSmithGetReadyDB.saved)

    def test_take(self):
        d = self.begin()
        self.assertEqual(d.g.CV.UnitNameOwn, "0")
        self.assertEqual(d.g.ChatFrame1.GetAlpha(d.g.ChatFrame1), 0)
        self.to_map(d)
        self.assertAlmostEqual(d.g.ZOOMED, 9)
        self.says("Run along the arrow")
        d.wait(12)
        self.says("Run along the arrow")            # standing still doesn't count
        d.g.SPEED = 7
        d.wait(11)
        d.g.SPEED = 0
        self.says("Hold still")
        d.wait(4)
        self.says("Stop recording")
        d.tap("Done")
        self.assertIsNone(d.rect("LevelSmithGetReady"))
        self.back(d)
        self.assertAlmostEqual(d.g.ZOOMED, 15)
        self.assertEqual(d.g.ChatFrame1.GetAlpha(d.g.ChatFrame1), 1)

    def test_whole_run(self):
        d = self.begin("Where's the trainer?")
        self.to_map(d)
        self.says("Run to the trainer")
        d.g.ME.x, d.g.ME.y = .523, .419
        d.wait(3)
        self.says("Talk to Groum Stonebeard")
        d.g.FIRE("TRAINER_SHOW")
        d.wait(1)
        self.says("Learn Blacksmithing")
        d.learn(164, 1, 75)
        d.wait(2)
        self.in_strip("LevelSmithFrame")
        d.wait(4)
        self.says("Stop recording")

    def test_every_step_opens(self):
        for clip in ("Test take", "Where's the trainer?", "Where do I buy this?", "Where do I farm this?"):
            d = self.begin(clip)
            for _ in range(20):
                if d.rect("LevelSmithGetReady"):
                    d.tap("Skip step")
                    self.assertIsNone(d.g.LevelSmithGetReadyDB.error)
            self.assertIsNone(d.rect("LevelSmithGetReady"), clip)
            self.back(d)

    def test_buy(self):
        d = self.begin("Where do I buy this?")
        self.says("Open a profession window")
        d.learn(171, 20, 75)
        d.open(171)
        d.wait(1)
        self.says("Start recording")
        d.tap("I'm recording")
        d.wait(4)
        self.says("Alt-click the material")
        self.in_strip("LevelSmithFrame")

    def test_wrong_place(self):
        self.begin(map=1426, x=.53, y=.35)
        self.says("Stand in Ironforge's gateway")
        self.d.wait(20)
        self.says("Stand in Ironforge's gateway")

    def test_already_known(self):
        d = self.login()
        d.type("/ls getready")
        d.tap("Test take")
        self.d.g.FIRE("PLAYER_LOGOUT")
        d = self.login(LSDB + "LevelSmithGetReadyDB = { start = 1 }\nME.skills[164] = { 1, 75 }")
        d.wait(3)
        self.says("already knows Blacksmithing")

    def test_reload_partway(self):
        self.to_map(self.begin())
        d = self.reload()
        self.assertIsNone(d.rect("LevelSmithGetReady"))
        self.back(d)

    def test_start_over(self):
        d = self.begin()
        d.tap("Start over")
        self.assertTrue(d.g.RELOADED)
        self.reload()
        self.says("Test take")

    def test_other_commands(self):
        d = self.login()
        d.type("/ls")
        self.assertIsNotNone(d.rect("LevelSmithPickerFrame"))
        d.type("/ls getready")
        d.tap("Finish")
        self.assertIsNone(d.rect("LevelSmithGetReady"))


if __name__ == "__main__":
    unittest.main()
