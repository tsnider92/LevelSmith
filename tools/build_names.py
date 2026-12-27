"""Writes Locales/Names.lua: the game's own names, in every language LevelSmith speaks, for the items, recipes and zones LevelSmith mentions.

    python tools/build_names.py            uses the build in tools/gamedata.json

A name is included when it is a text of its own somewhere in the add-on's files, or stands in [square brackets] in a translation.
Run it after adding recipes, trainers, zones or translations. Source: wago.tools, as tools/refresh_data.py.
"""
import csv
import io
import json
import re
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGS = ["deDE", "frFR", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW"]             # the order of the columns; Locale.lua and tests/desktop/desktop.py know it too
# where a name is looked for, in this order: table, its name column
TABLES = [("ItemSparse", "Display_lang"), ("SpellName", "Name_lang"), ("AreaTable", "AreaName_lang"), ("UiMap", "Name_lang"),
          ("SkillLine", "DisplayName_lang"), ("TaxiNodes", "Name_lang")]


def table(name, build, lang):
    url = f"https://wago.tools/db2/{name}/csv?build={build}&locale={lang}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (addon data build)"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return {row["ID"]: row for row in csv.DictReader(io.StringIO(r.read().decode("utf-8")))}


def wanted():
    out = {}
    for line in (ROOT / "LevelSmith.toc").read_text(encoding="utf-8").splitlines():
        if not line.endswith(".lua") or line in ("Locales/Names.lua", "WalkMaps.lua"):
            continue
        for s in (ROOT / line).read_text(encoding="utf-8").splitlines():
            if s.lstrip().startswith("--"):
                continue
            if line.startswith("Locales/"):
                for n in re.findall(r"\[([^\[\]\"@]+)\]", s):
                    out.setdefault(n, None)
                continue
            for q in re.findall(r'"((?:[^"\\]|\\.)*)"', s):
                for n in [q] + q.split(", ") + re.findall(r"\d ([A-Z][a-z]+)\b", q):  # "2 Tigerseye"
                    out.setdefault(n, None)
                words = re.findall(r"[A-Za-z][\w'-]*|[^\sA-Za-z]+", q)            # names inside a sentence: two words or more
                for i, w in enumerate(words):
                    for j in range(i + 2, min(i + 7, len(words) + 1)):
                        if w[0].isupper() and words[j - 1][0].isupper():
                            out.setdefault(" ".join(words[i:j]), None)
            for i, n in re.findall(r'\[(\d+)\] = "([^"]+)"', s):  # an item with its id: exactly that one
                out[n] = i
    return out


def main():
    data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
    build = data["build"]
    names = wanted()
    recipes = {r["name"]: i for i, r in data["recipes"].items()}
    found = {}
    for name, col in TABLES:
        en = table(name, build, "enUS")
        loc = [table(name, build, x) for x in LANGS]
        by = {}
        for i, row in en.items():
            by.setdefault(row[col], i)
        if name == "SpellName":  # Advisor.lua puts the names of enchants together
            names.update({n: None for n in by if re.match(r"Enchant [\w -]+ - ", n) and n not in names})
        for n, item in names.items():
            i = item if name == "ItemSparse" and item in en else recipes.get(n) if name == "SpellName" and recipes.get(n) in en else by.get(n)
            if n in found or not re.search("[A-Za-z]{2}", n) or i is None:
                continue
            got = [t.get(i, {}).get(col, "") for t in loc]
            if any(got) and not any("|" in x for x in got):
                found[n] = ["" if x == n else x for x in got]
    lines = ["|".join([n] + v) for n, v in sorted(found.items()) if any(v)]
    (ROOT / "Locales" / "Names.lua").write_text(
        f"-- Made by tools/build_names.py from the game's data, build {build}: don't edit. English|" + "|".join(LANGS) + "; empty = the same.\n"
        "local _, LS = ...\nLS.NAMES = [==[\n" + "\n".join(lines) + "\n]==]\n", encoding="utf-8")
    print(len(lines), "names")


if __name__ == "__main__":
    main()
