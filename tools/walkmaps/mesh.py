"""mesh.py list: writes list3, the parts of the buildings. mesh.py make: what you bump into of each building and prop, into mesh/."""

import struct, json, os, sys, numpy as np

F = "f/"
W = set(json.load(open("wmos.json")))


def chunks(d, o=0, e=None):
    e = e or len(d)
    while o + 8 <= e:
        t, s = struct.unpack_from("<4sI", d, o)
        yield t[::-1].decode("latin1"), o + 8, s
        o += 8 + s


def groups(d):
    n = 0
    g = []
    for t, o, s in chunks(d):
        if t == "MOHD":
            (n,) = struct.unpack_from("<I", d, o + 4)
        if t == "GFID":
            g = list(struct.unpack_from(f"<{s//4}I", d, o))
    return [x for x in g[:n] if x]


def rd(i):
    try:
        return open(F + str(i), "rb").read()
    except FileNotFoundError:
        return None


if sys.argv[1] == "list":
    L = set()
    for w in W:
        d = rd(w)
        if d:
            L |= set(groups(d))
    open("list3", "w").write("\n".join(map(str, sorted(L))))
    print(len(L))
    sys.exit()


def save(i, v, l):
    v = np.asarray(v, "<f4").reshape(-1, 3)
    l = np.asarray(l, "<f4").reshape(-1, 3)
    with open("mesh/" + str(i), "wb") as f:
        f.write(struct.pack("<ii", len(v), len(l)))
        f.write(v.tobytes())
        f.write(l.tobytes())


st = dict(w=0, m=0, mt=0, none=0, liq=0, miss=0)
for w in sorted(W):
    d = rd(w)
    if not d:
        st["miss"] += 1
        continue
    V = []
    L = []
    for g in groups(d):
        q = rd(g)
        if not q:
            st["miss"] += 1
            continue
        for t, o, s in chunks(q):
            if t != "MOGP":
                continue
            fl = idx = vt = None
            for t2, o2, s2 in chunks(q, o + 68, o + s):
                if t2 == "MOPY":
                    fl = np.frombuffer(q, "u1", s2, o2).reshape(-1, 2)[:, 0]
                elif t2 == "MPY2":
                    fl = np.frombuffer(q, "<u2", s2 // 2, o2).reshape(-1, 2)[:, 0]
                elif t2 == "MOVI":
                    idx = np.frombuffer(q, "<u2", s2 // 2, o2).reshape(-1, 3)
                elif t2 == "MOVX":
                    idx = np.frombuffer(q, "<u4", s2 // 4, o2).reshape(-1, 3)
                elif t2 == "MOVT" and vt is None:
                    vt = np.frombuffer(q, "<f4", s2 // 4, o2).reshape(-1, 3)
                elif t2 == "MLIQ":
                    xv, yv, xt, yt = struct.unpack_from("<4I", q, o2)
                    cx, cy, cz = struct.unpack_from("<3f", q, o2 + 16)
                    h = np.frombuffer(q, np.dtype([("a", "<u4"), ("h", "<f4")]), xv * yv, o2 + 30)["h"].reshape(yv, xv)
                    tf = np.frombuffer(q, "u1", xt * yt, o2 + 30 + xv * yv * 8).reshape(yt, xt)
                    u = 4.1666667
                    for y in range(yt):
                        for x in range(xt):
                            if tf[y, x] & 15 == 15:
                                continue
                            p = lambda a, b: (cx + (x + a) * u, cy + (y + b) * u, h[y + b, x + a])
                            L += [p(0, 0), p(1, 0), p(1, 1), p(0, 0), p(1, 1), p(0, 1)]
            if fl is None or idx is None or vt is None:
                continue
            k = ((fl & 8) != 0) | ((fl & 0x24) == 0x20)
            V.append(vt[idx[k]].reshape(-1, 3))
    save(w, np.concatenate(V) if V else [], L)
    st["w"] += 1
    st["liq"] += len(L) > 0
for i in map(int, open("list2")):
    if i in W:
        continue
    d = rd(i)
    if not d:
        st["miss"] += 1
        continue
    b = 0
    if d[:4] == b"MD21":
        b = 8
    elif d[:4] != b"MD20":
        st["none"] += 1
        continue
    nt, ot, nv, ov = struct.unpack_from("<4I", d, b + 0xD8)
    st["m"] += 1
    if not nt or not nv:
        save(i, [], [])
        continue
    ix = np.frombuffer(d, "<u2", nt, b + ot)
    v = np.frombuffer(d, "<f4", nv * 3, b + ov).reshape(-1, 3)
    save(i, v[ix], [])
    st["mt"] += 1
print(st)
