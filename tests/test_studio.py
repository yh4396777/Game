"""Verify the optional offline reference checker in temporary copies."""
from contextlib import redirect_stderr, redirect_stdout
import io
from pathlib import Path
import shutil
import tempfile
import unittest

import studio


class ReferenceTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for folder in ("fogharbor/skills", "third_party/gamedev-skills", "docs"):
            shutil.copytree(studio.ROOT / folder, self.root / folder)

    def check_docs(self):
        with redirect_stdout(io.StringIO()) as buf:
            studio.main(["doctor"], self.root)
        return buf.getvalue()

    def test_offline_without_other_configuration(self):
        self.assertIn("21 项技能", self.check_docs())

    def test_no_writes(self):
        def snapshot():
            return {path: path.read_bytes() if path.is_file() else None
                    for path in self.root.rglob("*")}
        before = snapshot()
        self.check_docs()
        self.assertEqual(before, snapshot())

    def test_status_needs_no_project(self):
        with redirect_stdout(io.StringIO()) as buf:
            studio.main([], self.root / "missing")
        self.assertIn("单主 Agent", buf.getvalue())

    def test_old_commands_inactive(self):
        for name in ("team", "route", "feedback", "guard", "approve", "review"):
            with self.subTest(name=name), redirect_stderr(io.StringIO()):
                with self.assertRaises(SystemExit) as rejected:
                    studio.main([name], self.root)
                self.assertEqual(rejected.exception.code, 2)

    def test_missing_skill(self):
        (self.root / "fogharbor/skills/raid-interface/SKILL.md").unlink()
        with self.assertRaises(FileNotFoundError):
            self.check_docs()

    def test_missing_reference(self):
        (self.root / "fogharbor/skills/raid-studio/references/scene.md").unlink()
        with self.assertRaises(FileNotFoundError):
            self.check_docs()

    def test_duplicate_skill(self):
        index = self.root / "docs/skills.md"
        index.write_text(index.read_text(encoding="utf8").replace(
            "/raid-interface/", "/raid-studio/"), encoding="utf8")
        with self.assertRaisesRegex(ValueError, "重复"):
            self.check_docs()

    def test_markdown_code_does_not_count_as_a_link(self):
        source = self.root / "fogharbor/skills/pack-extraction/SKILL.md"
        with source.open("a", encoding="utf8") as file:
            file.write("\n```python\nhandlers[key](state)\n```\n")
        self.assertIn("通过", self.check_docs())

    def test_upstream_integrity_and_crlf(self):
        source = self.root / "fogharbor/skills/save-systems/SKILL.md"
        data = source.read_bytes().replace(b"\r\n", b"\n")
        source.write_bytes(data.replace(b"\n", b"\r\n"))
        self.assertIn("28 个上游文件", self.check_docs())
        source.write_bytes(data + b"changed")
        with self.assertRaisesRegex(ValueError, "上游校验"):
            self.check_docs()
