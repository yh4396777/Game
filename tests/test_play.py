"""Exercise suite selection without a real editor, game, or save."""
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import ANY, patch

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

    def test_release_stops_before_replacing_files_on_internal_copy(self):
        for export in (play.export_windows, play.export_web):
            with self.subTest(export=export.__name__), patch.object(play, "LOCAL_SUITES", True), \
                    patch.object(play, "headless", side_effect=RuntimeError("internal copy")) as check, \
                    patch.object(play, "check_template") as template:
                with self.assertRaisesRegex(RuntimeError, "internal copy"):
                    export("test-engine")
                check.assert_called_once_with("test-engine", "--script", "res://tests/ui_contract.gd", env=ANY)
                template.assert_not_called()

    def test_export_walks_real_controls_in_disposable_user_data(self):
        required = ["ui_contract", "typography", "ink_ui", "map_phone_review", "business_ui", "field_ui",
                    "production_ui", "parcel", "pilot", "record_handling", "record_visit", "record_quay",
                    "record_story", "record_live", "foley"]
        for export in (play.export_windows, play.export_web):
            with self.subTest(export=export.__name__), patch.object(play, "LOCAL_SUITES", True), \
                    patch.dict(os.environ, {"FOG_TRAIL_SHOTS": "real-shots", "APPDATA": "real-save"}), \
                    patch.object(play, "headless", side_effect=[None] * (len(required) - 1) + [RuntimeError("live UI")]) as run, \
                    patch.object(play, "check_template") as template:
                with self.assertRaisesRegex(RuntimeError, "live UI"):
                    export("test-engine")
                self.assertEqual([call.args[-1] for call in run.call_args_list],
                                 [f"res://tests/{suite}.gd" for suite in required])
                self.assertEqual(len({item.kwargs["env"]["APPDATA"] for item in run.call_args_list}), len(required))
                for call in run.call_args_list:
                    sandbox = call.kwargs["env"]
                    self.assertNotIn("FOG_TRAIL_SHOTS", sandbox)
                    self.assertNotEqual(sandbox["APPDATA"], "real-save")
                    self.assertFalse(Path(sandbox["APPDATA"]).exists())
                    self.assertEqual(os.environ["APPDATA"], "real-save")
                template.assert_not_called()
            with patch.object(play, "LOCAL_SUITES", False), patch.object(play, "check_template") as template:
                with self.assertRaisesRegex(RuntimeError, "完整工程"):
                    export("test-engine")
                template.assert_not_called()

    def test_missing_project(self):
        with self.assertRaisesRegex(RuntimeError, "game/project.godot"):
            self.run_tool()

    def test_pack_must_be_checked_outside_working_tree(self):
        pack = self.game / "index.pck"
        pack.touch()
        def inspect(*args, project, env):
            self.assertEqual(args[-1], pack.resolve())
            self.assertTrue((project / "check_release.gd").is_file())
            self.assertTrue((project / "project.godot").is_file())
            self.assertFalse((project / "tests").exists())
            self.assertNotEqual(project, play.GAME)
            self.assertNotIn("FOG_TRAIL_SHOTS", env)
            self.assertEqual(project.parent, Path(env["APPDATA"]))
            return "FOG_RELEASE_CONTENT_OK\n"
        with patch.dict(os.environ, {"FOG_TRAIL_SHOTS": "real-shots"}), \
                patch.object(play, "headless", side_effect=inspect) as run:
            play.check_release_pack("test-engine", pack)
            self.assertFalse(run.call_args.kwargs["project"].exists())
        with patch.object(play, "headless", return_value="Godot Engine\n"):
            with self.assertRaisesRegex(RuntimeError, "未能确认"):
                play.check_release_pack("test-engine", pack)

    def test_pack_with_tests_does_not_replace_previous_release(self):
        def stage(_exe, _flag, _preset, path):
            path.write_bytes(b"new release")
            if path.suffix == ".html":
                for extension in (".js", ".wasm", ".pck"):
                    path.with_suffix(extension).write_bytes(b"new")
        template = self.game / "template"
        template.touch()
        for export, name in ((play.export_windows, "FogHarbor.exe"), (play.export_web, "index.html")):
            previous = self.game / name
            previous.write_bytes(b"old")
            with self.subTest(export=export.__name__), patch.multiple(
                    play, DIST=self.game, WEB=self.game, WIN_TEMPLATE=template), \
                    patch.object(play, "check_player_copy"), patch.object(play, "check_template"), \
                    patch.object(play, "headless", side_effect=stage), \
                    patch.object(play, "check_release_pack", side_effect=RuntimeError("tests present")) as check:
                with self.assertRaisesRegex(RuntimeError, "tests present"):
                    export("test-engine")
                self.assertEqual(check.call_args.args[1].name, "index.pck" if name == "index.html" else name)
                self.assertEqual(previous.read_bytes(), b"old")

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
                      "ui_contract", "typography", "foley", "parcel", "window_display", "neighbourhood",
                      "handcraft", "bench_materials", "retail_growth", "counter_growth_ui", "till_view", "counter_space", "till_antique", "dock_bakery", "return_crates", "dynamo", "transfer_advice", "production_flow", "production_ui",
                      "closing_roll", "street_evidence", "quay_exchange", "surface_ink", "bench_fittings", "family_print", "gantry_shift", "lettering", "loot_profile", "night_routes", "signal_post", "night_shift", "street_depth", "shelf_order", "guest_light", "pressure_ladder", "crew_performance", "yard_freight", "field_load", "indigo_goods", "desk_roster", "night_illumination", "search_light", "neighbour_sales", "pilot_channels", "pilot_gangway", "gate_hands", "night_threshold", "bench_pick", "route_wear", "south_freight", "trace_photos", "record_handling", "guest_footing", "dialogue_space", "water_station", "ground_contact", "record_quay", "stock_slip", "batch_rack", "count_entry", "harbor_cursor", "pilot", "wrist_oiler", "street_visual", "street_shelter",
                      "first_guidance", "west_window", "west_lane_weather", "shop_landmarks", "west_lane_errands", "map_phone_review", "floor_plan", "field_decision", "west_lane_story", "harbor_performance", "milo_visit", "field_supply", "daily_needs", "keeper_face", "walk_cycle", "keeper_controls",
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
