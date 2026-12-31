"""Writes Wares.lua: every craft that can be sold, with its materials, and where the recipe comes from when it isn't gear (Earn.lua).

    python tools/build_wares.py PAGES ItemSparse.csv SpellCooldowns.csv      PAGES: as for build_patterns.py, all eight professions

Materials, amounts, binding and cooldowns: the game's own data (tools/gamedata.json, wago.tools). Where recipes come from: Talents Forever
(CC BY 4.0), read as build_patterns.py does; gear is in Patterns.lua already.
"""
import collections
import csv
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_patterns import HOME, NOT_WORN, ROOT, SEASONAL, THE, rows, source      # noqa: E402

PROFS = ["alchemy", "blacksmithing", "cooking", "enchanting", "engineering", "firstaid", "leatherworking", "tailoring"]
GEAR = {"tailoring", "leatherworking", "blacksmithing", "engineering"}


def main():
    pages, sparse, cool = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
    data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["recipes"]
    items, paper, hours = {}, collections.defaultdict(list), {}
    with open(sparse, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            items[r["ID"]] = r
            m = re.match(r"(?:Pattern|Plans|Schematic|Recipe|Formula|Manual): (.*)", r["Display_lang"])
            if m:
                paper[m[1]].append(r["ID"])
    with open(cool, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            h = max(int(r["CategoryRecoveryTime"]), int(r["RecoveryTime"])) / 3600000
            if h >= 1:
                hours[r["SpellID"]] = round(h)
    sellers, out, count = {}, [], collections.Counter()
    for prof in PROFS:
        where = {}
        for name, skill, text in rows((pages / f"tf_{prof}.html").read_text(encoding="utf-8")):
            got = source(text)
            where.setdefault(name, (skill, got, "binds when picked up" in text or "binds on pickup" in text))
        lines = []
        for i, r in sorted(data.items(), key=lambda x: int(x[0])):
            made = r.get("makes")
            it = made and items.get(str(made[0]))
            if r["prof"] != prof or not it or it["Bonding"] in ("1", "4", "5") or not r["m"]:
                continue
            worn = prof in GEAR and it["InventoryType"] not in NOT_WORN
            skill, got, bound = where.get(r["name"], (0, None, False))
            tail = ""
            if got and not worn and not (got[0] == "A" and bound):
                kind, more = got
                if kind == "V":
                    who, cost, rep = more
                    if not who or any(w[0] in SEASONAL for w in who):
                        kind = None
                    else:
                        keys = [str(sellers.setdefault((w[0], THE.get(w[1], w[1]), {"Alliance": "A", "Horde": "H"}.get(w[2]) or HOME.get(w[1], "B")),
                                                       len(sellers) + 1)) for w in who]
                        more = f"{','.join(keys)}/{cost}/{rep}"
                if kind:
                    sheet = max(paper.get(r["name"]) or paper.get(r["name"].replace("Transmute: ", "Transmute "), ["0"]), key=int) if kind not in "TK" else "0"
                    # a vendor's price where the page has none: what the game itself asks
                    if kind == "V" and more.split("/")[1] == "" and sheet != "0":
                        a, _, c = more.split("/", 2)
                        more = f"{a}/{items[sheet]['BuyPrice']}/{c}"
                    tail = f"{sheet},{kind}{'b' if bound else ''}:{more}".rstrip(":")
                    count[prof, kind] += 1
            if not tail and not worn and not (got and got[0] == "K"):      # where from isn't known, but it may be for sale
                sheet = max(paper.get(r["name"]) or paper.get(r["name"].replace("Transmute: ", "Transmute "), ["0"]), key=int)
                if sheet != "0" and items[sheet]["Bonding"] != "1":
                    tail = f"{sheet},N"
                    count[prof, "N"] += 1
            mats = ",".join(f"{a}:{n}" for a, n in r["m"].items())
            lines.append(f"{i},{made[0]},{made[1]},{skill or r['learn']},{hours.get(i, 0)},{it['SellPrice']};{mats};{tail}")
        count[prof, "all"] = len(lines)
        out.append(f"  {prof} = [==[\n" + "\n".join(lines) + "\n]==],")
    who = "\n".join(f'  {{ "{k[0]}", "{k[1]}", "{k[2]}" }},' for k in sellers)
    (ROOT / "Wares.lua").write_text(f"""-- Made by tools/build_wares.py: don't edit. Every craft that can be sold and its materials (desktop edition only).
-- Materials, amounts and cooldowns: the game's own data. Where recipes come from: Talents Forever, https://talentsforever.com/professions
-- (CC BY 4.0), December 2026.
-- A line: recipe, item it makes, how many, skill, hours of cooldown (0: none), what a vendor pays for one; its materials; then for what isn't gear the recipe's own item
-- and where it comes from, as in Patterns.lua (K = known from the start, N = not known; gear is in Patterns.lua).
local _, LS = ...
LS.WARE_SELLERS = {{
{who}
}}
LS.WARES = {{
{chr(10).join(out)}
}}
""", encoding="utf-8")
    for k, v in sorted(count.items()):
        print(k, v)


if __name__ == "__main__":
    main()
