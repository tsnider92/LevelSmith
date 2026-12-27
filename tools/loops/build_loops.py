"""Makes FarmLoops.lua: walkable rounds through the areas where herbs, ore and cloth are.

    python3 tools/loops/build_loops.py WORKDIR AreaTable.csv UiMapAssignment.csv

WORKDIR is the one tools/walkmaps/build.sh filled with the game's terrain files. Which areas hold what is in areas.txt and zones.txt; the
ground an area covers comes from the terrain (every 33-yard chunk carries its area), and the walks between the stops from Walk.lua.
"""
import csv
import json
import math
import random
import struct
import sys
from collections import defaultdict
from multiprocessing import Pool
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
MIDDLE, TILE = 17066.6666, 533.33333
WORLD = {"ek": 0, "kal": 1}
LONGEST = 4000                                       # yards round, in straight lines
FURTHEST = 5600                                      # yards round, as you walk
FEWEST = 40                                          # places: a second round in the zone has at least as many


def rows(name):
    for line in (HERE / name).read_text(encoding="utf-8").splitlines():
        if line and line[0] != "#":
            yield [part.strip() for part in line.split("|")]


def chunks(work, world):
    """{ area id: [(x, y, dry), ...] } of every terrain chunk of a continent."""
    out = defaultdict(list)
    for line in open(work / f"{world}.tiles"):
        tx, ty, name = line.split()[:3]
        path = work / "f" / name
        if not path.exists():
            continue
        data, at, tile, water = path.read_bytes(), 0, [], {}
        while at + 8 <= len(data):
            magic, size = struct.unpack_from("<4sI", data, at)
            if magic == b"O2HM":                                     # the highest water of each chunk
                for n in range(256):
                    first, layers = struct.unpack_from("<2I", data, at + 8 + n * 12)
                    tops = [struct.unpack_from("<f", data, at + 8 + first + k * 24 + 8)[0] for k in range(layers)]
                    if tops:
                        water[n % 16, n // 16] = max(tops)
            if magic == b"KNCM":
                _, ix, iy = struct.unpack_from("<3I", data, at + 8)
                area, = struct.unpack_from("<I", data, at + 8 + 0x34)
                height, sub = struct.unpack_from("<f", data, at + 8 + 0x70)[0], at + 8 + 128
                while sub + 8 <= at + 8 + size:
                    kind, length = struct.unpack_from("<4sI", data, sub)
                    if kind == b"TVCM":
                        height += sum(struct.unpack_from("<145f", data, sub + 8)) / 145
                        break
                    sub += 8 + length
                tile.append((area, ix, iy, height))
            at += 8 + size
        for area, ix, iy, height in tile:
            x, y = round(MIDDLE - (int(ty) + (iy + .5) / 16) * TILE), round(MIDDLE - (int(tx) + (ix + .5) / 16) * TILE)
            out[area].append((x, y, height > water.get((ix, iy), -math.inf)))
    return out


def far(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def length(tour):
    return sum(far(tour[i], tour[(i + 1) % len(tour)]) for i in range(len(tour)))


def shortest(points):
    """The stops in a good order: nearest next, then crossings taken out."""
    if len(points) < 4:
        return points
    tour, rest = [points[0]], points[1:]
    while rest:
        near = min(rest, key=lambda q: far(tour[-1], q))
        rest.remove(near)
        tour.append(near)
    again = True
    while again:
        again = False
        for i in range(len(tour) - 1):
            for j in range(i + 2, len(tour) - (i == 0)):
                a, b, c, d = tour[i], tour[i + 1], tour[j], tour[(j + 1) % len(tour)]
                if far(a, c) + far(b, d) < far(a, b) + far(c, d) - .1:
                    tour[i + 1:j + 1] = tour[i + 1:j + 1][::-1]
                    again = True
    return tour


def middles(cells, n):
    """n stops spread over an area, each on ground you can walk to."""
    centres = random.sample(cells, n)
    for _ in range(12):
        groups = [[] for _ in centres]
        for p in cells:
            groups[min(range(n), key=lambda i: far(centres[i], p))].append(p)
        centres = [(sum(p[0] for p in g) / len(g), sum(p[1] for p in g) / len(g)) if g else c for g, c in zip(groups, centres)]
    return [min(cells, key=lambda p: far(p, c)) for c in centres]


def rounds(row):
    from lupa.lua51 import LuaRuntime
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("LS={} function CreateFrame() return {Hide=function()end,Show=function()end,SetScript=function()end} end function debugprofilestop() return 0 end")
    for name in ("WalkMaps.lua", "Walk.lua"):
        lua.eval("function(s) return assert(loadstring(s))('LevelSmith', LS) end")((ROOT / name).read_text(encoding="utf-8"))
    ls = lua.globals().LS
    world, zone, ui, kind, areas, ground = row
    random.seed(4)

    def spot(p):
        return lua.table(WORLD[world], p[0], p[1])
    cloth, wide = kind.startswith("cloth"), kind.endswith("open")
    cells = {}
    for name, (count, all_) in areas.items():
        dry = [p for p in all_ if p[2]]
        if not dry:
            print(name, "in", zone, "is under water")
            continue
        cells[name] = count, random.sample(dry, min(len(dry), 260)), len(dry)
    every = [p for _, c, _ in cells.values() for p in c]
    best = None
    for seed in random.sample(every, min(6, len(every))):                # the ground most of it can be walked to from
        flood = ls.WalkFlood(spot(seed))
        if flood:
            ok = sum((ls.WalkYards(flood, spot(p)) or 1e9) < 1e8 for p in random.sample(every, min(60, len(every))))
            if not best or ok > best[0]:
                best = ok, flood
    points = []
    for name, (count, some, size) in cells.items():
        some = [p for p in some if (ls.WalkYards(best[1], spot(p)) or 1e9) < 1e8]
        if not some:
            print("no way to", name, "in", zone)
            continue
        n = max(3, min(6, round(size / 25))) if cloth else 14 if wide else max(1, min(4, round(size / 110)))
        n = min(n, len(some))
        points += [(p[0], p[1], name, count / n) for p in middles(some, n)]
    out = []
    for turn in (1, 2):
        if len(points) < (3 if cloth else 4) or turn == 2 and sum(p[3] for p in points) < FEWEST:
            break
        tour = shortest(points)
        while length(tour) > LONGEST and len(tour) > 3:                  # leave out the stops that cost the most way for what grows there
            whole = length(tour)
            worst = min(tour, key=lambda q: q[3] / max(1, whole - length([p for p in tour if p is not q])))
            tour = shortest([p for p in tour if p is not worst])
        while True:                                                      # the real walks: out with stops behind a mountain
            walks = [ls.WalkFind(spot(p), spot(tour[(i + 1) % len(tour)])) for i, p in enumerate(tour)]
            walks = [w[1] if w else math.inf for w in walks]
            yards = sum(walks)
            if yards <= FURTHEST or len(tour) <= 3:
                break
            worst = max(range(len(tour)), key=lambda i: walks[i - 1] + walks[i] - far(tour[i - 1], tour[(i + 1) % len(tour)]))
            tour = shortest(tour[:worst] + tour[worst + 1:])
        print(zone, kind, "stops", len(tour), "places", round(sum(p[3] for p in tour)), "yards", yards)
        if yards <= FURTHEST:
            out.append((zone, int(ui), WORLD[world], kind, round(yards), round(sum(p[3] for p in tour)), [p[:3] for p in tour]))
        points = [p for p in points if p not in tour]
    return out


def main(work, areatable, assignment):
    names = {r["ID"]: r for r in csv.DictReader(open(areatable, encoding="utf-8"))}
    box = {}
    for r in csv.DictReader(open(assignment, encoding="utf-8")):
        if r["OrderIndex"] == "0":
            box[int(r["UiMapID"])] = [float(r[f"Region_{i}"]) for i in (0, 1, 3, 4)]

    def zone_of(area):
        while names[area]["ParentAreaID"] != "0":
            area = names[area]["ParentAreaID"]
        return names[area]["AreaName_lang"]
    ground = {w: chunks(work, w) for w in WORLD}
    jobs = []
    for world, zone, ui, kind, areas in rows("areas.txt"):
        found = {}
        for part in areas.split(", "):
            name, count = part.rsplit(" ", 1)
            ids = [a for a in ground[world] if str(a) in names and zone_of(str(a)) == zone
                   and (kind.endswith("open") or names[str(a)]["AreaName_lang"] == name)]
            if not ids or len(ids) > 1 and not kind.endswith("open"):
                print("no single area", name, "in", zone, ids)
                continue
            x0, y0, x1, y1 = box[int(ui)]
            found[name] = int(count), [p for a in ids for p in ground[world][a] if x0 < p[0] < x1 and y0 < p[1] < y1]
        jobs.append((world, zone, ui, kind, found, None))
    with Pool(4) as pool:
        loops = [x for r in pool.map(rounds, jobs, 1) for x in r]
    zones = {z: (side, [tuple(map(int, i.split())) for i in items.split(", ") if i]) for z, side, items in rows("zones.txt")}
    lua = ["-- Rounds through the areas where herbs, ore and cloth are (desktop edition only). Made by tools/loops/build_loops.py.",
           "-- Which areas and how many places: facts from MetaBot.GG (https://metabot.gg/en/wow-forever/map/farming, December 2026), counted in",
           "-- Classic's world data, so WoW Forever may differ. The ground of an area and the walks come from the game's own files.",
           "--   LS.LOOPS      { zone, map, continent, kind, yards round, places on it, stops = { x, y, area, ... } }",
           "--   LS.LOOPZONES  zone = { side, { [item] = places in the zone } }",
           "local _, LS = ...", "LS.LOOPS = {"]
    for zone, ui, world, kind, yards, places, stops in loops:
        text = ", ".join(f'{x}, {y}, "{a}"' for x, y, a in stops)
        x0, y0, x1, y1 = box[ui]
        assert all(x0 < x < x1 and y0 < y < y1 for x, y, _ in stops), zone
        lua.append(f'  {{ "{zone}", {ui}, {world}, "{kind}", {yards}, {places}, stops = {{ {text} }} }},')
    lua += ["}", "LS.LOOPZONES = {"]
    for z, (side, items) in zones.items():
        lua.append(f'  ["{z}"] = {{ "{side}", {{ ' + ", ".join(f"[{i}] = {n}" for i, n in items) + " } },")
    lua.append("}")
    (ROOT / "FarmLoops.lua").write_text("\n".join(lua) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2], sys.argv[3])
