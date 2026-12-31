"""Desktop LevelSmith in the stand-in for the game (tests/thor/world.lua), alone, as a desktop player has it: its windows can be read,
clicked, drawn and measured. It isn't the real client: see the note at the top of world.lua.
"""
import json
import re
import sys
import tempfile
import unicodedata
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tests" / "thor"))
from thor import Thor, measure  # noqa: E402


# world.lua is shared with DS LevelSmith's tests and keeps old functions that WoW Forever's client doesn't have (its build 1.60.1.71619 has
# no Blizzard_DeprecatedItemScript): here only C_Item's are left, as in the game
REAL_CLIENT = """
for _, k in ipairs({ "GetItemInfo", "GetItemInfoInstant", "GetItemCount", "GetItemIcon", "GetItemStats", "GetTalentTabInfo", "GetNumTalentTabs",
                     "GetNumSkillLines", "GetSkillLineInfo", "GetContainerNumSlots", "GetContainerItemLink", "GetMerchantItemInfo" }) do _G[k] = nil end
"""


# the profession names a translated game gives: the stand-in only knows the English ones
LOCAL_PROFESSIONS = """
for _, fn in ipairs({ "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetProfessionInfoBySkillLineID" }) do
  local real = C_TradeSkillUI[fn]
  C_TradeSkillUI[fn] = function(...)
    local i = real(...)
    if i and i.professionName then i.professionName = LOCALNAMES[i.professionName] or i.professionName end
    return i
  end
end
"""


# the gathering professions, which world.lua doesn't know
GATHERING = """
do
  local NAMES = { [186] = "Mining", [182] = "Herbalism", [393] = "Skinning", [356] = "Fishing" }
  local real = C_TradeSkillUI.GetProfessionInfoBySkillLineID
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(line)
    if not NAMES[line] then return real(line) end
    local s = ME.skills[line] or { 0, 0 }
    return { professionID = line, professionName = NAMES[line], skillLevel = s[1], maxSkillLevel = s[2] }
  end
end
"""


# what the windows' looks use and world.lua leaves out: class colours, and all a texture keeps for tools that draw it (a gradient counts
# as one flat colour, half as strong). Frames tell when their size changes, and may reach past the screen's edge or not.
LOOKS = """
RAID_CLASS_COLORS = { ROGUE = { r = 1, g = 0.96, b = 0.41 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 }, WARLOCK = { r = 0.53, g = 0.53, b = 0.93 } }
do
  local mt = getmetatable(UIParent)
  local index = mt.__index
  local M = {}
  function M.SetGradient(self, _, from, to)
    self._.vertex = { to.r, to.g, to.b, (from.a + to.a) / 2 }
    self._.grad = { { from.r, from.g, from.b, from.a }, { to.r, to.g, to.b, to.a } }
  end
  function M.SetVertexColor(self, r, g, b, a) self._.vertex, self._.grad = { r, g, b, a or 1 }, nil end
  function M.SetTexCoord(self, l, r, t, b) self._.coord = { l, r, t, b } end
  function M.SetTexture(self, t, h) self._.tex, self._.color, self._.rep, self._.grad = t, nil, h == "REPEAT", nil return true end
  function M.CreateTexture(self, name, layer, template, sub) local t = index(self, "CreateTexture")(self, name, layer); t._.sub = sub return t end
  function M.SetDrawLayer(self, l, sub) self._.layer, self._.sub = l, sub end
  function M.AddMaskTexture(self, m) self._.mask = m end
  -- as in the game, what lies on a window rises and sinks with it
  function M.SetFrameLevel(self, n)
    local by = n - (self._.level or 0)
    local function Move(f) f._.level = (f._.level or 0) + by; for _, k in ipairs(f._.kids) do Move(k) end end
    Move(self)
  end
  local parent = index(UIParent, "SetParent")
  function M.SetParent(self, p) parent(self, p); if p and p._ and self._.kids then self:SetFrameLevel((p._.level or 0) + 1) end end
  function M.SetBlendMode(self, b) self._.blend = b end
  function M.SetClipsChildren(self, on) self._.clips = on end
  function M.SetShadowColor(self, r, g, b, a) self._.shadow = (a or 1) > 0 end
  function M.SetClampRectInsets(self, l, r, t, b) self._.inset = { l, r, t, b } end
  for _, k in ipairs({ "SetHeight", "SetWidth", "SetSize" }) do
    local set = index(UIParent, k)
    M[k] = function(self, a, b)
      local w, h = self._.w, self._.h
      set(self, a, b)
      if self._.w ~= w or self._.h ~= h then for _, fn in ipairs(self._.hooks.OnSizeChanged or {}) do RUN(fn, self, self._.w, self._.h) end end
    end
  end
  mt.__index = function(t, k) return M[k] or index(t, k) end
end
"""


