"""Run with py -3 -m unittest tools.test_scene_audit from the project root."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from PIL import Image

from tools import scene_audit as audit


class SceneAudit(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()

    def make(self, name, keys, mode="default", rendered=True):
        path = self.root / name
        path.mkdir()
        frames = [{"id": k, "file": f"{n}.png", "group": "trail", "actor_rect": [6, 6, 16, 24],
                   "props": [{"id": "trail_box_test", "rect": [28, 8, 16, 20]}]}
                  for n, k in enumerate(keys)]
        (path / "manifest.json").write_text(json.dumps(
            dict(width=64, height=48, frames=frames, mode=mode, rendered=rendered)), encoding="utf-8")
        return path

    def test_compact_frames(self):
        sandbox = self.make("small", ["trail-pump"])
        manifest = sandbox / "manifest.json"
        manifest.write_text(manifest.read_text(encoding="utf-8").replace("0.png","0.jpg"), encoding="utf-8")
        Image.linear_gradient("L").resize((64, 48)).save(sandbox / "0.jpg", quality=89)
        self.assertEqual(audit.review(sandbox)["errors"], 0)

    def test_missing_bad_blank_and_unrendered(self):
        current = self.make("current", ["missing", "bad", "blank", "wrong-size"])
        (current / "1.png").write_bytes(b"unreadable")
        Image.new("RGB", (64, 48)).save(current / "2.png")
        Image.new("RGBA", (4, 3)).save(current / "3.png")
        summary = audit.review(current)
        self.assertEqual(summary["errors"], 3)
        self.assertEqual(summary["flags"]["疑似空帧"], 2)
        dry = self.make("dry", ["only"], rendered=False)
        self.assertEqual(audit.review(dry)["errors"], 1)

    def test_local_lighting(self):
        pixel = Image.new("RGB", (96, 96), "#202020")
        pixel.paste("#ff9922", (32, 18, 64, 65))
        pixel.paste("#ffffff", (40, 65, 56, 69))
        result = audit.subject(pixel, pixel.convert("L"), "obj", [32, 18, 32, 47], "container")
        self.assertGreater(result["warmth"], 34)
        self.assertGreater(result["light"], 56)
        self.assertIn("脚下偏亮", result["flags"])
        self.assertGreater(result["contrast"], 10)

    def test_pairs_across_modes_and_originals(self):
        previous = self.make("previous", ["a", "b"])
        current = self.make("new", ["a", "</script><script>"], "quick")
        for folder, n in [(previous, 0), (previous, 1), (current, 0), (current, 1)]:
            Image.linear_gradient("L").resize((64, 48)).save(folder / f"{n}.png")
        source = (current / "0.png").read_bytes()
        self.assertEqual(audit.review(current, previous)["matched"], 1)
        self.assertEqual(audit.review(current, previous)["errors"], 0)
        self.assertEqual(source, (current / "0.png").read_bytes())
        report = current / "report"
        for filename in ("index.html", "audit.csv", "subjects.csv", "audit.json"):
            self.assertTrue((report / filename).is_file())
            self.assertTrue((current / "report-002" / filename).is_file())
        self.assertNotIn("</script><script>", (report / "index.html").read_text(encoding="utf-8"))
        data = json.loads((report / "audit.json").read_text(encoding="utf-8"))
        self.assertEqual(len(data["frames"]), 2)
        self.assertEqual(data["frames"][0]["delta"], 0)
        self.assertEqual(data["frames"][1]["pair"], "新增机位")

    def test_same_mode_omission_and_log(self):
        base = self.make("before", ["west", "east"])
        current = self.make("after", ["east"])
        (current / "capture.log").write_text("SCRIPT ERROR: example", encoding="utf-8")
        summary = audit.review(current, base)
        self.assertEqual((summary["count"], summary["errors"], summary["failed"]), (2, 2, 1))

    def test_reject_duplicate_or_escaped_paths(self):
        with self.assertRaises(ValueError):
            audit.manifest(self.make("invalid", ["street", "street"]))
        with self.assertRaises(ValueError):
            audit.relative_image(self.root, "../outside.png", self.root)
        self.assertEqual(audit.cell("=1+2"), "'=1+2")

    @patch.object(audit, "find_engine", return_value="godot")
    @patch.object(audit.subprocess, "run")
    def test_capture_isolated_and_exclusive(self, run, _engine):
        out = self.root / "run"
        run.return_value.returncode = 0
        run.return_value.stdout = b""
        with self.assertRaises(RuntimeError):  # no manifest
            audit.capture(out, "vertical")
        command = run.call_args.args[0]
        self.assertIn("Dummy", command)
        self.assertIn("--vertical", command)
        self.assertNotIn("--headless", command)
        env = run.call_args.kwargs["env"]
        self.assertTrue(Path(env["APPDATA"]).is_relative_to(out))
        with self.assertRaises(FileExistsError):
            audit.capture(out, "quick")
        self.assertEqual(run.call_count, 2)


if __name__ == "__main__":
    unittest.main()
