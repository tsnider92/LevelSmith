"""A virtual AYN Thor: DS LevelSmith and DS Forever's own game add-ons loaded together in a stand-in for the game (world.lua).

The top screen can be read, tapped and drawn; what the add-ons send to the bottom screen is written as the game writes it, so
BottomScreenTest.kt can feed the same log to DS Forever's own app. DS Forever isn't ours: its files are read from a checkout of its
repository, named by DSFOREVER_DIR, and nothing of it is kept here.
"""
import functools
import json
import math
import os
import re
import subprocess
import tempfile
import zipfile
from pathlib import Path

from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
DSF_ADDONS = "companion/app/src/main/assets/companion/addons"
SCALE = 1920 / 1365                                 # the game's units to the Thor's pixels
FONTS = ["/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]


@functools.lru_cache(None)
def font(px):
    for f in FONTS:
        if os.path.exists(f):
            return ImageFont.truetype(f, px)
    raise RuntimeError("needs a font: apt-get install fonts-liberation")


# the game's Arial Narrow is about 0.82 of Arial's width
NARROW = 0.82


@functools.lru_cache(None)
def width(text, size):
    return font(100).getlength(text) * size / 100 * NARROW


def bare(s):
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", s)


def lines(text, size, w, wrap):
    """The lines a text is drawn on, colour codes kept."""
    out = []
    for para in text.replace("|n", "\n").split("\n"):
        if not w or not wrap:
            out.append(para)
            continue
        cur = ""
        for word in para.split(" "):
            t = word if not cur else cur + " " + word
            if cur and width(bare(t), size) > w:
                out.append(cur)
                cur = word
            else:
                cur = t
        out.append(cur)
    return out


def measure(text, size, w, wrap):
    ls = lines(text, size, w, wrap)
    return max(width(bare(x), size) for x in ls), len(ls) * size * 1.17


def build_package(out):
    return Path(subprocess.run(["bash", str(ROOT / "tools" / "build_dsforever.sh"), "9.9.9", str(out)], check=True, capture_output=True,
                               text=True).stdout.strip())


class Thor:
    """One login. `package`: a LevelSmith-DSForever zip (default: built from this checkout)."""

    def __init__(self, package=None, dsforever=None, polestar=True, saved=None, **me):
        self.dir = tempfile.TemporaryDirectory()
        self.read, self.parts, self.sent = 0, [], []
        tmp = Path(self.dir.name)
        with zipfile.ZipFile(package or build_package(tmp)) as z:
            z.extractall(tmp / "AddOns")
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        g = self.g = self.lua.globals()
        g.MEASURE = measure
        data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
        to = lambda d: self.lua.table_from(d)
        g.ITEMS = to({int(k): v for k, v in data["items"].items()})
        g.RECIPES = to({int(k): to({"prof": r["prof"], "learn": r["learn"], "yellow": r["yellow"], "grey": r["grey"], "name": r["name"],
                                    "mats": to({int(i): n for i, n in r["m"].items()}), "makes": (r.get("makes") or [None])[0],
                                    "makesN": (r.get("makes") or [None, 1])[1]})
                        for k, r in data["recipes"].items() if r.get("yellow") is not None and r.get("grey") is not None})
        self.lua.execute((HERE / "world.lua").read_text(encoding="utf-8"))
        for k, v in me.items():
            g.ME[k] = v
        if saved:
            self.lua.execute(saved)
        if polestar:
            g.POLESTAR()
        folders = {p.name: p for p in (tmp / "AddOns").iterdir()}
        dsforever = dsforever or os.environ.get("DSFOREVER_DIR")
        if not dsforever:
            raise RuntimeError("DSFOREVER_DIR must name a checkout of DS Forever; tools/virtual_thor.sh fetches one")
        folders.update({p.name: p for p in (Path(dsforever) / DSF_ADDONS).iterdir()})
        self.load(folders)
        self.wait(6)

    def load(self, folders):
        run = self.lua.eval("function(src, file, name, ns) local f, e = loadstring(src, '@' .. file); if not f then error(e) end RUN(f, name, ns) end")
        tocs = {}
        for name, path in folders.items():
            text = (path / (name + ".toc")).read_text(encoding="utf-8")
            tocs[name] = (dict(re.findall(r"(?m)^## ([\w-]+):\s*(.*?)\s*$", text)),
                          [x.strip() for x in text.splitlines() if x.strip().endswith(".lua")])
        order = []

        def add(name):
            if name in order or name not in tocs:
                return
            meta = tocs[name][0]
            for dep in (meta.get("Dependencies", "") + "," + meta.get("OptionalDeps", "")).split(","):
                add(dep.strip())
            if name not in order:
                order.append(name)

        for name in sorted(tocs):
            add(name)
        for name in order:
            meta, files = tocs[name]
            self.g.TOC[name] = self.lua.table_from(meta)
            ns = self.lua.table()
            for f in files:
                run((folders[name] / f).read_text(encoding="utf-8"), name + "/" + f, name, ns)
            if name == "LevelSmith":
                self.LS = ns
        self.g.ENTER(self.lua.table_from(order))

    # the player ---------------------------------------------------------------------------------------------------------------
    def wait(self, seconds):
        self.g.ADVANCE(seconds)

    def type(self, text):
        assert self.g.SLASH(text), "the game doesn't know " + text
        self.wait(1)

    def tap(self, text):
        ok = self.g.TAPTEXT(text)
        if isinstance(ok, tuple):
            raise AssertionError("tapping %r: %s" % (text, ok[1]))
        self.wait(1)

    def see(self, frame):
        """The text of a top-screen window, or None when it isn't showing."""
        return self.g.TEXTS(frame)

    def learn(self, line, skill=1, cap=75):
        self.g.SKILL(line, skill, cap)
        self.wait(2)

    def open(self, line):
        assert self.g.OPEN(line)
        self.wait(2)

    def close(self):
        self.g.CLOSE()
        self.wait(1)

    @property
    def errors(self):
        return list(self.g.ERRORS.values())

    # the bottom screen --------------------------------------------------------------------------------------------------------
    def log(self):
        """What the game has written to General.log for the app."""
        self.g.WowCompanion.flush()
        return ["12/23 02:15:00.000  [N][Lua] " + x for x in self.g.LOG.values()]

    def docs(self, kind=None):
        """The documents sent so far, in order (all, or one type)."""
        for n in range(self.read + 1, len(self.g.LOG) + 1):
            x = self.g.LOG[n]
            m = re.match(r"WCB1\|\d+\|(\d+)/(\d+)\|(.*)$", x, re.S)
            if not m:
                continue
            self.parts = ([] if m[1] == "1" else self.parts) + [m[3]]
            if m[1] == m[2]:
                self.sent.append(json.loads("".join(self.parts)))
        self.read = len(self.g.LOG)
        return [d for d in self.sent if kind is None or d.get("type") == kind]

    def guide(self):
        d = self.docs("lsguide")
        return d[-1]["p"] if d else None

    # the picture --------------------------------------------------------------------------------------------------------------
    def draw(self, path):
        im = Image.new("RGB", (1920, 1080), (46, 58, 50))
        d = ImageDraw.Draw(im, "RGBA")                      # "RGBA" on a plain picture: what is drawn is blended in
        for e in self.g.DRAW().values():
            x, y, w, h = (e[k] * SCALE for k in "xywh")

            def rgba(c, a=1.0):
                c = list(c.values()) if c else [1, 1, 1, 1]
                return tuple(int(max(0, min(1, v)) * 255) for v in c[:3]) + (int(255 * max(0, min(1, c[3] * a * e["a"]))),)

            if e["t"] == "box":
                d.rectangle((x, y, x + w, y + h), fill=rgba(e["bg"]), outline=rgba(e["edge"]) if e["edge"] else None, width=1)
            elif e["t"] == "tex":
                if e["color"]:
                    c = rgba(e["vertex"] or e["color"])
                    if e["rot"]:
                        cx, cy, r = x + w / 2, y + h / 2, -e["rot"]
                        d.polygon([(cx + a * math.cos(r) - b * math.sin(r), cy + a * math.sin(r) + b * math.cos(r))
                                   for a, b in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2))], fill=c)
                    else:
                        d.rectangle((x, y, x + w, y + h), fill=c)
                else:                                       # the game's own art isn't here: a plain square stands for an icon
                    d.rectangle((x, y, x + w, y + h), fill=(92, 92, 92, 255) if e["desat"] else (120, 98, 160, 255))
            else:
                size = e["size"]
                ls = lines(e["text"], size, w / SCALE if e["wide"] else None, e["wrap"])
                f = font(max(6, round(size * SCALE)))
                base = rgba(e["color"])
                ty = y + ((h - len(ls) * size * 1.17 * SCALE) / 2 if e["jv"] != "TOP" else 0)
                color = base
                for ln in ls:
                    total = width(bare(ln), size) * SCALE
                    tx = x + ({"CENTER": (w - total) / 2, "RIGHT": w - total}.get(e["jh"], 0))
                    strip = Image.new("RGBA", (int(total / NARROW) + 40, int(size * SCALE * 1.6)))
                    sd, sx = ImageDraw.Draw(strip), 0
                    for tok in re.split(r"(\|c[0-9a-fA-F]{8}|\|r)", ln):
                        if tok.startswith("|c"):
                            color = tuple(int(tok[i:i + 2], 16) for i in (4, 6, 8)) + (base[3],)
                        elif tok == "|r":
                            color = base
                        elif tok:
                            sd.text((sx, 0), tok, font=f, fill=color)
                            sx += f.getlength(tok)
                    strip = strip.resize((max(1, int(strip.width * NARROW)), strip.height), Image.LANCZOS)
                    im.paste(strip, (int(tx), int(ty)), strip)
                    ty += size * 1.17 * SCALE
        im.save(path)
