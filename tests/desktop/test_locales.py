"""LevelSmith in every language it speaks: the translations are sound, and the windows work and fit in each language."""
import re
import unittest
from concurrent.futures import ProcessPoolExecutor

from desktop import ROOT, Desktop, game_names

LANGS = ["deDE", "frFR", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW"]
SEEN = 'LevelSmithDB = { welcomed = "x", newsSeen = "1.45.0" }'
LINE = re.compile(r'^\["((?:[^"\\]|\\.)*)"\] = "((?:[^"\\]|\\.)*)",$')
CRAFTS = {"alchemy": 171, "blacksmithing": 164, "cooking": 185, "enchanting": 333, "engineering": 202, "firstaid": 129,
          "leatherworking": 165, "tailoring": 197}
STAGES = [(40, 75, 12), (150, 150, 30), (262, 300, 58)]


def lines(lang):
    out = {}
    for row in (ROOT / "Locales" / f"{lang}.lua").read_text(encoding="utf-8").splitlines():
        if row.startswith('["') and not row.startswith('["@'):
            m = LINE.match(row)
            assert m, f"{lang}: can't read {row}"
            assert m[1] not in out, f"{lang}: twice: {m[1]}"
            out[m[1]] = m[2]
    return out


def cut(d, names):
    """Texts on one line that are more than a word too long for their place. (The game's own long names may lose their end.)"""
    out = []
    for e in d.g.DRAW().values():
        if e["t"] == "text" and e["text"] and not e["wrap"] and e["w"]:
            s = re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t", "", e["text"])
            w = d.measure(s, e["size"], None, True)[0]
            if w > e["w"] + (70 if s in names else 45):
                out.append(s)
    return out


def play(job):
    lang, prof, (skill, cap, level) = job
    d = Desktop(saved=SEEN, locale=lang, level=level, side="Horde" if skill == 150 else "Alliance")
    names = set(game_names(lang).values())
    d.know(prof, skill)
    d.learn(CRAFTS[prof], skill, cap)
    d.open(CRAFTS[prof])
    seen, long = [d.see("LevelSmithFrame")], cut(d, names)
    for page, frame in (("next", "LevelSmithOptionsFrame"), ("shop", "LevelSmithShopFrame"), ("route", "LevelSmithRouteFrame"), ("earn", "LevelSmithEarnFrame"), ("paths", "LevelSmithPathsFrame"), ("gear", "LevelSmithGearFrame")):
        d.LS.OpenPage(page)
        d.wait(1)
        seen.append(d.see(frame))
        long += cut(d, names)
    return job, d.errors, long, "\n".join(t or "MISSING WINDOW" for t in seen)


class Locales(unittest.TestCase):
    def test_same_texts_in_every_language(self):
        first = lines(LANGS[0])
        self.assertGreater(len(first), 1000)
        for lang in LANGS[1:]:
            self.assertEqual(set(first), set(lines(lang)))

    def test_placeholders(self):
        for lang in LANGS:
            for en, text in lines(lang).items():
                have = {n for n in re.findall(r"\{#?(\d)\}", en)}
                self.assertLessEqual(set(re.findall(r"\{(\d)\}", text)), have, f"{lang}: {en}")

    def test_windows(self):
        jobs = [(lang, prof, stage) for lang in LANGS for prof in CRAFTS for stage in STAGES]
        with ProcessPoolExecutor(4) as pool:
            for job, errors, long, text in pool.map(play, jobs):
                with self.subTest(job=job):
                    self.assertEqual(errors, [])
                    self.assertEqual(long, [])
                    self.assertNotIn("MISSING WINDOW", text)
                    for english in ("Craft now", "Train first", "Materials\n", "Shopping", "until skill", "Close"):
                        self.assertNotIn(english, text)

    def test_key_texts(self):
        for lang, title in (("deDE", "Wähle einen Beruf"), ("frFR", "Choisissez un métier"), ("esES", "Elige una profesión"),
                            ("esMX", "Elige una profesión"), ("ptBR", "Escolha uma profissão"), ("ruRU", "Выберите профессию"), ("koKR", "전문 기술 선택"),
                            ("zhCN", "选择专业"), ("zhTW", "選擇專業"), ("itIT", "Choose a profession"), (None, "Choose a profession")):
            d = Desktop(saved=SEEN, locale=lang)
            d.type("/ls")
            self.assertIn(title, d.see("LevelSmithPickerFrame"))
            self.assertEqual(d.errors, [])

    def test_korean_endings_and_chinese_stops(self):
        d = Desktop(saved=SEEN, locale="koKR")
        say = d.LS.L10N.Tr
        self.assertIn("150을 넘겨", say("Learn it before crafting past 150."))
        self.assertIn("225를 넘겨", say("Learn it before crafting past 225."))
        self.assertEqual(say("+6 Stamina, +7 Intellect, +52 Armor"), ", ".join(say(x) for x in ("+6 Stamina", "+7 Intellect", "+52 Armor")))
        for prof, skill, cap in (("cooking", 150, 150), ("tailoring", 40, 75)):
            d = Desktop(saved=SEEN, locale="koKR", level=30)
            d.know(prof, skill)
            d.learn(CRAFTS[prof], skill, cap)
            d.open(CRAFTS[prof])
            self.assertNotRegex(d.see("LevelSmithFrame"), r"[가-힣0-9](\|r)?(을\(를|이\(가|은\(는|과\(와|\(으\)로)")
        d = Desktop(saved=SEEN, locale="zhCN")
        self.assertNotIn("。 ", d.LS.L10N.Tr("You don't need them. Wait."))
        self.assertNotIn("：:", d.LS.L10N.Tr("Prices: Auctionator (your latest scan)."))
        d.know("alchemy", 60)
        d.learn(171, 60, 75)
        d.open(171)
        for page, frame in (("next", "LevelSmithOptionsFrame"), ("shop", "LevelSmithShopFrame")):
            d.LS.ShowMore(page)
            self.assertNotRegex(d.see(frame), "：:|。 |：：")

    def test_switch_to_english(self):
        d = Desktop(saved=SEEN, locale="deDE")
        d.type("/ls settings")
        self.assertIn("Einstellungen", d.see("LevelSmithSettings"))
        d.tap("LevelSmith auf Englisch zeigen")
        self.assertIn("Settings", d.see("LevelSmithSettings"))
        d.tap("Show LevelSmith in English")
        self.assertIn("Einstellungen", d.see("LevelSmithSettings"))
        d = Desktop(saved=SEEN + ' LevelSmithDB.english = true', locale="deDE")       # remembered at the next login
        d.type("/ls")
        self.assertIn("Choose a profession", d.see("LevelSmithPickerFrame"))
        d = Desktop(saved=SEEN)                                                       # an English game has no such switch
        d.type("/ls settings")
        self.assertNotIn("in English", d.see("LevelSmithSettings"))

    def test_profession_known_by_its_own_name(self):
        d = Desktop(saved=SEEN, locale="deDE")
        info = d.lua.table_from({"professionID": 9999, "professionName": "Schmiedekunst"})
        self.assertEqual(d.LS.ProfKey(info), "blacksmithing")


if __name__ == "__main__":
    unittest.main()
