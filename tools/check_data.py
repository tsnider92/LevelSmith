"""Checks every recipe the routes use against tools/gamedata.json, offline. Exit code 1 if anything is outdated.

    python tools/check_data.py

Compares names, professions, materials, how many a craft makes and the skill each recipe goes grey at, plus the material
counts quoted in the routes' notes. Refresh the snapshot first with refresh_data.py.
"""
import json
import re
import sys

import lsdata


def load_snapshot():
    snap = json.loads(lsdata.SNAPSHOT.read_text(encoding="utf-8"))
    snap["recipes"] = {int(k): {**v, "m": {int(i): n for i, n in v["m"].items()}} for k, v in snap["recipes"].items()}
    snap["items"] = {int(k): v for k, v in snap["items"].items()}
    return snap


def check(snap, ls):
    recipes, items = snap["recipes"], snap["items"]
    problems = []

    def mats(m):
        return ", ".join(f"{n} {items.get(i, 'item ' + str(i))}" for i, n in sorted(m.items()))

    used = lsdata.route_recipes(ls)
    for r in used:
        game = recipes.get(r["spell"])
        label = f"{r['where']}: {r['name'] or (game or {}).get('name') or r['spell']}"
        if not game:
            problems.append(f"{label}: recipe {r['spell']} is not in the game")
            continue
        if game["prof"] != r["prof"]:
            problems.append(f"{label}: the game has it under {game['prof']}")
        if r["name"] and game["name"].lower() not in [n.lower() for n in [r["name"], *r["try"]]]:
            problems.append(f"{label}: the game calls it {game['name']}")
        if game["m"] != r["m"]:
            problems.append(f"{label}: LevelSmith says {mats(r['m'])}; the game says {mats(game['m'])}")
        if r["kind"] != "side" and game["grey"] < r["to"]:
            problems.append(f"{label}: grey at {game['grey']}")
        makes = game.get("makes")
        if r["makes"] and makes != [r["makes"], r["makesN"] or 1]:
            problems.append(f"{label}: the game makes {makes}, LevelSmith {[r['makes'], r['makesN'] or 1]}")
    output = lsdata.plain(ls.OUTPUT)
    for r in used:
        makes = recipes.get(r["spell"], {}).get("makes")
        if r["kind"] != "alternative" and output.get(r["spell"]) != makes:
            problems.append(f"{r['where']}: Data.lua's output for {r['spell']} is {output.get(r['spell'])}, the game's {makes}")
    problems += check_texts(snap, ls)
    return problems


def notes(snap, ls):
    """The game's own minimum skill, where it is above the step's start. Not a failure: the field is unreliable (it says 125
    for Heavy Sharpening Stone, which is grey at 115), and what a trainer asks for is not in the client's tables."""
    for r in lsdata.route_recipes(ls):
        game = snap["recipes"].get(r["spell"])
        if game and r["kind"] != "side" and game["learn"] > r["from"]:
            yield f"{r['where']}: {game['name']} may need skill {game['learn']} to learn. Check in game."


def quotes(snap, ls):
    """(where, crafts, recipe, {itemID: quoted count}) for texts like "55 Superior Mana Potion (55 Sungrass, 55 Blindweed)"
    "Rage Potion (24: 24 Sharp Claw)", or "Rage Potion (1 Sharp Claw)", which quotes one craft."""
    ids = {}
    for i, n in snap["items"].items():
        ids.setdefault(n.lower(), i)
    for where, text in lsdata.route_texts(ls):
        prof = where.split()[0]
        for m in re.finditer(r"\(([^()]*)\)", text):
            before = text[:m.start()].rstrip()
            hits = [r for r in snap["recipes"].values()
                    if r["prof"] == prof and re.search(r"\b" + re.escape(r["name"].split(" - ")[-1]) + "s?$", before, re.I)]
            quoted = {}
            for part in re.split(r",| and ", m.group(1).split(":")[-1]):
                q = re.fullmatch(r"\s*(\d+) (.+?)(?: each)?\s*", part)
                item = q and (ids.get(q[2].lower()) or ids.get(q[2].lower().removesuffix("s")))
                if item:
                    quoted[item] = int(q[1])
            if not hits or not quoted:
                continue
            recipe = max(hits, key=lambda r: len(r["name"]))
            name = recipe["name"].split(" - ")[-1]
            count = (re.search(r"(\d+) (?:\w+ - )?" + re.escape(name) + "s?$", before, re.I)
                     or re.match(r"(\d+): ", m.group(1)))
            each = re.search(r" each\s*$", m.group(1))
            yield where, 1 if each or not count else int(count[1]), recipe, quoted


def check_texts(snap, ls):
    out = []
    for where, crafts, recipe, quoted in quotes(snap, ls):
        for item, n in quoted.items():
            right = recipe["m"].get(item, 0) * crafts
            if n != right:
                out.append(f"{where}: says {n} {snap['items'][item]} for {crafts} {recipe['name']}; the game's recipe takes {right}")
    return out


def main():
    snap = load_snapshot()
    _, ls = lsdata.load(lsdata.ROUTE_FILES + ["Data.lua"])
    problems = check(snap, ls)
    for p in problems:
        print("OUTDATED  " + p)
    for n in notes(snap, ls):
        print("NOTE      " + n)
    n = len(lsdata.route_recipes(ls))
    print(f"{n} route entries and {len(list(quotes(snap, ls)))} quoted recipes checked against build {snap['build']}: "
          + (f"{len(problems)} to correct" if problems else "all match"))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
