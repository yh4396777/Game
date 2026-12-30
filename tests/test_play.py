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
                      "item_view", "opening_016", "overnight", "water_book", "side_streets", "raincoat_story", "phone_016", "settlement_016", "pack16", "facilities", "facilities_ui",
                      "record_story", "record_live", "record_encounter", "record_visit", "night_resupply_016", "aid", "report_recovery",
                      "ui_contract", "foley", "parcel", "window_display", "neighbourhood",
                      "handcraft", "retail_growth", "counter_growth_ui", "till_view", "transfer_advice", "production_flow", "production_ui",
                      "first_guidance", "field_supply", "daily_needs", "keeper_face", "walk_cycle", "keeper_controls",
                      "air", "case_search", "false_bottom", "find_grade", "local_containers", "search_sound", "radio_freight", "night_pressure", "street_people",
                      "night_tools", "pack_snap", "business_access", "sorting", "night_vigor", "dry_bag", "night_counter",
                      "radio_deal", "reclaim_spring", "baker", "pickup_rehearsal", "first_week", "shop_growth",
                      "street_prices", "coastal_workshop", "coastal", "coastal_guidance", "motion_study", "light_study", "portrait_study",
                      "water_story_019", "district_depth_019", "pack_windows_019", "last_bottle_019", "order_guidance_019", "late_workshop_019", "acceptance_paths_019", "persistence_paths_019", "workshop_matrix_019", "conversation_paths_019", "pack_actions_019", "loop_evidence_019", "ferry_motion_019", "audio_019", "body_motion_019", "preferences_019", "story_019", "facility_depth_019", "survival_019", "consumables", "consumption_ui", "city_019", "trade_019", "cabinet_ui_019", "cabinets_019", "delivery_019", "route_walk_019", "vertical", "stairs", "anatomy_019",
                      "pack_chords", "line_bells", "line_supply", "cast_catalog", "night_content", "story_content", "loot_crate", "trail_content", "trail_stories", "trail_walk", "trail_map",
                      "trail_landmarks", "scene_intent", "passage", "night_framing", "night_frame", "street_salvage", "cable_freight", "return_load", "handover", "keeper_condition",
                      "field_detail", "receptacles", "loot_variants", "trail_access", "patrol_sense", "street_life", "watch_device", "avenue_distance", "road_decks", "street_levels", "vertical_props", "vertical_contacts", "yard_walk", "yard_breach", "road_folk", "street_power", "street_density", "pull_bell", "keeper_attitude", "field_gear", "wing_inquiry", "wing_ambush", "wing_gear", "weapon_mods", "wing_routes", "field_wheel"):
            expected.append(("--script", f"res://tests/{suite}.gd"))
        expected.append(("--quit-after", "60", "--", "--test"))
        self.assertEqual(self.run_tool(), expected)
        self.assertEqual(self.run_tool("--suite", "all"), expected)
