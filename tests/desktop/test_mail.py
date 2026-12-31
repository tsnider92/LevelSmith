"""The card at the mailbox (Mail.lua): full names, and the items put in the letter (Tyler, 2026-12-31: "it didnt use both names")."""
import unittest

from test_shopall import ALCHEMY, LINEN, PEACE, TAILORING, ShopAll as Base

# Bags with real stacks, a cursor and a letter. Every change takes a moment, and stacks in the letter stay locked in the bag, as in the game.
WORLD = """
LASTNAMES = {}
local plain = UnitName
function UnitName(u) local n = plain(u); return n, n and LASTNAMES[n] end
Constants = Constants or {}; Constants.CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " }
Enum.AutoCompleteEntryFlag = { AccountCharacter = 32 }
KNOWNCHARS = {}
C_AutoComplete = { GetAutoCompleteResults = function(q, n, cur, full, inc)
  assert(inc == 32, "only the player's own characters")
  local out = {}; for _, name in ipairs(KNOWNCHARS) do if name:lower():sub(1, #q) == q:lower() then out[#out + 1] = { name = name, priority = 5 } end end; return out end }
BAG, LETTER, CUR, SENT, SPLITS = {}, {}, nil, nil, 0
SIZE = 16
local function cell(b, s) return BAG[b * 100 + s] end
local function later(fn) C_Timer.After(0.15, fn) end
function STACK(b, s, id, n, bound) BAG[b * 100 + s] = { id = id, n = n, bound = bound } end
C_Container = { GetContainerNumSlots = function(b) return b <= 1 and SIZE or 0 end, GetContainerNumFreeSlots = function(b) return 0, 0 end,
  GetContainerItemInfo = function(b, s) local c = cell(b, s); return c and { itemID = c.id, stackCount = c.n, isLocked = c.lock or false, isBound = c.bound or false } end,
  GetContainerItemID = function(b, s) local c = cell(b, s); return c and c.id end, GetContainerItemLink = function() end,
  PickupContainerItem = function(b, s)
    local c = cell(b, s)
    if CUR then
      assert(not c, "dropped on something")
      local from, n = CUR.c, CUR.n
      CUR = nil
      later(function() from.n = from.n - n; from.lock = nil; STACK(b, s, from.id, n) end)
    elseif c and not c.lock then CUR = { c = c, n = c.n, whole = true }; c.lock = true end
  end,
  SplitContainerItem = function(b, s, n) local c = cell(b, s); assert(c and not c.lock and n < c.n); SPLITS = SPLITS + 1; c.lock = true; CUR = { c = c, n = n } end }
function ClearCursor() if CUR then CUR.c.lock = nil; CUR = nil end end
function ClickSendMailItemButton(i, clear)
  if clear then local c = LETTER[i]; LETTER[i] = nil; if c then later(function() c.lock = nil end) end return end
  assert(CUR and CUR.whole, "a split stack must go through the bag"); local c = CUR.c; CUR = nil; assert(not LETTER[i]); later(function() LETTER[i] = c end)
end
function GetSendMailItem(i) local c = LETTER[i]; if c then return ITEMS[c.id], c.id, 1, c.n end end
function SendMail(to) SENT = to end
"""
BOX = """MailFrame = MailFrame or CreateFrame("Frame", "MailFrame", UIParent); MailFrame:SetSize(338, 424); MailFrame:SetPoint("LEFT", UIParent, "LEFT", 20, 0); MailFrame:Show()
SendMailFrame = CreateFrame("Frame", "SendMailFrame", MailFrame); SendMailFrame:Hide()
SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox", SendMailFrame)
function MailFrameTab_OnClick(_, i) TAB = i; SendMailFrame:Show() end"""


