"""Cache public footage or inspect a local original. Decoding always uses a stable file."""
from __future__ import annotations

import argparse
import contextlib
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit, urlunsplit

CACHE = Path(__file__).resolve().parents[1] / "build" / "references"
PARTIAL = (".part", ".download", ".tmp", ".ytdl", ".crdownload", ".aria2", ".partial")
PLAYLIST = (".m3u", ".m3u8", ".mpd", ".ffconcat", ".pls")


def unfinished(path: Path) -> bool:
    name = path.name.lower()
    return name.endswith(PARTIAL) or ".part-frag" in name or ".temp." in name


def run(*args: str) -> str:
    result = subprocess.run(args, check=True, stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, encoding="utf-8", errors="replace")
    return result.stdout.strip()


def clock(text: str) -> float:
    fields = text.split(":")
    if len(fields) > 3 or any(not x for x in fields):
        raise ValueError(f"时间码无效 {text}")
    value = 0.0
    for i, field in enumerate(fields):
        part = float(field)
        if not math.isfinite(part) or part < 0 or (i and part >= 60):
            raise ValueError(f"时间码无效 {text}")
        value = value * 60 + part
    return value


def stamp(path: Path) -> tuple[int, int]:
    stat = path.stat()
    return stat.st_size, stat.st_mtime_ns


def stable(path: Path, samples: int = 3) -> tuple[int, int]:
    if not path.is_file() or unfinished(path) or path.name.lower().endswith(PLAYLIST):
        raise ValueError("需要完成下载的本地文件，不能把分片当成原片。")
    value = stamp(path)
    if value[0] == 0:
        raise ValueError("录像为空。")
    for _ in range(samples - 1):
        time.sleep(1)
        if stamp(path) != value:
            raise ValueError("录像仍在写入，待下载完成后再试。")
    return value


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def local_file(path: Path) -> list[str]:
    return ["-protocol_whitelist", "file,pipe", "-i", str(path)]


def verify(path: Path) -> dict:
    # 网络流和本地分片清单都不能作为分析源。先等写入停止，再读头和完整解码。
    before = stable(path)
    meta = json.loads(run("ffprobe", "-v", "error", "-of", "json",
                          "-show_entries", "format=duration,format_name:stream=index,codec_type,codec_name,width,height,avg_frame_rate,sample_rate,channels",
                          *local_file(path)))
    streams = meta.get("streams", [])
    duration = float(meta.get("format", {}).get("duration", 0))
    if not math.isfinite(duration) or duration <= 0 or not any(
            s.get("codec_type") == "video" and s.get("width", 0) > 0 and s.get("height", 0) > 0 for s in streams):
        raise ValueError("录像没有可用的画面或时长。")
    if any(x in meta["format"]["format_name"] for x in ("hls", "concat", "dash")):
        raise ValueError("需先把媒体完整下载为单个文件。")
    status = run("ffmpeg", "-nostdin", "-v", "error", "-xerror", *local_file(path),
                 "-map", "0:v:0", "-map", "0:a?", "-sn", "-dn", "-progress", "pipe:1", "-nostats", "-f", "null", "-")
    progress = dict(pair.split("=", 1) for pair in status.splitlines() if "=" in pair)
    seconds = int(progress.get("out_time_us", 0)) / 1_000_000
    if (progress.get("progress") != "end" or int(progress.get("frame", 0)) < 1
            or seconds + max(0.75, duration * .002) < duration):
        raise ValueError("可解码的长度短于片长，请检查网络分片或文件完整性。")
    sha = digest(path)
    if before != stamp(path):
        raise ValueError("校验期间文件发生变化。")
    return dict(sha256=sha, bytes=before[0], duration=duration, streams=streams,
                frames=int(progress["frame"]), decoded_seconds=seconds)


@contextlib.contextmanager
def exclusive(folder: Path):
    # 文件留在缓存中，进程退出后由操作系统释放锁。多个代理可同时看不同录像。
    with (folder / "download.lock").open("a+b") as lock:
        lock.seek(0)
        if os.name == "nt":
            import msvcrt
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield


def download(url: str, folder: Path, direct: bool) -> Path:
    incoming = folder / "incoming"
    incoming.mkdir(exist_ok=True)
    if direct:
        target = incoming / "source.video"
        if not target.exists():
            part = incoming / "source.video.part"
            run("curl.exe" if os.name == "nt" else "curl", "--fail", "--location",
                "--proto", "=https", "--connect-timeout", "20", "--retry", "3",
                "--retry-delay", "2", "--silent", "--show-error", "--continue-at", "-",
                "--output", str(part), "--", url)
            part.rename(target)
    else:
        name = run("yt-dlp", "--ignore-config", "--no-plugin-dirs", "--no-playlist",
                   "--no-cache-dir", "--no-overwrites", "--continue", "--retries", "3",
                   "--fragment-retries", "4", "--abort-on-unavailable-fragments",
                   "--format", "bestvideo[height<=1440][acodec=none]",
                   "--output", str(incoming / "source.%(ext)s"),
                   "--print", "after_move:filepath", "--", url)
        files = name.splitlines()
        if len(files) != 1:
            raise ValueError("没有取得唯一的成片。")
        target = Path(files[0]).resolve(strict=True)
    if target.resolve(strict=True).parent != incoming or any(unfinished(p) for p in incoming.iterdir()):
        raise ValueError("下载尚未完整合并，保留分片供续传。")
    return target


