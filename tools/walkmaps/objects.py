"""Which buildings and props stand on the tiles: writes list2 (their files) and wmos.json (the buildings among them)."""

import struct, json, os

T = {(w, i): l.split()[2:] for w in ("ek", "kal") for i, l in enumerate(open(w + ".tiles"))}
W = set()
M = set()
fl = {}


def chunks(d, o=0, e=None):
    e = e or len(d)
    while o + 8 <= e:
        t, s = struct.unpack_from("<4sI", d, o)
        yield t[::-1].decode("latin1"), o + 8, s
        o += 8 + s


miss = 0
for k, (r, ob, tx) in T.items():
    p = f"f/{ob}"
    if not os.path.exists(p):
        miss += 1
        continue
    d = open(p, "rb").read()
    for t, o, s in chunks(d):
        if t == "MODF":
            for i in range(0, s, 64):
                (n,) = struct.unpack_from("<I", d, o + i)
                (f,) = struct.unpack_from("<H", d, o + i + 56)
                fl["w%x" % (f & 8)] = fl.get("w%x" % (f & 8), 0) + 1
                W.add(n)
        if t == "MDDF":
            for i in range(0, s, 36):
                (n,) = struct.unpack_from("<I", d, o + i)
                (f,) = struct.unpack_from("<H", d, o + i + 34)
                fl["m%x" % (f & 0x40)] = fl.get("m%x" % (f & 0x40), 0) + 1
                M.add(n)
print(miss, len(W), len(M), fl)
open("list2", "w").write("\n".join(map(str, sorted(W | M))))
json.dump(sorted(W), open("wmos.json", "w"))
