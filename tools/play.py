"""Run Fog Harbor, export Web or package the standalone Windows game."""
import argparse
from functools import partial
import hashlib
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread
import webbrowser

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
WEB = ROOT / "build" / "web"
TEMPLATE = WEB.parent / "templates" / "web_release.zip"
DIGEST = "ea15200d6d393ac13028bcb236e51b3d401810fc9d0b1f2f29374d2443eda274"


WIN_TEMPLATE = TEMPLATE.with_name("windows_release_x86_64.exe")
WIN_DIGEST = "582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb"
DIST = ROOT / "dist"
LOCAL_SUITES = (ROOT / "game/tests/rules.gd").is_file()
RELEASE_SUITES = (
    "ui_contract", "typography", "ink_ui", "map_phone_review", "business_ui", "field_ui",
    "production_ui", "parcel", "pilot", "record_handling", "record_visit", "record_quay",
    "record_story", "record_live", "foley",
)
SUITES = ("rules", "play", "expedition", "industry", "economy", "campaign", "storage", "sound", "music", "opening", "visits", "visitor_input", "visitor_stage", "cast_review", "decor", "motion", "station", "stage_matrix", "districts", "climate", "cinematic", "bench_models", "hands", "stitch", "commerce", "counter_reading", "business_ui", "field_ui", "ink_ui",
          "item_view", "opening_016", "overnight", "water_book", "side_streets", "raincoat_story", "phone_016", "settlement_016", "pack16", "facilities", "facilities_ui",
          "record_story", "record_live", "record_encounter", "record_visit", "night_resupply_016", "aid", "report_recovery", "ui_contract", "typography",
          "foley", "parcel", "window_display", "neighbourhood",
          "handcraft", "bench_materials", "retail_growth", "counter_growth_ui", "till_view", "counter_space", "till_antique", "dock_bakery", "return_crates", "dynamo", "transfer_advice", "production_flow", "production_ui",
          "closing_roll", "street_evidence", "quay_exchange", "surface_ink", "bench_fittings", "family_print", "gantry_shift", "lettering", "loot_profile", "night_routes", "signal_post", "night_shift", "street_depth", "shelf_order", "guest_light", "pressure_ladder", "crew_performance", "yard_freight", "field_load", "indigo_goods", "desk_roster", "night_illumination", "search_light", "neighbour_sales", "pilot_channels", "pilot_gangway", "gate_hands", "night_threshold", "bench_pick", "route_wear", "south_freight", "trace_photos", "record_handling", "guest_footing", "dialogue_space", "water_station", "ground_contact", "record_quay", "stock_slip", "batch_rack", "count_entry", "harbor_cursor", "pilot", "wrist_oiler", "street_visual", "street_shelter",
          "first_guidance", "west_window", "west_lane_weather", "shop_landmarks", "west_lane_errands", "map_phone_review", "floor_plan", "field_decision", "west_lane_story", "harbor_performance", "milo_visit", "field_supply", "daily_needs", "keeper_face", "walk_cycle", "keeper_controls",
          "air", "case_search", "false_bottom", "find_grade", "local_containers", "search_sound", "radio_freight", "night_pressure", "street_people", "night_tools", "pack_snap", "business_access", "sorting", "night_vigor", "dry_bag", "night_counter",
          "radio_deal", "reclaim_spring", "baker", "pickup_rehearsal",
          "first_week", "shop_growth", "street_prices", "coastal_workshop", "coastal", "coastal_guidance", "motion_study", "light_study", "portrait_study",
          "water_story_019", "district_depth_019", "pack_windows_019", "last_bottle_019", "order_guidance_019", "late_workshop_019", "acceptance_paths_019", "persistence_paths_019", "workshop_matrix_019", "conversation_paths_019", "pack_actions_019", "loop_evidence_019", "ferry_motion_019", "audio_019", "body_motion_019", "preferences_019", "story_019", "facility_depth_019", "survival_019", "consumables", "consumption_ui", "city_019", "trade_019", "cabinet_ui_019", "cabinets_019", "delivery_019", "route_walk_019", "vertical", "stairs", "anatomy_019", "pack_chords", "line_bells", "line_supply", "cast_catalog", "night_content", "story_content", "loot_crate", "trail_content", "trail_stories", "trail_walk", "trail_map", "trail_landmarks", "scene_intent", "passage", "night_framing", "night_frame", "street_salvage", "cable_freight", "return_load", "handover", "keeper_condition", "field_detail", "receptacles", "loot_variants", "trail_access", "patrol_sense", "street_life", "watch_device", "avenue_distance", "road_decks", "street_levels", "vertical_props", "vertical_contacts", "yard_walk", "yard_breach", "road_folk", "street_power", "street_density", "pull_bell", "keeper_attitude", "field_gear", "wing_inquiry", "wing_ambush", "wing_gear", "weapon_mods", "wing_routes", "field_wheel", "boot")


