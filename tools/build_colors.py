"""Writes StepColors.lua: the skill where each recipe of the guide's routes turns yellow and grey, from tools/gamedata.json.
Start with: python tools/build_colors.py   (after a route or the game data changes)"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILES = [p for p in ROOT.glob("*.lua") if re.search(r"route|CHOICES|TRAINERSWAPS|ALTS", p.read_text(encoding="utf-8"))]


def build():
    recipes = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]
    named = set()
    for p in FILES:
        named |= {n.lower() for n in re.findall(r'name = "([^"]+)"', p.read_text(encoding="utf-8"))}
    colors = {}
    for r in recipes.values():
        name = (r.get("name") or "").lower()
        if name in named and r.get("yellow") and r.get("grey"):
            colors.setdefault(name, set()).add((r["yellow"], r["grey"]))
    rows = [f"{n}={y},{g}" for n, c in sorted(colors.items()) if len(c) == 1 for y, g in c]
    return ("-- Where the routes' recipes turn yellow and grey: name=yellow,grey. Written by tools/build_colors.py; don't edit by hand.\n"
            "local _, LS = ...\nLS.STEPCOLORS = {}\n"
            "for name, y, g in ([[\n" + "\n".join(rows) + "\n]]):gmatch(\"([^\\n]+)=(%d+),(%d+)\") do LS.STEPCOLORS[name] = { tonumber(y), tonumber(g) } end\n")


if __name__ == "__main__":
    (ROOT / "StepColors.lua").write_text(build(), encoding="utf-8", newline="\n")
    print("StepColors.lua written")
