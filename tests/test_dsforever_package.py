"""The DS LevelSmith package against what DS Forever's installer accepts (its ThirdPartyAddons.kt: LEVELSMITH, newest, verify).

DS Forever finds the package by its name in our GitHub releases and checks it before it goes in, so a package that breaks one of these
rules would never reach a player.
"""
import os
import re
import subprocess
import tempfile
import unittest
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = "9.8.7"
# four times the oldest package DS Forever pins (1.17.2): a bigger update is refused
MAX_BYTES = 4 * 167978


class DSForeverPackage(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        out = subprocess.run(["bash", os.path.join(ROOT, "tools", "build_dsforever.sh"), VERSION, cls.tmp.name],
                             check=True, capture_output=True, text=True).stdout.strip()
        cls.path = out
        with zipfile.ZipFile(out) as z:
            cls.files = {n: z.read(n) for n in z.namelist() if not n.endswith("/")}

    def text(self, name):
        return self.files[name].decode("utf-8")

    def test_name_has_the_version(self):
        self.assertEqual(os.path.basename(self.path), "LevelSmith-DSForever-%s.zip" % VERSION)

    def test_size_is_accepted(self):
        self.assertLessEqual(os.path.getsize(self.path), MAX_BYTES)

    def test_folders(self):
        self.assertEqual({n.split("/")[0] for n in self.files}, {"LevelSmith", "LevelSmith_DSForever"})

    def test_tocs(self):
        for folder in ("LevelSmith", "LevelSmith_DSForever"):
            toc = self.text("%s/%s.toc" % (folder, folder))
            self.assertRegex(toc, r"(?m)^## Interface: 160\d\d\r?$")
            self.assertRegex(toc, r"(?m)^## Version: %s\r?$" % re.escape(VERSION))
            for line in toc.splitlines():
                if line and not line.startswith("#"):
                    self.assertIn("%s/%s" % (folder, line.strip().replace("\\", "/")), self.files)

    def test_is_the_ds_edition(self):
        toc = self.text("LevelSmith/LevelSmith.toc")
        self.assertIn("## X-Edition: DS Forever", toc)
        self.assertRegex(toc, r"(?m)^## SavedVariables: LevelSmithDB\r?$")

    def test_bridge_sends_the_guide(self):
        self.assertRegex(self.text("LevelSmith_DSForever/Bridge.lua"), r"""["']lsguide["']""")


if __name__ == "__main__":
    unittest.main()
