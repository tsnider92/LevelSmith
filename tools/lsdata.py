"""Loads LevelSmith's own Lua files (Lua 5.1, like the game) outside the game, for the data tools and the tests."""
from pathlib import Path

from lupa.lua51 import LuaRuntime, lua_type

ROOT = Path(__file__).resolve().parent.parent
SNAPSHOT = ROOT / "tools" / "gamedata.json"
TOC = [line for line in (ROOT / "LevelSmith.toc").read_text(encoding="utf-8").splitlines() if line.endswith(".lua")]
ROUTE_FILES = TOC[:TOC.index("Data.lua")]           # the professions' own files
LOGIC_FILES = TOC[:TOC.index("Theme.lua")]          # ... with Data.lua and everything that computes but draws nothing


def load(files, setup=""):
    """Runs the addon files in order with a shared LS table. `setup` is Lua run first, to stand in for the game's API."""
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(setup)
    ls = lua.table()
    run = lua.eval("function(src, name, ls) return assert(loadstring(src, '@' .. name))('LevelSmith', ls) end")
    for name in files:
        run((ROOT / name).read_text(encoding="utf-8"), name, ls)
    return lua, ls


def plain(value):
    """A Lua value as Python: a 1..n table becomes a list, any other table a dict."""
    if lua_type(value) != "table":
        return value
    keys = list(value.keys())
    if keys and sorted(map(str, keys)) == sorted(str(i) for i in range(1, len(keys) + 1)):
        return [plain(value[i]) for i in range(1, len(keys) + 1)]
    return {k: plain(v) for k, v in value.items()}


def reagents(mats):
    """{ {itemID, count}, ... } as {itemID: count}."""
    return {int(i): int(n) for i, n in (mats or [])}


def crafting(ls):
    """The professions that craft, by key. Gathering ones (gather = ...) have routes too, but no recipes."""
    return {k: ls.PROFS[k] for k in sorted(ls.PROFS.keys()) if not ls.PROFS[k].gather}


def route_recipes(ls):
    """Every recipe the routes name, one dict each: the steps, their side recipes, and the priced alternatives of Data.lua."""
    ids = plain(ls.RECIPEID) if ls.RECIPEID else {}
    out = []

    def spell_of(prof, spell, name):
        return spell or (ids.get(prof, {}).get(name.lower()) if name else None)

    for prof, p in crafting(ls).items():
        for step in p.route.values():
            lo, hi, spell, crafts = step[1], step[2], step[3], step[4]
            where = f"{prof} {lo}-{hi}"
            out.append({"kind": "step", "prof": prof, "where": where, "from": lo, "to": hi, "crafts": crafts,
                        "name": step.name, "spell": spell_of(prof, spell, step.name), "named": not spell,
                        "try": plain(step.tryNames) or [], "m": reagents(plain(step.m)),
                        "makes": step.makes, "makesN": step.makesN})
            for side in (step.also.values() if step.also else []):
                out.append({"kind": "side", "prof": prof, "where": where + " (also)", "from": lo, "to": hi,
                            "crafts": side.crafts, "name": side.name, "spell": spell_of(prof, side.spell, side.name),
                            "named": not side.spell, "try": [], "m": reagents(plain(side.m)),
                            "makes": side.makes, "makesN": side.makesN})
    for prof, alts in (plain(ls.ALTS) if ls.ALTS else {}).items():
        for span, a in alts.items():
            lo, hi = map(int, span.split("-"))
            out.append({"kind": "alternative", "prof": prof, "where": f"{prof} {span} (alternative)", "from": lo, "to": hi,
                        "crafts": a["crafts"], "name": a["name"], "spell": a["spell"], "named": False, "try": [],
                        "m": reagents(a["m"]), "makes": None, "makesN": None})
    return out


def route_texts(ls):
    """(where, text) for every note and alternative a player reads, since those quote material counts too."""
    for prof, p in crafting(ls).items():
        for step in p.route.values():
            where = f"{prof} {step[1]}-{step[2]}"
            if step.note:
                yield where + " note", step.note
            if step.alt:
                yield where + " alternative text", step.alt[2]
