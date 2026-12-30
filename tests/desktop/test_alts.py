"""Gear your characters can make for each other (Alts.lua), in the stand-in for the game: several logins that share saved settings."""
import json
import random
import unittest

from desktop import ROOT, Desktop
from test_desktop import LINES

# The stand-in has no gear: these give items a slot, a kind and stats, and characters something to wear.
WORLD = """
GEAR, WORN = {}, {}
WHO = "Player-1-A"
function UnitGUID(u) if u == nil or u == "player" then return WHO end end
ITEM_SOULBOUND = "Soulbound"
do
  local info, instant = GetItemInfo, C_Item.GetItemInfoInstant
  local function Id(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
  local function Info(x)
    local id = Id(x)
    local g = GEAR[id]
    if not g then return info(x) end
    local name = ITEMS[id] or ("Item " .. id)
    return name, "|cffffffff|Hitem:" .. id .. "|h[" .. name .. "]|h|r", 2, g.level, g.level, "", "", 1, g.loc, 134400, 5, g.class, g.sub, g.bind or 2
  end
  GetItemInfo, C_Item.GetItemInfo = Info, Info
  C_Item.GetItemInfoInstant = function(x) local g = GEAR[Id(x)]; if g then return Id(x), "", "", g.loc, 134400, g.class, g.sub end return instant(x) end
  C_Item.GetItemStats = function(x) local g = GEAR[Id(x)]; return g and g.stats or {} end
  GetInventoryItemLink = function(_, slot) local id = WORN[slot]; if id then return (select(2, Info(id))) end end
end
local function Dump(v)
  if type(v) == "table" then local o = {}; for k, x in pairs(v) do o[#o + 1] = "[" .. Dump(k) .. "]=" .. Dump(x) end return "{" .. table.concat(o, ",") .. "}" end
  return type(v) == "string" and string.format("%q", v) or tostring(v)
end
function DUMP() return "LevelSmithDB = " .. Dump(LevelSmithDB) end
"""
S = {"STR": "ITEM_MOD_STRENGTH_SHORT", "AGI": "ITEM_MOD_AGILITY_SHORT", "STA": "ITEM_MOD_STAMINA_SHORT", "INT": "ITEM_MOD_INTELLECT_SHORT",
     "SPI": "ITEM_MOD_SPIRIT_SHORT", "ARMOR": "RESISTANCE0_NAME", "DPS": "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "SP": "ITEM_MOD_SPELL_POWER_SHORT"}


def recipe(name):
    data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
    return next((int(k), r["makes"][0]) for k, r in data["recipes"].items() if r["name"] == name)


def lua(v):
    if isinstance(v, dict):
        return "{" + ",".join("[%s]=%s" % (lua(k), lua(x)) for k, x in v.items()) + "}"
    return json.dumps(v) if isinstance(v, str) else str(v)


def item(loc, kind, sub, level=1, bind=2, **stats):
    return {"loc": "INVTYPE_" + loc, "class": kind, "sub": sub, "level": level, "bind": bind, "stats": {S[k]: v for k, v in stats.items()}}


BELT, BELT_ITEM = recipe("Linen Belt")
VEST, VEST_ITEM = recipe("Rough Copper Vest")
OLD, SECRET = 900001, 900002
ITEMS = {BELT_ITEM: item("WAIST", 4, 1, ARMOR=12, INT=4), VEST_ITEM: item("CHEST", 4, 3, ARMOR=80, STR=3), OLD: item("WAIST", 4, 1, ARMOR=5),
         SECRET: item("WAIST", 4, 1, ARMOR=20, INT=20)}


class Account:
    """Characters that share one LevelSmithDB."""

    def __init__(self, items=ITEMS):
        self.db, self.items = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.43.0" }', items

    def play(self, who, cls, level, prof=None, knows=(), wears=None, locale=None, **me):
        setup = WORLD + "GEAR = %s; WORN = %s; WHO = %s\n" % (lua(self.items), lua(wears or {}), lua("Player-1-" + who))
        d = Desktop(saved=setup + self.db, name=who, level=level, locale=locale, **{"class": cls, **me})
        d.wait(3)
        if d.see("LevelSmithWelcome"):
            d.tap("Got it")
        for r in knows:
            d.g.KNOW(r)
        if prof:
            d.learn(LINES[prof], 60, 75)
            d.open(LINES[prof])
            d.wait(2)
        return d

    def leave(self, d):
        self.db = d.g.DUMP()


class Alts(unittest.TestCase):
    def setUp(self):
        self.a = Account()

    def page(self, d):
        self.d = d
        d.type("/ls alts")
        text = d.see("LevelSmithAltsFrame")
        self.assertEqual(d.errors, [])
        return text

    def seen(self, *who, **k):
        self.a.leave(self.a.play(*who, **k))

    def test_send_to_the_alt_it_suits(self):
        self.seen("Bob", "Mage", 23, wears={6: OLD})
        self.seen("Grim", "Warrior", 23)
        text = self.page(self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT]))
        self.assertIn("Linen Belt\nSend to Bob (Mage 23)", text)
        self.assertIn("+4 Intellect", text)

    def test_what_an_alt_can_make_for_you(self):
        self.seen("Cara", "Priest", 10, prof="blacksmithing", knows=[VEST])
        text = self.page(self.a.play("Grim", "Warrior", 23))
        self.assertIn("Rough Copper Vest\nCraft on Cara", text)
        self.assertIn("Blacksmithing", text)

    def test_nothing_from_an_alt_when_you_can_make_it_yourself(self):
        self.seen("Cara", "Priest", 10, prof="tailoring", knows=[BELT])
        self.assertNotIn("Craft on", self.page(self.a.play("Bob", "Mage", 23, prof="tailoring", knows=[BELT])))

    def test_not_an_upgrade_not_wearable_or_not_mailable(self):
        for change, who in (({}, ("Bob", "Mage", 23, {6: BELT_ITEM})), ({"level": 40}, ("Bob", "Mage", 23, {})), ({"bind": 1}, ("Bob", "Mage", 23, {}))):
            with self.subTest(change=change):
                self.a = Account({**ITEMS, BELT_ITEM: {**ITEMS[BELT_ITEM], **change}})
                self.seen(*who[:3], wears=who[3])
                self.assertNotIn("Send to", self.page(self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])))

    def test_other_realm_or_side(self):
        self.seen("Bob", "Mage", 23, realm="Elsewhere")
        self.seen("Zug", "Mage", 23, side="Horde")
        text = self.page(self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT], realm="Here", side="Alliance"))
        self.assertNotIn("Bob", text)
        self.assertNotIn("Zug", text)

    def test_leave_a_character_out(self):
        self.seen("Bob", "Mage", 23)
        d = self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])
        self.page(d)
        b = d.LS.altsFrame.chars[1]
        b._.scripts.OnClick(b)
        d.wait(1)
        self.assertNotIn("Send to", d.see("LevelSmithAltsFrame"))
        self.a.leave(d)
        self.assertNotIn("Send to", self.page(self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])))

    def test_the_first_character_and_one_from_before(self):
        self.assertIn("only seen this character", self.page(self.a.play("Cara", "Priest", 10)))
        self.a.db = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.43.0", chars = { ["Player-1-Old"] = { name = "Old", realm = "R", class = "MAGE" } } }'
        self.assertIn("Old: log in once", self.page(self.a.play("Cara", "Priest", 10, realm="R")))

    def test_one_already_made_comes_first(self):
        self.seen("Bob", "Mage", 23)
        d = self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])
        d.g.GIVE(BELT_ITEM, 1)
        self.assertIn("you have one", self.page(d))

    def test_one_in_the_bags_goes_to_one_alt(self):
        self.seen("Bob", "Mage", 23)
        self.seen("Zoe", "Mage", 23, wears={6: OLD})
        d = self.a.play("Cara", "Priest", 10, prof="tailoring", knows=[BELT])
        d.g.GIVE(BELT_ITEM, 1)
        text = self.page(d)
        self.assertEqual((text.count("Send to"), text.count("you have one")), (2, 1))
        self.assertLess(text.index("Send to Bob"), text.index("Send to Zoe"))

    def test_tooltip(self):
        self.seen("Bob", "Mage", 23)
        d = self.d = self.a.play("Cara", "Priest", 10)
        d.lua.execute("""LINES = {}; TT = { GetName = function() return "TT" end, AddLine = function(_, s) LINES[#LINES + 1] = s end, AddDoubleLine = function() end }""")
        d.LS.AddDisenchantLines(d.g.TT, "item:%d" % BELT_ITEM)
        self.assertEqual(d.g.LINES[1], "LevelSmith · Upgrade for Bob (Mage 23)")
        d.lua.execute('LINES = {}; TTTextLeft2 = { GetText = function() return "Soulbound" end }')
        d.LS.AddDisenchantLines(d.g.TT, "item:%d" % BELT_ITEM)
        self.assertIsNone(d.g.LINES[1])

    def test_gear_is_kept_while_the_game_still_loads(self):
        self.seen("Bob", "Mage", 23, wears={6: OLD})
        d = self.d = self.a.play("Bob", "Mage", 23)                  # the game answers "nothing worn"
        self.assertEqual(d.LS.CharDB().gear[6].id, OLD)

    def test_the_same_judgement_as_for_yourself(self):
        """The advisor judges gear for the character you are on, Alts.lua for any other: they must agree on every class."""
        rng = random.Random(2)                                   # (a seed without exact ties, which floating point may break either way)
        data = json.loads((ROOT / "tools" / "gamedata.json").read_text(encoding="utf-8"))
        made = [(int(k), r["makes"][0]) for k, r in data["recipes"].items() if r["prof"] == "blacksmithing" and r.get("makes") and r.get("yellow") is not None
                and r.get("grey") is not None]
        kinds = [("CHEST", 4, s) for s in (1, 2, 3, 4)] + [("SHIELD", 4, 6), ("FINGER", 4, 0), ("2HWEAPON", 2, 1), ("2HWEAPON", 2, 10), ("WEAPON", 2, 7),
                 ("WEAPON", 2, 15), ("WEAPONOFFHAND", 2, 7), ("HOLDABLE", 4, 0), ("RANGEDRIGHT", 2, 19), ("RANGED", 2, 2), ("RELIC", 4, 8), ("FEET", 4, 2)]

        def some(level=60):
            loc, kind, sub = rng.choice(kinds)
            stats = {k: rng.randint(1, 12) for k in rng.sample(["STR", "AGI", "STA", "INT", "SPI", "SP"], 2)}
            return item(loc, kind, sub, level=rng.randint(1, level), ARMOR=rng.randint(1, 200), **({"DPS": rng.randint(5, 40)} if kind == 2 else {}), **stats)
        items = {i: some() for _, i in made}
        worn = {16: 910016, 17: 910017, 5: 910005, 11: 910011, 18: 910018}
        for cls in ("Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid"):
            for level, slots in ((15, []), (45, [16, 5, 11]), (60, [16, 17, 5, 11, 18])):
                with self.subTest(cls=cls, level=level):
                    gear = {i: some() for i in worn.values()}
                    gear[910016] = item(*(("2HWEAPON", 2, 1) if level == 45 else ("WEAPON", 2, 7)), DPS=15, STA=3)
                    d = self.d = Account({**items, **gear}).play("X", cls, level, prof="blacksmithing", knows=[r for r, _ in made], wears={s: worn[s] for s in slots})
                    by, n = d.LS.GearUpgrades(1).byRid, 0
                    for rid, i in made:
                        theirs, ours = by[rid], d.LS.AltFit(d.LS.CharDB(), i)
                        self.assertEqual(theirs is None, ours is None, (items[i], theirs and theirs.text, ours and ours.diff))
                        if ours:
                            n += 1
                            self.assertAlmostEqual(theirs.gain, ours.gain)
                            self.assertEqual((theirs.slot, bool(theirs.big)), (ours.slotName, bool(ours.big)))
                            self.assertIn(ours.diff, theirs.text)
                    self.assertEqual(d.errors, [])
                    if level == 60:
                        self.assertGreater(n, 0)


if __name__ == "__main__":
    unittest.main()
