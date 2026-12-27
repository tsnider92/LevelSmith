"""out/<c>.pack -> WalkMaps.lua, as text Walk.lua reads. usage: pack.py WalkMaps.lua ek kal"""

import sys, os, collections

AB = [chr(c) for c in range(32, 127) if c not in (34, 92, 93)]
two = lambda n: AB[n // 92] + AB[n % 92]
three = lambda n: AB[n // 8464] + two(n % 8464)


def enc(w):
    links = []
    grid = collections.defaultdict(lambda: bytearray(256))
    X = collections.defaultdict(dict)
    regs = []
    for l in open(f"out/{w}.pack"):
        k, *a = l.split()
        a = list(map(int, a))
        if k == "C":
            grid[a[2], a[1] >> 4, a[0] >> 4][(a[1] & 15) * 16 + (a[0] & 15)] = a[3]
        elif k == "X":
            X[a[1] >> 4].setdefault(a[0] >> 4, []).append(
                three((a[0] & 15) + (a[1] & 15) * 16 + 256 * (a[2] + 4 * a[5] + 16 * ((a[3] - a[0] + 1) + 3 * (a[4] - a[1] + 1))))
            )
        elif k == "L":
            links.append((a[2] * 2**24 + a[1] * 4096 + a[0], a[5] * 2**24 + a[4] * 4096 + a[3], a[6]))
        else:
            regs.append(a)
    rows = collections.defaultdict(lambda: collections.defaultdict(str))
    for l, by, bx in sorted(grid):
        b = grid[l, by, bx]
        o = ""
        i = 0
        while i < 256:
            if b[i] == 0 and i + 32 <= 256 and not any(b[i : i + 32]):
                o += AB[91]
                i += 32
                continue
            j = i + 1
            while j < 256 and b[j] == b[i] and j - i < 7:
                j += 1
            o += AB[b[i] * 7 + j - i - 1]
            i = j
        rows[l][by] += two(bx) + two(len(o)) + o
    r = ""
    for i, a in enumerate(regs):
        e = [(j - i, min(c, 8463)) for j, c in zip(a[3::2], a[4::2])]
        over = [x for x in e if x[0] > 8463]
        assert not over and len(e) < 23, (len(e), over)
        r += two(a[0]) + two(a[1]) + AB[a[2] + 4 * len(e)] + "".join(two(j) + two(c) for j, c in e)
    out = (
        '{\n    regions = "'
        + r
        + '",\n    cross = {\n'
        + "".join(f'      [{y}] = "{"".join(two(b)+two(len(v))+"".join(v) for b,v in sorted(q.items()))}",\n' for y, q in sorted(X.items()))
        + "    },\n    links = {"
        + ", ".join("{ %d, %d, %d }" % t for t in links)
        + "},\n"
    )
    for l in rows:
        out += f"    [{l}] = {{\n" + "".join(f'      [{y}] = "{v}",\n' for y, v in sorted(rows[l].items())) + "    },\n"
    print(
        w,
        "regions",
        len(r),
        "cross",
        sum(3 * len(v) + 4 for q in X.values() for v in q.values()),
        {l: sum(map(len, q.values())) for l, q in rows.items()},
    )
    return out + "  }"


if __name__ == "__main__":
    s = "-- Made by tools/walkmaps from the game's data, build 1.60.1.71619: don't edit.\nlocal _, LS = ...\nLS.WALK = {\n"
    for w in sys.argv[2:]:
        s += f"  [{dict(ek=0,kal=1)[w]}] = {enc(w)},\n"
    s += "}\n"
    # yards on foot between flight masters (their id) and docks (1000 + n, 2000 + n), by the addon's own code; 0: you can't walk there
    from lupa.lua51 import LuaRuntime

    L = LuaRuntime(unpack_returned_tuples=True)
    R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + "/"
    L.execute("LS={} function CreateFrame() return {Hide=function()end,Show=function()end,SetScript=function()end} end")
    go = L.eval('function(s) return assert(loadstring(s))("x",LS) end')
    go(s)
    go(open(R + "Walk.lua").read())
    go(open(R + "Travel.lua").read())
    LS = L.globals().LS
    P = {i: (f[3], f[4], f[5]) for i, f in LS.FLIGHTS.items()}
    for i, q in LS.SHIPS.items():
        for k in (0, 1):
            P[1000 * (k + 1) + i] = tuple(q[3 + k][j] for j in (2, 3, 4))
    F = {i: LS.WalkFlood(L.table(*p)) for i, p in P.items()}
    print("off the maps", [i for i in P if not F[i] and P[i][0] in LS.WALK])
    s += "-- yards on foot between flight masters (id) and docks (1000 + n: where ship n leaves, 2000 + n: where it lands); 0: no way on foot\nLS.WALKS = {\n"
    for i in sorted(P):
        o = []
        for j in sorted(P):
            if j > i and P[i][0] == P[j][0] and F[i] and F[j]:
                y = LS.WalkYards(F[i], L.table(*P[j]))
                if y is not None:
                    o.append(f"[{j}] = {0 if y>1e8 else round(y)}")
        if o:
            s += f"  [{i}] = {{ " + ", ".join(o) + " },\n"
    open(sys.argv[1], "w").write(s + "}\n")
