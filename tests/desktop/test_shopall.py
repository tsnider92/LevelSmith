"""One shopping list for all characters (ShopAll.lua), in the stand-in for the game."""
import unittest

from test_alts import Account

LINEN, PEACE, SILVER, VIAL = 2589, 2447, 765, 3371
TAILORING, FIRSTAID, ALCHEMY = 197, 129, 171


class ShopAll(unittest.TestCase):
    def setUp(self):
        self.a = Account({})

    def tearDown(self):
        self.assertEqual(self.d.errors, [])
        self.assertIsNone(self.d.LS.lastError)

    def play(self, who="Cara", cls="Priest", level=20, skills=(), bags=None, open=None, **k):
        d = self.d = self.a.play(who, cls, level, **k)
        for i, n in (bags or {}).items():
            d.g.GIVE(i, n)
        for line, skill, cap in skills:
            d.learn(line, skill, cap)
        d.g.FIRE("BAG_UPDATE_DELAYED")
        d.wait(3)
        if open:
            d.open(open)
            d.wait(1)
        return d

    def seen(self, *a, **k):
        self.a.leave(self.play(*a, **k))

    def rows(self, full=False):
        return {r.id: r for r in self.d.LS.AccountShop(full).list.values()}

    def own(self, key, skill, top):
        return {r.id: r.missing for r in self.d.LS.ShopList(key, skill, top)[0].values()}

    def test_adds_up_and_takes_off_what_alts_hold(self):
        self.seen("Bob", "Mage", 30, skills=[(ALCHEMY, 1, 75)], bags={PEACE: 20})
        d = self.play(skills=[(ALCHEMY, 1, 75)], bags={PEACE: 5})
        d.LS.SetProfession("alchemy")
        mine = self.own("alchemy", 1, 75)
        rows = self.rows()
        self.assertEqual(rows[SILVER].missing, 2 * mine[SILVER])
        self.assertEqual(rows[PEACE].missing, 2 * (mine[PEACE] + 5) - 25)
        self.assertEqual({w.c.name for w in rows[SILVER].who.values()}, {"Bob", "Cara"})
        self.assertEqual(d.LS.Have(PEACE), 5)                      # the shared pool is gone again
        self.assertEqual(d.LS.prof, "alchemy")

    def test_other_realm_and_side_stay_out(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)], realm="Elsewhere")
        self.seen("Orc", "Warrior", 30, skills=[(TAILORING, 1, 75)], side="Horde")
        self.play(skills=[(ALCHEMY, 1, 75)])
        self.assertNotIn(LINEN, self.rows())

    def test_page_and_switch(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)], bags={LINEN: 12})
        d = self.play(skills=[(ALCHEMY, 1, 75)], open=ALCHEMY, prices={LINEN: 50, SILVER: 10, PEACE: 10})
        d.LS.OpenPage("shop")
        d.wait(1)
        self.assertNotIn("Linen Cloth", d.see("LevelSmithShopFrame"))
        d.tap("All characters")
        d.wait(1)
        text = d.see("LevelSmithShopFrame")
        for t in ("Linen Cloth", "Bob", "Tailoring", "Silverleaf", "Your characters already have", "x12"):
            self.assertIn(t, text)
        row = next(r for r in d.LS.shopFrame.rows.values() if r.itemID == LINEN)
        row._.scripts.OnEnter(row)
        tip = " ".join(str(t) for t in d.g.GameTooltip._.lines.values())
        self.assertIn("Bob (Mage 30) already has 12.", tip)
        self.assertIn("Bob (Mage 30)", text)
        self.assertIn("  ·  Tailoring", text)
        bob = lambda: next(r for r in d.LS.shopFrame.sideRows.values() if r.e and r.e.c and r.e.c.name == "Bob")
        bob()._.scripts.OnClick(bob(), "LeftButton")               # only Bob's
        self.assertNotIn("Silverleaf", d.see("LevelSmithShopFrame"))
        self.assertIn("Linen Cloth", d.see("LevelSmithShopFrame"))
        bob()._.scripts.OnClick(bob(), "LeftButton")
        self.assertIn("Silverleaf", d.see("LevelSmithShopFrame"))
        bob()._.scripts.OnClick(bob(), "RightButton")              # left out
        self.assertNotIn(LINEN, self.rows())
        d.tap("This character")
        d.wait(1)
        self.assertIn("1-75", d.see("LevelSmithShopFrame"))

    def test_no_switch_without_alts(self):
        d = self.play(skills=[(ALCHEMY, 1, 75)], open=ALCHEMY)
        d.LS.OpenPage("shop")
        d.wait(1)
        self.assertNotIn("All characters", d.see("LevelSmithShopFrame"))

    def test_opens_for_a_gatherer(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)])
        d = self.play(skills=[(186, 10, 75)])
        d.LS.Choose("mining")
        d.wait(1)
        d.LS.OpenPage("shop")
        d.wait(2)
        text = d.see("LevelSmithShopFrame")
        self.assertIn("Linen Cloth", text)
        self.assertNotIn("This character", text)

    def mailbox(self, d):
        d.lua.execute("""MailFrame = MailFrame or CreateFrame("Frame", "MailFrame", UIParent); MailFrame:SetSize(338, 424); MailFrame:SetPoint("LEFT", UIParent, "LEFT", 20, 0); MailFrame:Show()
            SendMailFrame = CreateFrame("Frame", "SendMailFrame", MailFrame); SendMailFrame:Hide()
            SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox", SendMailFrame)
            function MailFrameTab_OnClick(_, i) TAB = i; SendMailFrame:Show() end""")
        d.g.FIRE("MAIL_SHOW")
        d.wait(1)

    def test_mailbox(self):
        self.seen("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)], bags={LINEN: 12})
        self.seen("Zed", "Rogue", 9)
        self.a.db += "\nATT = {}; function GetSendMailItem(i) local a = ATT[i]; if a then return 'x', a[1], 1, a[2] end end function SendMail() end"
        d = self.play(skills=[(ALCHEMY, 1, 75)], bags={LINEN: 20, PEACE: 9})
        self.mailbox(d)
        text = d.see("LevelSmithMail")
        for t in ("Bob (Mage 30)", "20x Linen Cloth", "Zed (Rogue 9)", "no crafting profession"):
            self.assertIn(t, text)
        self.assertNotIn("Peacebloom", text)                       # your own route needs it
        row = d.LS.mailFrame.rows[1]
        row._.scripts.OnClick(row)
        self.assertEqual((d.g.TAB, d.g.SendMailNameEditBox.GetText(d.g.SendMailNameEditBox)), (2, "Bob"))
        d.lua.execute("ATT = { { %d, 20 } }; SendMail('Bob')" % LINEN)
        d.g.GIVE(LINEN, -20)
        d.g.FIRE("MAIL_SEND_SUCCESS")
        d.wait(1)
        self.assertNotIn("Linen Cloth", d.see("LevelSmithMail"))
        bob = next(c for c in d.LS.Alts().values() if c.name == "Bob")
        self.assertEqual(d.LS.Holdings(bob)[LINEN], 32)
        self.assertIn("nothing they need", d.see("LevelSmithMail"))
        d.g.FIRE("MAIL_CLOSED")
        d.wait(1)
        self.assertIsNone(d.see("LevelSmithMail"))
        self.a.leave(d)
        d = self.play("Bob", "Mage", 30, skills=[(TAILORING, 1, 75)], bags={LINEN: 32})
        self.mailbox(d)
        d.g.FIRE("MAIL_CLOSED")
        self.assertIsNone(d.LS.CharDB().coming)

    def test_to_300_needs_more(self):
        self.seen("Bob", "Mage", 60, skills=[(ALCHEMY, 1, 75)])
        self.play(level=60, skills=[(ALCHEMY, 1, 75)])
        self.assertGreater(len(self.rows(True)), len(self.rows()))


if __name__ == "__main__":
    unittest.main()
