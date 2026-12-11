#!/usr/bin/env python3
"""Exercise the navigation helper with real tools on an isolated project."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

HELPER = Path(__file__).resolve().parents[1] / "config/navigation.py"


class NavigationTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        (self.root / ".git").mkdir()
        (self.root / ".gitignore").write_text("ignored.txt\n")
        (self.root / "node_modules").mkdir()
        (self.root / "node_modules/dependency.txt").write_text("SEARCH_NEEDLE\n")
        (self.root / ".hidden.txt").write_text("SEARCH_NEEDLE\n")
        (self.root / "ignored.txt").write_text("SEARCH_NEEDLE\n")
        self.name = "file 'with' whitespace :\t$ and\nnewline.txt"
        (self.root / self.name).write_text("first\nSEARCH_NEEDLE\n")
        (self.root / ".env").write_text("SECRET_FIXTURE SEARCH_NEEDLE\n")
        (self.root / "alias.txt").symlink_to(".env")
        (self.root / "private.txt").write_text(
            "-----BEGIN OPENSSH PRIVATE KEY-----\nSECRET_FIXTURE SEARCH_NEEDLE\n"
        )

    def run_helper(self, *args):
        return subprocess.check_output([sys.executable, HELPER, *args], cwd=self.root)

    @unittest.skipUnless(shutil.which("fd") or shutil.which("fdfind"), "fd requis")
    def test_candidates(self):
        regular = self.run_helper("paths", "file", "--null").split(b"\0")
        exhaustive = self.run_helper("paths", "file", "--null", "--all").split(b"\0")
        self.assertIn(b"./" + self.name.encode(), regular)
        self.assertIn(b"./.hidden.txt", regular)
        for excluded in (b"./ignored.txt", b"./node_modules/dependency.txt"):
            self.assertNotIn(excluded, regular)
            self.assertIn(excluded, exhaustive)
        text = self.run_helper("paths", "file")
        self.assertNotIn(b"newline.txt", text)

    def test_previews(self):
        for name in (".env", "alias.txt", "private.txt"):
            preview = self.run_helper("preview", "--", name)
            self.assertIn(b"masqu", preview)
            self.assertNotIn(b"SECRET_FIXTURE", preview)
        (self.root / "binary").write_bytes(b"\0SEARCH_NEEDLE")
        (self.root / "large").write_bytes(b"x" * (1024 * 1024 + 1))
        (self.root / "broken").symlink_to("missing")
        for name, message in (("binary", b"binaire"), ("large", b"volumineux"),
                              ("broken", b"illisible")):
            self.assertIn(message, self.run_helper("preview", name))
        self.assertIn(b"SEARCH_NEEDLE", self.run_helper("preview", "--", self.name))
        self.assertIn(b".hidden.txt", self.run_helper("preview", "."))

    @unittest.skipUnless(shutil.which("rg"), "ripgrep requis")
    def test_search_records(self):
        def results(*options):
            output = self.run_helper("matches", *options, "--", "SEARCH_NEEDLE")
            self.assertNotIn(b"SECRET_FIXTURE", output)
            return {tuple(json.loads(row.split(b"\t", 1)[0])) for row in output.splitlines()}

        self.assertEqual(results(), {
            ("./.hidden.txt", 1), ("./" + self.name, 2),
        })
        self.assertEqual(results("--all"), {
            ("./.hidden.txt", 1), ("./" + self.name, 2),
            ("./ignored.txt", 1), ("./node_modules/dependency.txt", 1),
        })


if __name__ == "__main__":
    unittest.main()