def find_engine():
    if specified := os.environ.get("GODOT_BIN"):
        candidates = [os.path.expanduser(specified)]
    else:
        candidates = ["godot4", "godot"]
        if sys.platform == "win32":
            stem = "Godot_v4.8-stable_win64"
            for drive in ("D:/", "C:/"):
                for folder in (Path(drive) / (stem + ".exe"), Path(drive)):
                    candidates.append(str(folder / (stem + "_console.exe")))
        elif sys.platform == "darwin":
            candidates.append("/Applications/Godot.app/Contents/MacOS/Godot")
    for name in candidates:
        if path := shutil.which(name):
            exe = Path(path).resolve()
            version = subprocess.check_output([exe, "--version"], timeout=15, cwd=GAME)
            if version.strip().startswith(b"4.8.stable"):
                return exe
    raise RuntimeError("找不到 Godot 4.8 stable，请将 GODOT_BIN 设为编辑器可执行文件路径。")


def headless(exe, *args, env=None, project=None):
    project = GAME if project is None else project
    print("Godot", *args, flush=True)
    result = subprocess.run(
        [exe, "--headless", "--path", project, *args], cwd=project, timeout=240, env=env,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace",
    )
    print(result.stdout, end="", flush=True)
    # Some GDScript failures don't cause the engine to exit with a non-zero code.
    if result.returncode or "ERROR:" in result.stdout:
        raise RuntimeError(f"Godot 执行失败，退出码 {result.returncode}。")
    return result.stdout


def check_template(template=TEMPLATE, digest=DIGEST):
    home = Path.home()
    if sys.platform == "win32":
        data = Path(os.environ["APPDATA"]) / "Godot"
    elif sys.platform == "darwin":
        data = home / "Library/Application Support/Godot"
    else:
        data = Path(os.environ.get("XDG_DATA_HOME", home / ".local/share")) / "godot"
    installed = data / "export_templates" / "4.8.stable" / template.name
    source = template if template.is_file() else installed
    if not source.is_file():
        raise RuntimeError(
            f"请安装 Godot 4.8 stable 导出模板，或将 {template.name} 放在 {template}\n"
            "https://github.com/godotengine/godot-builds/releases/tag/4.8-stable"
        )
    with source.open("rb") as file:
        if hashlib.file_digest(file, "sha256").hexdigest() != digest:
            raise RuntimeError(f"导出模板与 4.8 stable 校验值不符，请检查 {source}")
    if source != template:
        template.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, template)


def isolated_env(directory):
    env = {name: value for name, value in os.environ.items() if not name.startswith("FOG_")}
    for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        env[key] = str(directory)
    return env


def run_suite(exe, suite):
    with TemporaryDirectory(prefix="fog-review-") as directory:
        env = isolated_env(directory)
        if suite == "boot":
            headless(exe, "--quit-after", "60", "--", "--test", env=env)
        else:
            headless(exe, "--script", f"res://tests/{suite}.gd", env=env)


def check_player_copy(exe):
    # 第一遍查运行源和导出配置，第二遍实际走界面与物件。不让试用存档、截图落到玩家目录。
    if not LOCAL_SUITES:
        raise RuntimeError("缺少游戏的界面检查脚本，请从完整工程导出。")
    for suite in RELEASE_SUITES:
        run_suite(exe, suite)


