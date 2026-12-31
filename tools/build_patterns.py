"""Writes Patterns.lua: where the recipes for craftable gear come from (tailoring, leatherworking, blacksmithing, engineering).

    python tools/build_patterns.py PAGES ItemSparse.csv        PAGES: a folder with tf_<profession>.html, saved from
                                                               https://talentsforever.com/professions/<profession>

Facts from Talents Forever (CC BY 4.0, credited in Patterns.lua and README.md): skill, who teaches, sells or drops a recipe. Items and
recipe ids: tools/gamedata.json and the game's own ItemSparse table (wago.tools), as tools/refresh_data.py.
Left out: recipes nobody has found yet, and gear whose materials nobody has found.
"""
import collections
import csv
import html
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROFS = ["tailoring", "leatherworking", "blacksmithing", "engineering"]
NOT_WORN = {"0", "4", "18", "19", "24", "27"}                   # not equipped, shirt, bag, tabard, ammo, quiver
RANK = {"Friendly": 5, "Honored": 6, "Revered": 7, "Exalted": 8}
SEASONAL = {"Penney Copperpinch", "Wulmort Jinglepocket"}      # only there for Winter Veil
HOME = {"Mulgore": "H", "Orgrimmar": "H", "Undercity": "H", "Stormwind City": "A", "Ironforge": "A", "Darnassus": "A"}
THE = {"Barrens": "The Barrens", "Hinterlands": "The Hinterlands", "Deadmines": "The Deadmines"}
CAMP = "Durotar Supply and Logistics or the Azeroth Commerce Authority"


def rows(page):
    for m in re.finditer(r'<li data-n="[^"]*" data-l="(\d*)"[^>]*>(.*?)</li>', page, re.S):
        name = re.search(r'class="nm[^"]*">(.*?)</span>', m[2], re.S)
        src = re.search(r'<span class="mt">(.*)</span>', m[2], re.S)
        plain = [html.unescape(re.sub(r"<[^>]+>", "", x[1])) if x else "" for x in (name, src)]
        yield re.sub("New$", "", plain[0]), int(m[1] or 0), plain[1]


def coin(t):
    n = sum(int(a) * {"g": 10000, "s": 100, "c": 1}[u] for a, u in re.findall(r"(\d+)([gsc])\b", t))
    return n


def tidy(kind, text):
    """The name to show of a mob or a quest, or None when the source only says something vague."""
    text = re.sub(r"from a guide.*|ForeverDB$", "", text)
    if kind == "Q":
        m = re.search(r"'([^']+(?:'s [^']+)?)'", text) or re.search(r"quest (.+?) \(\d", text) or re.search(r"^([A-Z][^(,;]+?)(?: \((?:level )?\d|$)", text)
        return m and m[1]
    names = [x.strip() for x in re.split(r", | and |; ", re.sub(r"( and (others|one more|\d+ more).*| \([a-z].*)", "", text))]
    names = [re.sub(r" *\((?:\d.*)?$", "", x) for x in names]
    names = [x for x in names if x and re.match(r"[A-Z]", x) and "Auction" not in x]
    return ", ".join(names[:2]) or None


def source(t):
    """(kind, details) of a recipe, or None. Kinds: K known, T trainer, V vendor, D drop, Q quest, A auction house."""
    if "found no way to make it" in t:
        return None
    if "teaches it" in t:
        return "T", ""
    if "Known from the start" in t:
        return "K", ""
    m = re.search(r"Sold by (.*)", t)
    if m:
        s = m[1]
        who = re.findall(r"(?:^|and |among them |, or |, )([A-Z][^,()]*?),? (?:outside )?in (?:the )?([A-Z][A-Za-z' ]*?)(?: \((Alliance|Horde|neutral)\))?(?=[,.(]| and |s?seen|\d|$)", s)
        price = re.search(r"((?:\d+[gsc] ?)+)", s)
        favor = re.search(r"(\d+) Merchant's Favor", s)
        token = re.search(r"\), (\d+ [A-Z][A-Za-z' ]+)|, (\d+ [A-Z][A-Za-z' ]+?)\.", s)
        rep = re.search(r"(Friendly|Honored|Revered|Exalted) with (?:the )?(.*?)(?:\.|\d guides|seen in|$)", s)
        cost = favor and favor[1] + "F" or price and str(coin(price[1])) or token and (token[1] or token[2]) or ""
        r = ""
        if rep:
            r = str(RANK[rep[1]]) + ("" if rep[2] == CAMP else rep[2])
        guide = re.search(r"^([A-Z][^,()]*), (?:.*, )?((?:the )?[A-Z][A-Za-z' ]*?) \((Alliance|Horde|neutral)[^)]*\)(?:; (.*?) (Friendly|Honored|Revered|Exalted))?", s)
        if not who and guide:
            who = [(guide[1], re.sub("^the ", "", guide[2]), guide[3])]
            r = str(RANK[guide[5]]) + guide[4] if guide[4] else ""
        return "V", (who, cost, r)
    m = re.search(r"(?:Seen dropping from|Drops from) (.*?)(?:\.|\d guides|seen in|$)", t)
    if m:
        name = tidy("D", m[1])
        return ("D", name) if name else ("A", "")
    m = re.search(r"(?:A quest reward|From a quest|quest reward): (.*?)(?:\.|\d guides|seen in|$)", t)
    if m:
        name = tidy("Q", m[1])
        return ("Q", name) if name else None
    if "Auction House" in t:
        return "A", ""
    return None


