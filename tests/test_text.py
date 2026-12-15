import csv
import tempfile
import unittest
from pathlib import Path

from tools.audit_text import FIELDS, audit


class TextTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.source = self.batch("cn", ["qa.key", "zh_CN", '甲,\n"乙" {x} {{}}', "test", 2])

    def batch(self, name, *rows):
        path = Path(self.temp.name) / (name + ".csv")
        with path.open("w", encoding="utf-8-sig", newline="") as out:
            writer = csv.writer(out)
            writer.writerow(FIELDS)
            writer.writerows(rows)
        return path

    def test_multiline_with_bom(self):
        en = self.batch("en", ["qa.key", "en", "{x}", "test", 2])
        self.assertEqual(audit([self.source, en], required=["en"]), (2, 1, 0, []))

    def test_duplicate_and_missing(self):
        self.assertEqual(audit([self.source, self.source], required=["ja"])[2], 2)

    def test_variable_count_and_stale(self):
        en = self.batch("en", ["qa.key", "en", "{x} {x}", "test", 1])
        self.assertEqual(audit([en, self.source])[2], 2)

    def test_bad_source_and_error_limit(self):
        broken = self.batch("bad", ["a.b", "en", "x", "test", 1],
                            ["a.c", "zh_CN", "{n", "test", 1],
                            ["a.d", "zh_CN", "{a.b}", "test", 1])
        _, _, count, shown = audit([broken], limit=1)
        self.assertEqual((3, 1), (count, len(shown)))
