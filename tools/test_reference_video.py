"""Run from the project root with py -3 -m unittest tools.test_reference_video."""
import argparse
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from tools import reference_video as video


class ReferenceVideo(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.path = self.root / "街灯.mp4"
        self.path.write_bytes(b"local")
        self.meta = dict(sha256=video.digest(self.path), duration=2)
        self.folder = self.root / ("frames-" + self.meta["sha256"][:12])

    def test_clock(self):
        self.assertAlmostEqual(video.clock("1:02:03.25"), 3723.25)
        for code in ["", "1:60", "NaN", "inf", "1::2", "-1", "0:1:2:3"]:
            with self.subTest(code=code), self.assertRaises(ValueError):
                video.clock(code)

    def test_partial_or_manifest_never_probed(self):
        with patch.object(video, "run") as run:
            for suffix in [".part", ".part-Frag7", ".TEMP.mp4", ".MPD", ".m3u8", ".tmp", ".crdownload", ".ytdl"]:
                piece = self.root / ("incoming" + suffix)
                piece.write_bytes(b"partial")
                with self.assertRaises(ValueError):
                    video.verify(piece)
            run.assert_not_called()

    def test_growing_file_never_probed(self):
        def more(_):
            self.path.write_bytes(b"growing file")
        with patch.object(video, "run") as run, patch.object(video.time, "sleep", more):
            with self.assertRaisesRegex(ValueError, "写入"):
                video.verify(self.path)
            run.assert_not_called()

    def test_one_writer_per_source(self):
        with video.exclusive(self.root):
            with self.assertRaises(OSError):
                with video.exclusive(self.root):
                    self.fail("second lock should fail")
        with video.exclusive(self.root):
            pass

    def test_interrupted_download_continues(self):
        partial = self.root / "incoming" / "source.video.part"
        url = "https://example.invalid/video"
        def interrupt(*args):
            self.assertIn("--continue-at", args)
            self.assertEqual(args[args.index("--output")+1], str(partial))
            partial.write_bytes(b"part")
            raise subprocess.CalledProcessError(18, "curl")
        def resume(*args):
            self.assertEqual(partial.read_bytes(), b"part")
            with partial.open("ab") as f:
                f.write(b"two")
        with patch.object(video, "run", side_effect=interrupt):
            with self.assertRaises(subprocess.CalledProcessError):
                video.download(url, self.root, True)
        with patch.object(video, "run", side_effect=resume):
            final = video.download(url, self.root, True)
        self.assertEqual(final.read_bytes(), b"parttwo")
        self.assertFalse(partial.exists())

    def test_web_download_is_video_only(self):
        def install(*args):
            self.assertIn("[acodec=none]", args[args.index("--format")+1])
            self.assertIn("--abort-on-unavailable-fragments", args)
            final = self.root / "incoming" / "source.mp4"
            final.write_bytes(b"a")
            return str(final)
        with patch.object(video, "run", side_effect=install):
            self.assertEqual(video.download("https://example.invalid/a", self.root, False).name, "source.mp4")

    def test_empty_truncated_and_not_video(self):
        probe = dict(format=dict(duration="20.0", format_name="mov"),
                     streams=[dict(codec_type="video", width=400, height=300)])
        with patch.object(video.time, "sleep"):
            with patch.object(video, "run", side_effect=[json.dumps(probe), "frame=3\nout_time_us=987000\nprogress=end"]):
                with self.assertRaisesRegex(ValueError, "短于片长"):
                    video.verify(self.path)
            probe["streams"][0]["codec_type"] = "audio"
            with patch.object(video, "run", return_value=json.dumps(probe)):
                with self.assertRaisesRegex(ValueError, "画面"):
                    video.verify(self.path)
            self.path.write_bytes(b"")
            with self.assertRaisesRegex(ValueError, "为空"):
                video.verify(self.path)

    def test_cache_change_rejected_no_redownload(self):
        opts = argparse.Namespace(source="https://example.invalid/film?ticket=hidden",
                                  cache=self.root, direct=False, at=None)
        def put(url, folder, direct):
            p = folder / "source.mp4"
            p.write_bytes(b"local")
            return p
        with patch.object(video, "download", side_effect=put) as fetch, patch.object(video.time, "sleep"), \
                patch.object(video, "verify", return_value=dict(**self.meta, frames=24)) as check, redirect_stdout(io.StringIO()):
            record = video.inspect(opts)
            self.assertNotIn("hidden", record.read_text(encoding="utf-8"))
            video.inspect(opts)
            p = record.parent / "source.mp4"
            p.write_bytes(b"wrong")
            with self.assertRaisesRegex(ValueError, "不符"):
                video.inspect(opts)
            self.assertEqual(p.read_bytes(), b"wrong")
            self.assertEqual(fetch.call_count, 1)
            self.assertEqual(check.call_count, 2)

    def test_incomplete_frame_batch_cannot_reuse_old_temporary(self):
        self.folder.mkdir()
        (self.folder / "frame.tmp.png").write_bytes(b"old")
        def only_first(*args):
            self.assertIn("file,pipe", args)
            self.assertIn("-an", args)
            if args[-1].endswith("0000000250.png"):
                Path(args[-1]).write_bytes(b"first")
        with patch.object(video, "run", side_effect=only_first):
            with self.assertRaisesRegex(ValueError, "无效"):
                video.extract(self.path, self.root, self.meta, [.25, .5])
        self.assertEqual([f.name for f in self.folder.iterdir()], ["frame.tmp.png"])

    def test_bad_timestamps(self):
        for times in [[2.], [.5001, .5002]]:
            with self.assertRaises(ValueError):
                video.extract(self.path, self.root, self.meta, times)

    @unittest.skipUnless(shutil.which("ffprobe") and shutil.which("ffmpeg"), "ffmpeg required")
    def test_local_silent_film_full_decode_append_and_repeat(self):
        video.run("ffmpeg", "-v", "error", "-nostdin", "-y", "-f", "lavfi", "-i",
                  "testsrc2=size=120x80:rate=10:duration=2", "-an", "-c:v", "mpeg4", str(self.path))
        opts = argparse.Namespace(source=str(self.path), direct=False, cache=self.root / "审看", at=["00:00.5", "1"])
        original = video.digest(self.path)
        with patch.object(video.time, "sleep"), redirect_stdout(io.StringIO()):
            record = video.inspect(opts)
            opts.at = ["0.25", "1", "0.25"]
            self.assertEqual(video.inspect(opts), record)
        meta = json.loads(record.read_text(encoding="utf-8"))
        self.assertEqual(meta["frames"], 20)
        self.assertEqual([s["codec_type"] for s in meta["streams"]], ["video"])
        self.assertEqual(video.digest(self.path), original)
        self.assertEqual(meta["file"], self.path.name)
        result = record.parent / ("frames-" + original[:12])
        self.assertEqual(json.loads((result / "frames.json").read_text(encoding="utf-8"))["seconds"], [.25, .5, 1])
        self.assertEqual(len(list(result.glob("*.png"))), 3)


if __name__ == "__main__":
    unittest.main()
