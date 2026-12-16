"""Exercise suite selection without a real editor, game, or save."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import play


class PlayTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.game = Path(temp.name)

    def run_tool(self, *args):
        with patch.object(play, "GAME", self.game), patch("sys.argv", ["play.py", "test", *args]), \
                patch.object(play, "find_engine", return_value="test-engine"), \
                patch.object(play, "headless") as calls:
            self.assertEqual(play.main(), 0)
            return [call.args[1:] for call in calls.call_args_list]

    def test_missing_project(self):
        with self.assertRaisesRegex(RuntimeError, "game/project.godot"):
            self.run_tool()

    def test_individual_suite_selection(self):
        (self.game / "project.godot").touch()
        for suite in play.SUITES:
            expected = (("--quit-after", "60", "--", "--test") if suite == "boot"
                        else ("--script", "res://tests/" + suite + ".gd"))
            self.assertEqual(self.run_tool("--suite", suite), [("--import",), expected])

    def test_all_preserves_default_order(self):
        (self.game / "project.godot").touch()
        expected = [("--import",)]
        for suite in ("rules", "play", "expedition", "industry", "economy", "campaign", "storage", "sound", "music", "opening",
                      "visits", "visitor_input", "visitor_stage", "cast_review", "decor", "motion", "station", "stage_matrix", "districts", "climate", "cinematic",
                      "bench_models", "hands", "stitch", "commerce", "counter_reading", "business_ui", "field_ui", "ink_ui",
                      "opening_016", "phone_016", "settlement_016", "pack16", "facilities", "facilities_ui",
                      "record_story", "record_live", "record_encounter", "night_resupply_016", "aid", "report_recovery",
                      "ui_contract", "foley", "parcel", "window_display", "neighbourhood", "first_week",
                      "coastal_workshop", "coastal", "motion_study", "light_study", "portrait_study"):
            expected.append(("--script", f"res://tests/{suite}.gd"))
        expected.append(("--quit-after", "60", "--", "--test"))
        self.assertEqual(self.run_tool(), expected)
        self.assertEqual(self.run_tool("--suite", "all"), expected)
