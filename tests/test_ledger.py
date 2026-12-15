import tempfile
import unittest
from pathlib import Path

from tools.audit_ledger import audit, COLUMNS


class LedgerTests(unittest.TestCase):
    def inspect(self, *rows):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "ledger.csv"
            path.write_text("\n".join([",".join(COLUMNS), *rows]), encoding="utf-8-sig")
            return audit(path)[1]

    def test_separate_accounts_and_credit(self):
        self.assertEqual([], self.inspect("1,stock,a,u,2,1,0,3,1",
                                         "1,cash,a,c,0,1,2,-1,0",
                                         "2,stock,a,u,3,1,4,0,0"))

    def test_carry_and_period(self):
        self.assertEqual(2, len(self.inspect("1,stock,a,u,1,1,0,2,0",
                                             "1,stock,a,u,1,1,0,2,0")))

    def test_invalid_reservation_and_total(self):
        self.assertEqual(2, len(self.inspect("1,stock,a,u,0,1,0,0,2")))

    def test_missing_evidence(self):
        for rows in [[], ["0,cash"], ["1,cash,a,c,0,0.5,0,0,0"]]:
            self.assertTrue(self.inspect(*rows))
