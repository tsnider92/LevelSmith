"""Writes Travel.lua: flight masters, flights, boats, zeppelins, skyships and the tram, from the game's data (desktop edition only).

    python tools/build_travel.py            uses the build in tools/gamedata.json

Source: wago.tools (TaxiNodes, TaxiPath, TaxiPathNode, UiMap, UiMapAssignment). Which side may board what, and the names of the docks,
are below: the game's tables don't say it.
"""
import csv
import io
import json
import math
import urllib.request
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FLY = 30.0                # yards a second, flight masters' mounts and ships alike
WAIT = 60                 # seconds a ship lies in the dock
# transport path -> kind, side (A, H or B for both), docks in the order the path stops at them, does it turn back (or go round)
SHIPS = {
    241: ("boat", "B", ["Ratchet", "Booty Bay"]),
    285: ("zeppelin", "H", ["Grom'gol Base Camp", "Orgrimmar"]),
    292: ("boat", "A", ["Menethil Harbor", "Theramore Isle"]),
    293: ("boat", "A", ["Rut'theran Village", "Auberdine"]),
    301: ("zeppelin", "H", ["Grom'gol Base Camp", "Undercity"]),
    302: ("zeppelin", "H", ["Orgrimmar", "Undercity"]),
    303: ("boat", "A", ["Feathermoon Stronghold", "The Forgotten Coast"]),
    11167: ("boat", "A", ["Menethil Harbor", "Southshore", "Auberdine"]),
    11391: ("boat", "B", ["Steamwheedle Port", "Powderfuse Port"]),
    11398: ("skyship", "B", ["Dalaran", "Valanaar"]),
    11457: ("skyship", "B", ["Thunder Bluff", "Valanaar"]),
    11616: ("boat", "A", ["Auberdine", "Stormwind City"]),
}
DOCK_MAP = {"Ratchet": 1413, "Booty Bay": 1434, "Grom'gol Base Camp": 1434, "Orgrimmar": 1411, "Menethil Harbor": 1437, "Theramore Isle": 1445,
            "Rut'theran Village": 1438, "Auberdine": 1439, "Undercity": 1420, "The Forgotten Coast": 1444, "Feathermoon Stronghold": 1444,
            "Southshore": 1424, "Steamwheedle Port": 1446, "Powderfuse Port": None, "Dalaran": 1416, "Valanaar": 2521, "Thunder Bluff": 1412,
            "Stormwind City": 1453, "Ironforge": 1455}
# the Deeprun Tram's doors: continent, x, y
TRAM = [("Ironforge", 0, -4838.95, -1318.46), ("Stormwind City", 0, -8364.57, 535.98)]
TRAM_SECONDS = 150
JUMP = 2500               # yards: further than this between two points, the ship is moved there at once


def table(name, build):
    req = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?build={build}", headers={"User-Agent": "Mozilla/5.0 (addon data build)"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return list(csv.DictReader(io.StringIO(r.read().decode("utf-8"))))


def thin(points, tolerance):
    """The line with the points left out that hardly bend it (Douglas-Peucker)."""
    if len(points) < 3:
        return points
    (ax, ay), (bx, by) = points[0], points[-1]
    size = math.hypot(bx - ax, by - ay)
    far, at = 0, 0
    for i, (x, y) in enumerate(points[1:-1], 1):
        d = abs((bx - ax) * (ay - y) - (ax - x) * (by - ay)) / size if size else math.hypot(x - ax, y - ay)
        if d > far:
            far, at = d, i
    if far <= tolerance:
        return [points[0], points[-1]]
    return thin(points[:at + 1], tolerance)[:-1] + thin(points[at:], tolerance)


def length(points):
    return sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(points, points[1:]))


