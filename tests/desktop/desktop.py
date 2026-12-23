"""Desktop LevelSmith in the stand-in for the game (tests/thor/world.lua), alone, as a desktop player has it: its windows can be read,
clicked, drawn and measured. It isn't the real client: see the note at the top of world.lua.
"""
import json
import sys
import tempfile
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tests" / "thor"))
from thor import Thor, measure  # noqa: E402


class Desktop(Thor):
    """One login. `saved`: Lua run before the add-on loads (saved settings). `prices`: { item: copper } as Auctionator would have them."""

    def __init__(self, saved=None, prices=None, **me):
        self.dir = tempfile.TemporaryDirectory()
        self.read, self.parts, self.sent = 0, [], []
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        g = self.g = self.lua.globals()
        g.MEASURE = measure
        data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
        to = self.lua.table_from
        g.ITEMS = to({int(k): v for k, v in data["items"].items()})
        g.RECIPES = to({int(k): to({"prof": r["prof"], "learn": r["learn"], "yellow": r["yellow"], "grey": r["grey"], "name": r["name"],
                                    "mats": to({int(i): n for i, n in r["m"].items()}), "makes": (r.get("makes") or [None])[0],
                                    "makesN": (r.get("makes") or [None, 1])[1]})
                        for k, r in data["recipes"].items() if r.get("yellow") is not None and r.get("grey") is not None})
        self.lua.execute((ROOT / "tests" / "thor" / "world.lua").read_text(encoding="utf-8"))
        for k, v in me.items():
            g.ME[k] = v
        if prices:
            g.PRICES = to(prices)
            self.lua.execute("Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return PRICES[id] end } } }")
        if saved:
            self.lua.execute(saved)
        self.load({"LevelSmith": ROOT})
        self.wait(2)

    def __del__(self):
        self.dir.cleanup()

    def know(self, prof, upto):
        """Learns every recipe of a profession that a trainer teaches up to a skill."""
        for i, r in self.g.RECIPES.items():
            if r.prof == prof and (r.learn or 0) <= upto:
                self.g.KNOW(i)

    def rect(self, name):
        """left, bottom, width, height of a named window on the screen, or None when it isn't showing."""
        f = self.g[name]
        return self.g.RECT(f) if f and f.IsVisible(f) else None