def main():
    pages, sparse = Path(sys.argv[1]), sys.argv[2]
    data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]
    items, paper = {}, collections.defaultdict(list)
    with open(sparse, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            items[r["ID"]] = r
            m = re.match(r"(?:Pattern|Plans|Schematic): (.*)", r["Display_lang"])
            if m:
                paper[m[1]].append(r["ID"])
    sellers, out, odd, count = {}, [], [], collections.Counter()
    for prof in PROFS:
        by = collections.defaultdict(list)
        for i, r in data.items():
            if r["prof"] == prof:
                by[r["name"]].append(i)
        lines = []
        for name, skill, text in rows((pages / f"tf_{prof}.html").read_text(encoding="utf-8")):
            ids = [i for i in by.get(name, []) if data[i].get("makes") and items.get(str(data[i]["makes"][0]), {}).get("InventoryType", "0") not in NOT_WORN]
            if not ids:
                continue
            got = source(text)
            count[prof, got and got[0]] += 1
            if not got:
                odd.append((prof, name, text.split(" · ", 1)[-1][-170:]))
                continue
            kind, more = got
            if kind == "K":
                continue
            bound = "binds when picked up" in text or "binds on pickup" in text
            if kind == "A" and bound:
                continue
            if kind == "V":
                who, cost, rep = more
                if not who:
                    odd.append((prof, name, text[-200:]))
                    continue
                if any(w[0] in SEASONAL for w in who):
                    continue
                keys = []
                for w in who:
                    k = (w[0], THE.get(w[1], w[1]), {"Alliance": "A", "Horde": "H"}.get(w[2]) or HOME.get(w[1], "B"))
                    keys.append(str(sellers.setdefault(k, len(sellers) + 1)))
                more = f"{','.join(keys)}/{cost}/{rep}"
            i = max(ids, key=int) if len(ids) > 1 else ids[0]
            made = data[i]["makes"][0]
            sheet = max(paper.get(name, ["0"]), key=int) if kind != "T" else "0"
            lines.append(f"{i},{made},{skill},{items[str(made)]['RequiredLevel']},{sheet},{kind}{'b' if bound else ''}:{more}".rstrip(":"))
        out.append(f"  {prof} = [==[\n" + "\n".join(lines) + "\n]==],")
    who = "\n".join(f'  {{ "{k[0]}", "{k[1]}", "{k[2]}" }},' for k in sellers)
    (ROOT / "Patterns.lua").write_text(f"""-- Made by tools/build_patterns.py: don't edit. Where recipes for craftable gear come from (desktop edition only).
-- Source: Talents Forever, https://talentsforever.com/professions (CC BY 4.0), December 2026; items and recipes: the game's own data.
-- A line: recipe, item it makes, skill, level to wear it, the recipe's own item (0: none), then where it comes from; b = binds when picked up:
--   T trainer    V sellers/price/reputation (F = Merchant's Favor; 5 friendly to 8 exalted, then with whom; nobody = the merchants' camps)
--   D who drops it    Q the quest    A seen on the auction house only
local _, LS = ...
LS.PATTERN_SELLERS = {{
{who}
}}
LS.PATTERNS = {{
{chr(10).join(out)}
}}
""", encoding="utf-8")
    for k, v in sorted(count.items(), key=str):
        print(k, v)
    for o in odd:
        print("left out:", *o)


if __name__ == "__main__":
    main()
