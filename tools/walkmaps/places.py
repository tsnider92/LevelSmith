"""Trainers, flight masters and docks: writes ek.keep and kal.keep, the cells that must stay on the maps."""

import re, json, glob, sys, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + "/"
M = json.load(open(ROOT + "tests/desktop/maps.json"))


def world(m, x, y):
    i = M[str(m)]
    return (i[3], i[6] - y / 100 * (i[6] - i[4]), i[7] - x / 100 * (i[7] - i[5]))


def places():
    out = {}
    for f in glob.glob(ROOT + "*.lua"):
        if f.endswith(("WalkMaps.lua", "Travel.lua")):
            continue
        for l in open(f, encoding="utf8"):
            for m in re.finditer(r'name = "([^"]+)"[^{}]*?map = (\d+), x = ([\d.]+), y = ([\d.]+)', l):
                n, mp, x, y = m.groups()
                if mp in M:
                    out[n, int(mp)] = world(int(mp), float(x), float(y))
    return out


def all_places():
    from lupa.lua51 import LuaRuntime

    L = LuaRuntime()
    L.execute("LS={}")
    L.eval('function(s) return assert(loadstring(s))("x",LS) end')(open(ROOT + "Travel.lua").read())
    LS = L.globals().LS
    P = {("trainer",) + k: v for k, v in places().items()}
    for i, f in LS.FLIGHTS.items():
        P["fly", f[1], i] = (f[3], f[4], f[5])
    for i, s in LS.SHIPS.items():
        P["dock", s[3][1], 1000 + i] = (s[3][2], s[3][3], s[3][4])
        P["dock", s[4][1], 2000 + i] = (s[4][2], s[4][3], s[4][4])
    return P


if __name__ == "__main__":
    C = 25 / 3
    M0 = 32 * 1600 / 3
    for c, w in ((0, "ek"), (1, "kal")):
        open(w + ".keep", "w").write("\n".join(f"{int((M0-q[2])/C)} {int((M0-q[1])/C)}" for q in all_places().values() if q[0] == c))
