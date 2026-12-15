import csv
import tempfile
import unittest
from pathlib import Path

from tools.audit_text import FIELDS, audit


class TextTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.source = self.batch("first", ["qa.key", '甲,\n"乙" {x} {{}}', "测试"])

    def batch(self, name, *rows):
        path = Path(self.temp.name) / (name + ".csv")
        with path.open("w", encoding="utf-8-sig", newline="") as out:
            writer = csv.writer(out)
            writer.writerow(FIELDS)
            writer.writerows(rows)
        return path

    def test_multiline_with_bom(self):
        self.assertEqual(audit([self.source]), (1, 1, 0, []))

    def test_duplicate_between_files(self):
        duplicate = self.batch("next", ["qa.key", "第二行", "测试"])
        self.assertEqual(audit([self.source, duplicate])[2], 1)

    def test_empty_content(self):
        self.assertEqual(audit([self.batch("blank", ["qa.a", " ", "测试"])])[2], 1)

    def test_bad_source_and_error_limit(self):
        broken = self.batch("bad", ["a.b", "{n", "测试"], ["a.c", "{a.b}", "测试"])
        _, _, count, shown = audit([broken], limit=1)
        self.assertEqual((2, 1), (count, len(shown)))