def check_release_pack(exe, pack):
    # 另开空工程。直接在工作树里挂载会从本地读到被排除的脚本。
    with TemporaryDirectory(prefix="fog-pack-") as directory:
        probe = Path(directory) / "probe"
        probe.mkdir()
        (probe / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        shutil.copyfile(ROOT / "tools/check_release.gd", probe / "check_release.gd")
        output = headless(exe, "--script", "res://check_release.gd", "--", pack.resolve(),
                          project=probe, env=isolated_env(directory))
        if "FOG_RELEASE_CONTENT_OK" not in output.splitlines():
            raise RuntimeError("未能确认成品中的游戏资源和测试目录。")


def export_windows(exe):
    check_player_copy(exe)
    check_template(WIN_TEMPLATE, WIN_DIGEST)
    DIST.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=DIST) as stage:
        out = Path(stage) / "FogHarbor.exe"
        headless(exe, "--export-release", "Windows Desktop", out)
        if not out.is_file() or out.stat().st_size <= WIN_TEMPLATE.stat().st_size or out.with_suffix(".pck").exists():
            raise RuntimeError("未生成内嵌游戏资源的 Windows 可执行文件")
        check_release_pack(exe, out)
        with out.open("rb") as file:
            digest = hashlib.file_digest(file, "sha256").hexdigest()
        sums = out.with_name("SHA256SUMS.txt")
        sums.write_text(f"{digest}  {out.name}\n", encoding="ascii", newline="\n")
        out.replace(DIST / out.name)
        sums.replace(DIST / sums.name)
    print(DIST / out.name, digest, flush=True)


def export_web(exe):
    check_player_copy(exe)
    check_template()
    WEB.mkdir(parents=True, exist_ok=True)
    # Validate a fresh export before replacing files from the previous build.
    with TemporaryDirectory(dir=WEB.parent) as stage:
        out = Path(stage)
        headless(exe, "--export-release", "Web", out / "index.html")
        for extension in ("html", "js", "wasm", "pck"):
            file = out / f"index.{extension}"
            if not file.is_file() or not file.stat().st_size:
                raise RuntimeError(f"导出文件缺失或为空，检查 {file.name}")
        check_release_pack(exe, out / "index.pck")
        for file in out.iterdir():
            if file.is_file():
                file.replace(WEB / file.name)
    print(WEB / "index.html", flush=True)


class GodotHandler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

    # Windows may map .js to text/plain. Audio worklets require JavaScript MIME.
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".js": "text/javascript",
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
    }


def serve(port, launch):
    handler = partial(GodotHandler, directory=str(WEB))
    with ThreadingHTTPServer(("127.0.0.1", port), handler) as server:
        url = f"http://127.0.0.1:{server.server_port}/"
        print(f"{url}  ·  Ctrl+C 停止", flush=True)
        if launch:
            Thread(target=webbrowser.open, args=(url,), daemon=True).start()
        server.serve_forever()


def main():
    parser = argparse.ArgumentParser(description="雾港杂货铺 · Godot 4.8 stable")
    parser.add_argument("action", nargs="?", default="desktop",
                        choices=["desktop", "web", "export", "windows"] + (["test"] if LOCAL_SUITES else []),
                        help="桌面试玩、本机网页、仅导出网页、导出 Windows 单文件")
    parser.add_argument("--no-browser", action="store_true", help="启动网页服务后不打开浏览器")
    parser.add_argument("--port", type=int, default=8765, help="本机网页端口，默认 8765")
    parser.set_defaults(suite=None)
    if LOCAL_SUITES:
        parser.add_argument("--suite", choices=[*SUITES, "all"])
    args = parser.parse_args()
    if args.suite and args.action != "test":
        parser.error("--suite 只用于 test")
    if not (GAME / "project.godot").is_file():
        raise RuntimeError("未找到 game/project.godot。请在原游戏工程中运行，工作流包未附游戏主体。")
    if not 0 <= args.port <= 65535:
        parser.error("端口范围为 0 至 65535")
    exe = find_engine()
    headless(exe, "--import")
    if args.action == "desktop":
        return subprocess.call([exe, "--path", GAME], cwd=GAME)
    if args.action == "windows":
        export_windows(exe)
    elif args.action == "test":
        suites = SUITES if args.suite in (None, "all") else (args.suite,)
        for suite in suites:
            run_suite(exe, suite)
    else:
        export_web(exe)
        if args.action == "web":
            serve(args.port, not args.no_browser)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