class Mail(unittest.TestCase):
    setUp, tearDown, play, seen = Base.setUp, Base.tearDown, Base.play, Base.seen

    def world(self, names="", known=""):
        self.a.db = WORLD + "LASTNAMES = { %s }; KNOWNCHARS = { %s }\n" % (names, known) + self.a.db[self.a.db.index("LevelSmithDB"):]

    def mailbox(self, d, stacks=()):
        for i, (item, n, *bound) in enumerate(stacks):
            d.lua.execute("STACK(%d, %d, %d, %d, %s)" % (i // 16, i % 16 + 1, item, n, "true" if bound else "nil"))
        d.lua.execute(BOX)
        d.g.FIRE("MAIL_SHOW")
        d.wait(1)

    def click(self, d, i=1, wait=12):
        row = d.LS.mailFrame.rows[i]
        row._.scripts.OnClick(row)
        d.wait(wait)
        return d.see("LevelSmithMail")

    def to(self, d):
        return d.g.SendMailNameEditBox.GetText(d.g.SendMailNameEditBox)

    def letter(self, d):
        return sorted((c.id, c.n) for c in d.g.LETTER.values())

    def bob(self, names='Bob = "Stone", Cara = "Moss"', known="", linen=12):
        self.world(names, known)
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)], bags={LINEN: linen})
        self.world(names, known)

    def me(self, linen):
        return self.play(skills=[(ALCHEMY, 1, 75)], bags={LINEN: linen, PEACE: 9})

    def test_full_name_items_and_what_was_sent(self):
        self.bob()
        self.seen("Zed", "Rogue", 9)
        self.world('Bob = "Stone", Cara = "Moss"')
        d = self.me(20)
        self.assertEqual(d.LS.CharDB().name, "Cara Moss")
        self.mailbox(d, [(PEACE, 9), (LINEN, 5), (LINEN, 15)])
        text = d.see("LevelSmithMail")
        for t in ("Bob Stone (Mage 30)", "20x Linen Cloth"):
            self.assertIn(t, text)
        self.assertNotIn("Peacebloom", text)                       # your own route needs it
        self.assertIn("Items added.", self.click(d))
        self.assertEqual((d.g.TAB, self.to(d), self.letter(d), d.g.SPLITS), (2, "Bob Stone", [(LINEN, 5), (LINEN, 15)], 0))
        self.assertIsNone(d.g.SENT)                                 # the player presses Send
        d.lua.execute("SendMail('Bob Stone'); LETTER = {}")
        d.g.GIVE(LINEN, -20)
        d.g.FIRE("MAIL_SEND_SUCCESS")
        d.wait(1)
        self.assertNotIn("Linen Cloth", d.see("LevelSmithMail"))
        bob = next(c for c in d.LS.Alts().values() if c.name == "Bob Stone")
        self.assertEqual(d.LS.Holdings(bob)[LINEN], 32)
        d.g.FIRE("MAIL_CLOSED")
        d.wait(1)
        self.assertIsNone(d.see("LevelSmithMail"))

    def need(self, d):
        return d.LS.SendPlan()[1]["items"][1].n

    def test_splits_a_stack_that_is_too_big(self):
        self.bob()
        d = self.me(2000)
        need = self.need(d)
        self.mailbox(d, [(LINEN, need - 7), (LINEN, 20)])
        self.click(d)
        self.assertEqual((self.letter(d), d.g.SPLITS, d.g.CUR), ([(LINEN, 7), (LINEN, need - 7)] if need > 14 else None, 1, None))
        text = self.click(d)                                        # again: nothing twice
        self.assertIn("Items added.", text)
        self.assertEqual(sum(n for _, n in self.letter(d)), need)

    def test_no_room_to_split_says_so(self):
        self.bob()
        d = self.me(2000)
        need = self.need(d)
        self.mailbox(d, [(LINEN, need - 7), (LINEN, 20)] + [(PEACE, 1)] * 30)
        self.assertIn("free bag slot", self.click(d))
        self.assertEqual(self.letter(d), [(LINEN, need - 7)])

    def test_twelve_at_most_and_nothing_bound(self):
        self.bob()
        d = self.me(2000)
        self.mailbox(d, [(LINEN, 4, True)] + [(LINEN, 2)] * 20)
        self.assertIn("letter is full", self.click(d, wait=20))
        self.assertEqual(self.letter(d), [(LINEN, 2)] * 12)

    def test_changing_your_mind_takes_the_items_out_again(self):
        self.bob()
        self.seen("Zed", "Rogue", 9)
        self.world('Bob = "Stone", Cara = "Moss", Zed = "Quick"')
        self.seen("Zed", "Rogue", 9)
        self.world('Bob = "Stone", Cara = "Moss"')
        d = self.me(20)
        self.mailbox(d, [(LINEN, 5), (LINEN, 15)])
        self.click(d, wait=0.2)                                     # while the first is still being added
        self.click(d, 2)
        self.assertEqual((self.to(d), self.letter(d)), ("Zed Quick", []))

    def test_saved_with_a_first_name_only(self):
        self.world()                                                # an older version: no last names saved
        for known, name in (('"Bob Stone", "Bobby Lee"', "Bob Stone"), ('"Bob Stone", "Bob Reed"', None), ("", None)):
            with self.subTest(known):
                self.setUp()
                self.bob("", known)
                self.world('Cara = "Moss"', known)
                d = self.me(20)
                self.mailbox(d, [(LINEN, 20)])
                text = self.click(d)
                if name:
                    self.assertEqual(self.to(d), name)
                    self.assertIn("Bob Stone (Mage 30)", text)
                else:
                    self.assertIn("Log in once with this character", text)
                    self.assertFalse(self.to(d))                    # never a first name alone
                    self.assertEqual(self.letter(d), [])

    def test_the_report_leaves_the_last_name_out(self):
        self.world('Cara = "Moss"')
        d = self.play()
        d.LS.lastError = "x: Cara Moss broke"
        self.assertNotIn("Moss", d.LS.ReportText())
        d.LS.lastError = None


if __name__ == "__main__":
    unittest.main()