def main():
    build = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))["build"]
    nodes, paths, steps = table("TaxiNodes", build), table("TaxiPath", build), table("TaxiPathNode", build)
    zones = {int(r["ID"]): r["Name_lang"] for r in table("UiMap", build) if r["Type"] == "3"}
    box = {}
    for r in table("UiMapAssignment", build):
        if r["OrderIndex"] == "0" and int(r["UiMapID"]) in zones:
            box[int(r["UiMapID"])] = (int(r["MapID"]), *(float(r[f"Region_{i}"]) for i in (0, 1, 3, 4)))

    def on_map(m, c, x, y):
        cont, x0, y0, x1, y1 = box[m]
        assert cont == c, (m, zones[m], c)
        return round((y1 - y) / (y1 - y0) * 100, 1), round((x1 - x) / (x1 - x0) * 100, 1)

    def zone_of(name, c, x, y):
        word = name.rsplit(", ", 1)[-1].removeprefix("The ")
        for m, z in zones.items():
            if m in box and z.removeprefix("The ").startswith(word):
                mx, my = on_map(m, c, x, y)
                if 0 <= mx <= 100 and 0 <= my <= 100:
                    return m
        inside = [(m, b) for m, b in box.items() if b[0] == c and b[1] <= x <= b[3] and b[2] <= y <= b[4]]
        return min(inside, key=lambda e: (e[1][3] - e[1][1]) * (e[1][4] - e[1][2]))[0]

    by_path = defaultdict(list)
    for r in steps:
        by_path[int(r["PathID"])].append(r)
    for rows in by_path.values():
        rows.sort(key=lambda r: int(r["NodeIndex"]))
    used = {r["FromTaxiNode"] for r in paths} | {r["ToTaxiNode"] for r in paths}

    out = ["-- Made by tools/build_travel.py from the game's data, build %s: don't edit." % build, "local _, LS = ...", "",
           "-- flight masters: id = { name, side, continent, x, y (world), map, x, y (on that map) }", "LS.FLIGHTS = {"]
    masters = {}
    for r in nodes:
        i, name, flags = int(r["ID"]), r["Name_lang"], int(r["Flags"]) & 3
        if not flags or int(r["CharacterBitNumber"]) <= 0 or r["ID"] not in used or name.startswith(("zz", "Quest")):
            continue
        c, x, y = int(r["ContinentID"]), float(r["Pos_0"]), float(r["Pos_1"])
        if c not in (0, 1):
            continue
        m = zone_of(name, c, x, y)
        masters[i] = name
        out.append('  [%d] = { "%s", "%s", %d, %.0f, %.0f, %d, %s, %s },' % (i, name, " AHB"[flags], c, x, y, m, *on_map(m, c, x, y)))
    out += ["}", "", "-- flights: { from, to, seconds, the line in between (world x, y, ...) }", "LS.FLIGHTPATHS = {"]
    for p in paths:
        a, b = int(p["FromTaxiNode"]), int(p["ToTaxiNode"])
        rows = by_path.get(int(p["ID"]))
        if a in masters and b in masters and rows and len({r["ContinentID"] for r in rows}) == 1:
            line = [(float(r["Loc_0"]), float(r["Loc_1"])) for r in rows]
            bends = thin(line, 90)[1:-1]
            out.append("  { %d, %d, %.0f, { %s } }," % (a, b, length(line) / FLY, ", ".join("%.0f, %.0f" % q for q in bends)))
    out += ["}", "", "-- ships and the tram: { kind, side, from, to, seconds with the wait, the line: { continent, x, y, ... } for each continent it crosses }",
            "-- from and to: { name, continent, x, y (world), map, x, y (on that map) }", "LS.SHIPS = {"]

    def dock(name, c, x, y):
        m = DOCK_MAP[name] or zone_of("?", c, x, y)
        return '{ "%s", %d, %.0f, %.0f, %d, %s, %s }' % (name, c, x, y, m, *on_map(m, c, x, y))

    for path, (kind, side, names) in SHIPS.items():
        rows = by_path[path]
        points = [(int(r["ContinentID"]), float(r["Loc_0"]), float(r["Loc_1"])) for r in rows]
        stops = []
        for i, r in enumerate(rows):
            if float(r["Delay"]) > 0 and all(math.dist(points[i][1:], points[j][1:]) > 100 or points[i][0] != points[j][0] for j in stops):
                stops.append(i)
        assert len(stops) == len(names), (path, len(stops))
        trips = []
        for n, i in enumerate(stops):
            j = stops[(n + 1) % len(stops)]
            way = points[i:j + 1] if j > i else points[i:] + points[:j + 1]
            parts = []
            for c, x, y in way:
                if not parts or parts[-1][0] != c or math.dist(parts[-1][1][-1], (x, y)) > JUMP:
                    parts.append((c, []))
                parts[-1][1].append((x, y))
            trips.append((names[n], names[(n + 1) % len(names)], points[i], points[j], parts, sum(length(q) for _, q in parts) / FLY))
        round_trip = sum(t[5] for t in trips) + WAIT * len(trips)
        for a, b, pa, pb, parts, seconds in trips:
            lines = ", ".join("{ %d, %s }" % (c, ", ".join("%.0f, %.0f" % q for q in thin(q_, 60))) for c, q_ in parts)
            out.append('  { "%s", "%s", %s, %s, %.0f, { %s } },' % (kind, side, dock(a, *pa), dock(b, *pb), seconds + round_trip / 2, lines))
    for a, b in (TRAM, TRAM[::-1]):
        out.append('  { "tram", "A", %s, %s, %d, { { 0, %.0f, %.0f, %.0f, %.0f } } },' % (dock(*a), dock(*b), TRAM_SECONDS, *a[2:], *b[2:]))
    out.append("}")
    (ROOT / "Travel.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(len(masters), "flight masters")


if __name__ == "__main__":
    main()