def save(path: Path, record: dict):
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def extract(path: Path, folder: Path, meta: dict, marks: list[float]) -> None:
    if not marks:
        return
    if max(marks) >= meta["duration"]:
        raise ValueError("取帧时间超出录像。")
    out = folder / ("frames-" + meta["sha256"][:12])
    out.mkdir(exist_ok=True)
    manifest = out / "frames.json"
    old = []
    if manifest.is_file():
        saved = json.loads(manifest.read_text(encoding="utf-8"))
        if saved.get("file_sha256") != meta["sha256"]:
            raise ValueError("已有帧属于另一份原件，保留原目录。")
        old = [t for t in saved["seconds"] if (out / f"{round(t*1000):010d}.png").is_file()]
    seconds = sorted(set(old + marks))
    if len({round(t*1000) for t in seconds}) != len(seconds):
        raise ValueError("两处时间码落在同一毫秒，请合并或拉开间隔。")
    before = stamp(path)
    # 临时目录由本次操作独占。ffmpeg 到末尾时可能正常退出却没有输出任何帧。
    with tempfile.TemporaryDirectory(dir=out, prefix="pending-") as staging:
        prepared = []
        for t in marks:
            temp = Path(staging) / f"{round(t*1000):010d}.png"
            run("ffmpeg", "-v", "error", "-xerror", "-nostdin", "-n", "-ss", str(t),
                *local_file(path), "-map", "0:v:0", "-frames:v", "1", "-an", str(temp))
            if before != stamp(path) or not temp.is_file() or not temp.stat().st_size:
                raise ValueError("提取帧无效或原件被修改。")
            prepared.append(temp)
        if digest(path) != meta["sha256"] or before != stamp(path):
            raise ValueError("提取期间原件发生变化，未发布这批画面。")
        for temp in prepared:
            temp.replace(out / temp.name)
        save(manifest, {"file_sha256": meta["sha256"], "seconds": seconds})


def inspect(args) -> Path:
    url = urlsplit(args.source)
    online = url.scheme.lower() == "https"
    if online:
        if not url.hostname or url.username or url.password:
            raise ValueError("只接受公开的 HTTPS 网址。")
        identity = urlunsplit((url.scheme, url.netloc, url.path, "", ""))
        key = args.source
    else:
        if args.direct or "://" in args.source:
            raise ValueError("请使用本地原件或公开的 HTTPS 地址。")
        path = Path(args.source).resolve(strict=True)
        identity = path.name
        key = str(path)
    folder = args.cache.resolve() / hashlib.sha256(key.encode()).hexdigest()[:20]
    folder.mkdir(parents=True, exist_ok=True)
    with exclusive(folder):
        receipt = folder / "verified.json"
        if online and receipt.is_file():
            old = json.loads(receipt.read_text(encoding="utf-8"))
            path = folder / Path(old["file"]).name
            stable(path)
            if digest(path) != old["sha256"]:
                raise ValueError("缓存与校验记录不符。保留原件，请使用另一缓存目录重取。")
        elif online:
            path = download(args.source, folder, args.direct)
        meta = verify(path)
        if online and path.parent != folder:
            final = folder / ("source" + path.suffix)
            if final.exists():
                if digest(final) != meta["sha256"]:
                    raise ValueError("已经有另一份原件，未覆盖。")
            else:
                path.rename(final)
            path = final
        meta.update(source=identity, file=path.name, local_original=not online)
        save(receipt, meta)
        extract(path, folder, meta, sorted(set(clock(t) for t in args.at or [])))
    print(f"{receipt}  {meta['duration']:.2f}s  {meta['frames']} 帧  {meta['sha256']}")
    return receipt


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source", help="本地视频或公开 HTTPS 网页")
    cli.add_argument("--direct", action="store_true", help="公开的视频文件直链")
    cli.add_argument("--cache", type=Path, default=CACHE)
    cli.add_argument("--at", nargs="+", metavar="TIME", help="秒、分:秒或时:分:秒")
    try:
        inspect(cli.parse_args())
    except subprocess.CalledProcessError as exc:
        sys.exit(f"{Path(exc.cmd[0]).name} 未完成，返回码 {exc.returncode}。未进行后续分析。")
    except (OSError, ValueError) as exc:
        sys.exit(str(exc))