# the whole world's maps (maps.json: the game's own UiMap and UiMapAssignment), a world map window, and lines that keep their ends
WORLD = """
do
  local function V(x, y) return CreateVector2D(x, y) end
  local M = C_Map
  function M.GetMapInfo(m) local i = WORLDMAPS[m]; if i then return { mapID = m, name = i[1], mapType = i[2], parentMapID = i[3] } end end
  function M.GetMapWorldSize(m) local i = WORLDMAPS[m]; if i then return i[8] - i[6], i[7] - i[5] end return 0, 0 end
  function M.GetWorldPosFromMapPos(m, v)
    local i = WORLDMAPS[m]; if not i then return end
    local x, y = v:GetXY()
    return i[4], V(i[7] - y * (i[7] - i[5]), i[8] - x * (i[8] - i[6]))
  end
  function M.GetMapPosFromWorldPos(c, v, m)
    local i = WORLDMAPS[m]; if not i or i[4] ~= c then return end
    local x, y = v:GetXY()
    return m, V((i[8] - y) / (i[8] - i[6]), (i[7] - x) / (i[7] - i[5]))
  end
  function M.GetPlayerMapPosition(m)
    if m == ME.map then return V(ME.x, ME.y) end
    local c, w = M.GetWorldPosFromMapPos(ME.map, V(ME.x, ME.y))
    local _, p = M.GetMapPosFromWorldPos(c, w, m)
    return p
  end
  function UnitOnTaxi() return ME.flying or false end
  function GetPlayerFacing() return ME.facing or 0 end
  local canvas
  WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", UIParent); WorldMapFrame:SetSize(1002, 668); WorldMapFrame:SetPoint("CENTER"); WorldMapFrame:Hide()
  canvas = CreateFrame("Frame", nil, WorldMapFrame); canvas:SetSize(1002, 668); canvas:SetPoint("TOPLEFT")
  function WorldMapFrame.GetCanvas() return canvas end
  function WorldMapFrame.GetCanvasScale() return 1 end
  function WorldMapFrame.GetMapID() return WorldMapFrame.map or ME.map end
  function WorldMapFrame.OnMapChanged() end
  local mt = getmetatable(UIParent)
  local index = mt.__index
  local own = { SetStartPoint = function(self, _, _, x, y) self._.from = { x, y } end, SetEndPoint = function(self, _, _, x, y) self._.to = { x, y } end,
                SetThickness = function(self, t) self._.thick = t end, SetColorTexture = nil }
  mt.__index = function(t, k) return own[k] or index(t, k) end
end
"""


def game_names(locale):
    """English name -> the game's own in another language (Locales/Names.lua). The few it lacks stay English."""
    col = {"deDE": 1, "frFR": 2, "esES": 3, "esMX": 3, "ptBR": 4, "ruRU": 5, "koKR": 6, "zhCN": 7, "zhTW": 8}.get(locale)
    if not col:
        return {}
    rows = (r.split("|") for r in (ROOT / "Locales" / "Names.lua").read_text(encoding="utf-8").splitlines() if r.count("|") == 8)
    return {r[0]: r[col] for r in rows if r[col]}


# Styles.lua writes in the game's own font, Friz Quadrata: this much wider than the narrow one thor.py measures (measured on both fonts)
FRIZ = 1.29


# Korean and Chinese letters are as wide as the font is high. Chinese has no spaces: a line can end after any letter
EAST = {"koKR": False, "zhCN": True, "zhTW": True}


