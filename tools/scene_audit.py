"""Capture Fog Harbor's camera sweep and inspect frames offline."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from collections import Counter
import csv
from datetime import datetime
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import quote

from PIL import Image, ImageStat

if __package__:
    from .play import GAME, ROOT, find_engine
else:
    from play import GAME, ROOT, find_engine

DEFAULT_DIR = ROOT / "build" / "scene-audit"
SIZES = {"quick": 16, "default": 129, "full": 4689, "vertical": 38}
MiB = 1024 * 1024
VERTICAL_NAMES = {"steps": "楼梯", "heap": "攀越堆垛", "escalator": "自动扶梯", "pipe": "攀管",
         "lift": "升降梯", "spiral": "旋梯", "drop": "跳落"}


def titles():
    names = {"opening-bedside": "开场卧室", "shop-shelf": "杂货铺货架"}
    for source, field, prefix in [("trail", "segments", "trail"), ("night", "places", "interior")]:
        path = GAME / "data" / (source + ".json")
        if path.is_file():
            data = json.loads(path.read_text(encoding="utf-8"))
            names.update({prefix + "-" + k: v["name"] for k, v in data[field].items()})
    return names


def new_dir(folder, name):
    for n in range(1, 10000):
        path = folder / (name if n == 1 else f"{name}-{n:03}")
        try:
            path.mkdir(parents=True)
        except FileExistsError:
            continue
        return path
    raise FileExistsError(f"{folder} 中已有过多同名目录")


def capture(out, mode, compact=False, reel=False):
    exe = find_engine()
    if reel and (mode != "vertical" or not shutil.which("ffmpeg")):
        raise ValueError("录制上下通路需要 --vertical 和可运行的 ffmpeg")
    if not (GAME / "tests/scene_sweep.gd").is_file():
        raise FileNotFoundError("项目缺少 game/tests/scene_sweep.gd")
    parent = out.parent if out else DEFAULT_DIR
    parent.mkdir(parents=True, exist_ok=True)
    # Measured PNGs are usually 1–1.6 MiB. Keep room for the log and reports.
    estimate = (SIZES[mode] * (0.48 if compact else 1.65) + 320) * MiB
    if shutil.disk_usage(parent).free < estimate:
        raise OSError(f"{mode} 建议预留 {estimate / 1024**3:.1f} GiB。请用 --out 另选磁盘上的新目录。")
    if out:
        out.mkdir(exist_ok=False)
    else:
        out = new_dir(parent, datetime.now().strftime("%Y%m%d-%H%M%S") + "-" + mode)
    cmd = [exe, "--path", GAME, "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility",
           "--resolution", "1280x720", "--position", "-2600,-2600",
           "--quit-after", str(3000 if reel else SIZES[mode] * 3 + 120),
           "--script", "res://tests/scene_sweep.gd", "--", "--out", out]
    if mode != "default":
        cmd.append("--" + mode)
    if compact:
        cmd.append("--compact")
    options = {}
    if sys.platform == "win32":
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = subprocess.SW_HIDE
        options.update(startupinfo=startup, creationflags=subprocess.CREATE_NO_WINDOW)
    log = out / "capture.log"
    print(f"截图写入 {out}，预计 {SIZES[mode]} 帧", flush=True)
    with tempfile.TemporaryDirectory(dir=out, ignore_cleanup_errors=True) as home, log.open("xb") as output:
        env = dict(os.environ, APPDATA=home, LOCALAPPDATA=home, XDG_DATA_HOME=home,
                   XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home)
        if sys.platform != "win32":
            env["HOME"] = home
        check = subprocess.run([exe, "--headless", "--audio-driver", "Dummy", "--path", GAME,
                                "--check-only", "--script", "res://tests/scene_sweep.gd"],
                               cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                               timeout=120, **options)
        if check.returncode or b"ERROR:" in check.stdout:
            output.write(check.stdout)
            raise RuntimeError(f"Godot 预检失败，详见 {log}\n{check.stdout.decode('utf-8', 'replace')[:1250]}")
        if reel:
            clips = Path(home) / "captures"
            clips.mkdir()
            cmd.extend(["--reel",clips])
        result = subprocess.run(cmd, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT,
                                timeout=14400 if mode == "full" else 1200, **options)
        if reel and result.returncode==0 and (out / "manifest.json").is_file():
            subprocess.run(["ffmpeg","-nostdin","-v","error","-n","-framerate","30","-i",clips / "%05d.jpg",
                            "-an","-c:v","libx264","-preset","fast","-crf","17","-pix_fmt","yuv420p",
                            "-movflags","+faststart",out / "traversal.mp4"],
                           check=True,timeout=300,stdout=output,stderr=subprocess.STDOUT,**options)
    logs = log.read_text(encoding="utf-8", errors="replace")
    if result.returncode or "ERROR:" in logs or not (out / "manifest.json").exists():
        raise RuntimeError(f"Godot 截图失败，原始输出保留在 {log}\n{logs[:1250]}")
    return out


def manifest(folder):
    data = json.loads((folder / "manifest.json").read_text(encoding="utf-8-sig"))
    log = folder / "capture.log"
    if log.is_file() and "ERROR:" in log.read_text(encoding="utf-8", errors="replace"):
        data["failed"] = max(1, data.get("failed", 0))
    frames = data.get("frames")
    if not isinstance(frames, list) or not frames:
        raise ValueError(f"截图清单无机位 {folder}")
    names = titles()
    index = {}
    for item in frames:
        key = item.get("id")
        if not isinstance(key, str) or not key or key in index:
            raise ValueError(f"机位编号缺失或重复 {key!r}")
        if not item.get("title"):
            item["title"] = names.get(key, "")
            if item.get("group") == "vertical":
                zone = item.get("zone", "")
                action = item.get("focus", "")
                item["title"] = names.get("trail-" + zone, zone) + " · " + VERTICAL_NAMES.get(action, action)
        index[key] = item
    return data, index


def relative_image(folder, file, output):
    path = (folder / file).resolve()
    if path.suffix.lower() not in {".png", ".jpg"} or not path.is_relative_to(folder):
        raise ValueError("仅支持清单同目录及其子目录中的 PNG 或 JPG")
    try:
        rel = os.path.relpath(path, output)
    except ValueError:  # Windows volumes can differ.
        return path, path.as_uri()
    return path, quote(Path(rel).as_posix(), safe="/")


def percentile(hist, ratio):
    target = sum(hist) * ratio
    total = 0
    for value, count in enumerate(hist):
        total += count
        if total >= target:
            return value
    return 255


def exposure(gray):
    hist = gray.histogram()
    count = sum(hist)
    stats = {f"p{n}": percentile(hist, n / 100) for n in (1, 5, 50, 95, 99)}
    stats["mean"] = round(sum(level * n for level, n in enumerate(hist)) / count, 1)
    stats["dark"] = round(sum(hist[:9]) / count * 100, 1)
    stats["bright"] = round(sum(hist[247:]) / count * 100, 1)
    issues = []
    if stats["p99"] - stats["p1"] <= 4:
        issues.append("疑似空帧")
    elif stats["p50"] <= 12 and stats["p95"] < 44:
        issues.append("大面积欠曝")
    elif stats["p50"] >= 222 or stats["bright"] > 15:
        issues.append("高光溢出")
    return stats, issues


def sample(image, areas):
    """Combine non-overlapping pixel regions, clipped to the viewport."""
    means = [0.] * len(image.getbands())
    total = 0
    for left, top, right, bottom in areas:
        left, right = max(0, left), min(image.width, right)
        top, bottom = max(0, top), min(image.height, bottom)
        if right <= left or bottom <= top:
            continue
        rect = image.crop((left, top, right, bottom))
        values = ImageStat.Stat(rect).sum
        means = [a + b for a, b in zip(means, values)]
        total += (right - left) * (bottom - top)
    return [value / total for value in means] if total else None


def luma(rgb):
    r, g, b = rgb
    return .299 * r + .587 * g + .114 * b


def subject(image, gray, key, rect, role):
    """Compare the subject, narrow side bands and the ground under its feet."""
    record = {"id": key, "role": role, "rect": rect, "flags": []}
    if not isinstance(rect, list) or len(rect) != 4 or not all(type(v) in (int, float) for v in rect):
        return dict(record, rect=[], flags=["触点数据异常"])
    x, y, w, h = map(round, rect)
    right, bottom = x + w, y + h
    if w < 4 or h < 4 or x < 0 or y < 0 or right > image.width or bottom > image.height:
        return dict(record, flags=["触点越界"])
    margin = min(32, max(4, w // 5))
    edge = max(1, min(6, w // 10))
    top, end = y + h // 6, bottom - h // 8
    center = sample(image, [(x + edge, top, right - edge, end)])
    ring = sample(image, [(x - margin, top, x, end), (right, top, right + margin, end)])
    if not center or not ring:
        return record
    delta = luma(center) - luma(ring)
    warmth = (center[0] - center[2]) - (ring[0] - ring[2])
    record.update(light=round(delta, 1), warmth=round(warmth, 1))
    if abs(delta) > 56:
        record["flags"].append("局部明暗突变")
    if abs(warmth) > 34:
        record["flags"].append("局部冷暖突变")
    edges = []
    for side, d in [(x, edge), (right, -edge)]:
        a = sample(gray, [(min(side, side + d), top, max(side, side + d), end)])
        b = sample(gray, [(min(side, side - d), top, max(side, side - d), end)])
        if a and b:
            edges.append(abs(a[0] - b[0]))
    if edges:
        record["contrast"] = round(sum(edges) / len(edges), 1)
        if max(edges) < 5 and abs(delta) < 6:
            record["flags"].append("轮廓偏弱")
    ground = min(10, max(3, h // 16))
    foot = sample(gray, [(x + w // 4, bottom, right - w // 4, bottom + ground)])
    sides = sample(gray, [(x - margin, bottom, x, bottom + ground),
                          (right, bottom, right + margin, bottom + ground)])
    if foot and sides:
        record["ground"] = round(foot[0] - sides[0], 1)
        if foot[0] - sides[0] > (10 if role == "actor" else 26):
            record["flags"].append("脚下偏亮")
    return record


def read_frame(folder, data, frame, output):
    record = {key: frame.get(key, "") for key in ("id", "group", "file", "focus", "hour", "level", "title")}
    record.update(url="", issues=[], subjects=[], exposure={}, width=data.get("width", 1280),
                  height=data.get("height", 720), error="")
    if "progress" in frame:
        record["progress"] = frame["progress"]
    if data.get("rendered") is False:
        return dict(record, error="未渲染")
    try:
        path, url = relative_image(folder, frame.get("file") or "", output)
        with Image.open(path, formats=["PNG","JPEG"]) as source:
            image = source.convert("RGB")
            gray = source.convert("L")
            record.update(url=url, width=source.width, height=source.height)
            stats, flags = exposure(gray)
            if source.size != (data.get("width", 1280), data.get("height", 720)):
                record["error"] = "尺寸不符"
            if "A" in source.getbands() and source.getextrema()[-1][1] < 4:
                flags = ["疑似空帧"]
            record.update(exposure=stats, issues=flags)
            if "疑似空帧" in flags:
                return record
            subjects = [subject(image, gray, "主角", frame.get("actor_rect"), "actor")]
            for prop in frame.get("props", []):
                key = prop.get("id", "")
                role = "container" if key.startswith(("trail_box_", "waybox_")) else "prop"
                if frame.get("group") == "vertical":
                    role = "route"
                obj = subject(image, gray, key, prop.get("rect"), role)
                obj["label"] = prop.get("label", "") or (VERTICAL_NAMES.get(key, "") if role == "route" else "")
                subjects.append(obj)
            if frame.get("group") == "vertical":
                # A mid-flight pose has no ground directly beneath its projection.
                for obj in subjects:
                    obj.pop("ground", None)
                    obj["flags"] = [flag for flag in obj["flags"] if flag != "脚下偏亮"]
            record["subjects"] = subjects
            record["issues"] = list(dict.fromkeys(flags + [f for s in subjects for f in s["flags"]]))
    except FileNotFoundError:
        record["error"] = "缺帧"
    except (OSError, ValueError, Image.DecompressionBombError):
        record["error"] = "图像不可读"
    return record


def compare(key, current, baseline, output):
    folder, data, index = current
    if key in index:
        row = read_frame(folder, data, index[key], output)
    else:
        row = dict(id=key, group=baseline[2][key].get("group", ""), error="本轮缺机位",
                   url="", file="", subjects=[], issues=[], exposure={}, title="")
    row["pair"] = ""
    if baseline:
        base, previous, entries = baseline
        if key not in entries:
            row["pair"] = "新增机位"
        else:
            old = read_frame(base, previous, entries[key], output)
            row["before"] = old
            if row["error"] or old["error"]:
                row["pair"] = old["error"] and "基准" + old["error"] or "本轮不完整"
            elif (row["width"], row["height"]) != (old["width"], old["height"]) or any(
                    entries[key].get(k) != index[key].get(k) for k in ("group", "actor_rect", "level", "hour", "focus")):
                row["pair"] = "机位条件变化"
            else:
                row["pair"] = "同机位"
                row["delta"] = round(row["exposure"]["mean"] - old["exposure"]["mean"], 1)
                before = {s["id"]: s for s in old["subjects"]}
                for obj in row["subjects"]:
                    prev = before.get(obj["id"], {})
                    if prev.get("rect") == obj["rect"]:
                        obj["delta"] = {k: round(obj[k] - prev[k], 1)
                                        for k in ("light", "warmth", "contrast", "ground") if k in obj and k in prev}
    return row


def cell(value):
    # A scene identifier may otherwise become a spreadsheet formula.
    if isinstance(value, str) and value.lstrip().startswith(("=", "+", "-", "@")):
        return "'" + value
    return value


def write_csv(path, header, rows):
    with path.open("x", encoding="utf-8-sig", newline="") as file:
        writer = csv.writer(file)
        writer.writerow(header)
        for row in rows:
            writer.writerow(map(cell, row))


def report_files(output, summary, rows):
    payload = {"summary": summary, "frames": rows}
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":"), allow_nan=False)
    with (output / "audit.json").open("x", encoding="utf-8") as file:
        file.write(raw)
    write_csv(output / "audit.csv",
              ["机位", "类别", "原图", "错误", "比较", "平均明度", "明度差", "P05", "P50", "P95", "暗部%", "高光%", "候选"],
              ([r["id"], r["group"], r["file"], r["error"], r["pair"], r["exposure"].get("mean"),
                r.get("delta"), *(r["exposure"].get(k) for k in ("p5", "p50", "p95", "dark", "bright")),
                "、".join(r["issues"])] for r in rows))
    fields = ("light", "warmth", "contrast", "ground")
    write_csv(output / "subjects.csv",
              ["机位", "对象", "类型", "坐标", "局部明暗", "冷暖", "轮廓", "脚下", "明暗变化", "冷暖变化",
               "轮廓变化", "脚下变化", "候选"],
              ([r["id"], o["id"], o["role"], str(o["rect"]), *(o.get(k) for k in fields),
                *(o.get("delta", {}).get(k) for k in fields), "、".join(o["flags"])]
               for r in rows for o in r["subjects"]))
    page = Path(__file__).with_suffix(".html").read_text(encoding="utf-8")
    with (output / "index.html").open("x", encoding="utf-8") as file:
        file.write(page.replace("/*AUDIT_DATA*/", raw.replace("<", r"\u003c")))


def review(folder, baseline=None):
    current = (folder, *manifest(folder))
    prior = (baseline, *manifest(baseline)) if baseline else None
    keys = list(current[2])
    if prior and prior[1].get("mode")==current[1].get("mode"):
        keys.extend(key for key in prior[2] if key not in current[2])
    output = new_dir(folder, "report")
    print(f"检查 {len(keys)} 个机位，输出 {output}", flush=True)
    # Decode only a few PNGs concurrently. No copied thumbnails or embedded images.
    with ThreadPoolExecutor(max_workers=4) as workers:
        rows = list(workers.map(lambda key: compare(key, current, prior, output), keys))
    summary = {
        "run": folder.name, "baseline": baseline.name if baseline else "",
        "stamp": datetime.now().isoformat(timespec="seconds"),
        "mode": current[1].get("mode", ""), "failed": current[1].get("failed", 0) + (prior[1].get("failed", 0) if prior else 0),
        "count": len(rows), "images": sum(bool(r["url"]) for r in rows),
        "errors": sum(bool(r["error"]) for r in rows),
        "flagged": sum(bool(r["issues"]) for r in rows),
        "matched": sum(r["pair"] == "同机位" for r in rows),
        "flags": dict(Counter(f for r in rows for f in r["issues"])),
    }
    report_files(output, summary, rows)
    print(f'原图 {summary["images"]}，错误 {summary["errors"]}，候选 {summary["flagged"]}，同机位 {summary["matched"]}')
    print(output / "index.html")
    return summary


def main():
    parser = argparse.ArgumentParser(description="雾港场景截图与离线光影复查")
    verbs = parser.add_subparsers(dest="action", required=True)
    grab = verbs.add_parser("capture", help="用隔离的 Godot 实机截图")
    modes = grab.add_mutually_exclusive_group()
    modes.add_argument("--quick", action="store_const", dest="mode", const="quick", help="抽取 16 个机位")
    modes.add_argument("--full", action="store_const", dest="mode", const="full", help="遍历所有长街区段")
    modes.add_argument("--vertical", action="store_const", dest="mode", const="vertical", help="检查双层街面与跳落的中途画面")
    grab.set_defaults(mode="default")
    grab.add_argument("--compact", action="store_true", help="直接保存同尺寸 JPEG 快照，供全量筛查时节省空间")
    grab.add_argument("--reel", action="store_true", help="配合 --vertical 用 ffmpeg 输出七种交通方式的无声实机短片")
    grab.add_argument("--out", type=Path, help="新目录，默认在 build/scene-audit 下按时间命名")
    grab.add_argument("--capture-only", action="store_true", help="只拍摄，稍后再生成报告")
    view = verbs.add_parser("review", help="根据已有截图清单生成新的离线报告")
    view.add_argument("folder", type=Path)
    for command in (grab, view):
        command.add_argument("--baseline", type=Path, help="上一轮截图目录，按机位编号对照")
    args = parser.parse_args()
    baseline = args.baseline.resolve() if args.baseline else None
    if args.action == "capture":
        if baseline:
            manifest(baseline)
        folder = capture(args.out.resolve() if args.out else None, args.mode, args.compact, args.reel)
        if args.capture_only:
            return 0
    else:
        folder = args.folder.resolve()
    summary = review(folder, baseline)
    return int(bool(summary["failed"] or summary["errors"]))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        sys.exit(f"复查未完成。{exc}")
