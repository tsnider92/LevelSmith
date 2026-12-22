"""The recipe data: Data.lua is what the refresh writes, and the check really notices outdated recipes."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import check_data  # noqa: E402
import lsdata  # noqa: E402
import refresh_data  # noqa: E402

SUPERIOR_MANA = 17553


class Data(unittest.TestCase):
    def setUp(self):
        self.snap = check_data.load_snapshot()
        _, self.ls = lsdata.load(lsdata.ROUTE_FILES + ["Data.lua"])

    def test_routes_match_the_game_data(self):
        self.assertEqual(check_data.check(self.snap, self.ls), [])

    def test_data_lua_is_what_the_refresh_writes(self):
        self.assertEqual((lsdata.ROOT / "Data.lua").read_text(encoding="utf-8"), refresh_data.render_data_lua(self.snap, self.ls))

    def test_changed_materials_are_reported_in_the_data_and_the_text(self):
        self.snap["recipes"][SUPERIOR_MANA]["m"][8838] = 2
        found = check_data.check(self.snap, self.ls)
        self.assertTrue(any("(alternative): Superior Mana Potion" in p for p in found), found)
        self.assertTrue(any("says 55 Sungrass" in p for p in found), found)

    def test_removed_renamed_and_greyed_recipes_are_reported(self):
        r = self.snap["recipes"]
        del r[7183]                             # Elixir of Minor Defense
        r[3171]["name"] = "Elixir of Something"   # Elixir of Wisdom
        r[3452]["grey"] = 180                   # Mana Potion, used to 195
        found = " | ".join(check_data.check(self.snap, self.ls))
        for text in ("7183 is not in the game", "the game calls it Elixir of Something", "grey at 180"):
            self.assertIn(text, found)


if __name__ == "__main__":
    unittest.main()