def east_width(text, size):
    big = sum(unicodedata.east_asian_width(c) in "WF" for c in text)
    rest = "".join(c for c in text if unicodedata.east_asian_width(c) not in "WF")
    return big * size + (measure(rest, size, None, False)[0] * FRIZ if rest else 0)


def measure_east(anywhere):
    def wide(text, size, w, wrap):
        rows = []
        for para in re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", text).replace("|n", "\n").split("\n"):
            cur = ""
            for bit in re.findall(r"[^\x00-\x7f] ?|[\x21-\x7e]+ ?| +" if anywhere else r"[^ ]+ ?| +", para) if w and wrap else [para]:
                if cur and east_width((cur + bit).rstrip(), size) > w:
                    rows.append(cur)
                    cur = ""
                cur += bit
            rows.append(cur)
        return max(east_width(r.rstrip(), size) for r in rows), len(rows) * size * 1.2
    return wide


def measure_in(locale):
    if locale in EAST:
        return measure_east(EAST[locale])
    k = FRIZ

    def wide(text, size, w, wrap):
        width, height = measure(text, size, w and w / k, wrap)
        return width * k, height
    return wide


class Desktop(Thor):
    """One login. `saved`: Lua run before the add-on loads (saved settings). `prices`: { item: copper } as Auctionator would have them."""

    def __init__(self, saved=None, prices=None, locale=None, **me):
        self.dir = tempfile.TemporaryDirectory()
        self.read, self.parts, self.sent = 0, [], []
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        g = self.g = self.lua.globals()
        g.MEASURE = self.measure = measure_in(locale)
        data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
        names = game_names(locale)                          # a German game has German items, recipes and professions
        for r in data["recipes"].values():
            r["name"] = names.get(r["name"], r["name"])
        for i, v in data["items"].items():
            data["items"][i] = names.get(v, v) if isinstance(v, str) else {**v, "name": names.get(v.get("name"), v.get("name"))}
        to = self.lua.table_from
        g.ITEMS = to({int(k): v for k, v in data["items"].items()})
        g.RECIPES = to({int(k): to({"prof": r["prof"], "learn": r["learn"], "yellow": r["yellow"], "grey": r["grey"], "name": r["name"],
                                    "mats": to({int(i): n for i, n in r["m"].items()}), "makes": (r.get("makes") or [None])[0],
                                    "makesN": (r.get("makes") or [None, 1])[1]})
                        for k, r in data["recipes"].items() if r.get("yellow") is not None and r.get("grey") is not None})
        self.lua.execute((ROOT / "tests" / "thor" / "world.lua").read_text(encoding="utf-8"))
        g.WORLDMAPS = to({int(k): to(v) for k, v in json.loads((ROOT / "tests" / "desktop" / "maps.json").read_text(encoding="utf-8")).items()})
        self.lua.execute(REAL_CLIENT + GATHERING + LOOKS + WORLD)
        self.lua.execute("""local make = CreateFrame
          function CreateFrame(kind, ...)      -- a text box: what's selected in it doesn't show here
            local f = make(kind, ...)
            if kind == "EditBox" then f.HighlightText = function(s) s.selected = true end; f.SetFocus = function() end end
            return f
          end""")
        for k, v in me.items():
            g.ME[k] = v
        if prices:
            g.PRICES = to(prices)
            self.lua.execute("Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return PRICES[id] end } } }")
        if locale:
            self.lua.execute("function GetLocale() return %s end" % json.dumps(locale))
            g.LOCALNAMES = to(names)
            self.lua.execute(LOCAL_PROFESSIONS)
        if saved:
            self.lua.execute(saved)
        self.load({"LevelSmith": ROOT})
        self.wait(2)

    def __del__(self):
        self.dir.cleanup()

    def know(self, prof, upto):
        """Learns every recipe of a profession that a trainer teaches up to a skill."""
        for i, r in self.g.RECIPES.items():
            if r.prof == prof and (r.learn or 0) <= upto:
                self.g.KNOW(i)

    def rect(self, name):
        """left, bottom, width, height of a named window on the screen, or None when it isn't showing."""
        f = self.g[name]
        return self.g.RECT(f) if f and f.IsVisible(f) else None
