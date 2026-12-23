"""生成雾港内容草稿，调用游戏校验器，整批追加到一个可回滚的 JSON 文件。"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

if __package__:
    from .play import GAME, ROOT, find_engine
else:
    from play import GAME, ROOT, find_engine

DATA = GAME / "data"
ADDITIONS = DATA / "additions.json"
TEMPLATES = ROOT / "templates"


def unique(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise ValueError(f"重复 JSON 键 {key}")
        obj[key] = value
    return obj


def load(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique)
        if not isinstance(data, dict):
            raise ValueError("顶层须为对象")
        return data
    except ValueError as exc:
        raise ValueError(f"{path} · {exc}") from exc


def encode(data):
    return json.dumps(data, indent=2, ensure_ascii=False, allow_nan=False) + "\n"


def combine(target, draft, label):
    fields = {"characters": list, "strings": dict, "stories": list}
    for field, rows in draft.items():
        if field not in fields or not isinstance(rows, fields[field]):
            raise ValueError(f"{label} · 字段或类型错误 {field}")
        if field == "strings":
            for key in rows:
                if key in target[field]:
                    raise ValueError(f"{label} · 重复文本键 {key}")
            target[field].update(rows)
        else:
            target[field].extend(rows)


def new(path, template, prefix, count):
    if not re.fullmatch("[a-z][a-z0-9_]*", prefix) or count < 1:
        raise ValueError("前缀用小写字母开头，只含小写字母、数字和下划线。数量须大于零。")
    if path.resolve().is_relative_to(GAME.resolve()):
        raise ValueError("草稿请放在 game 目录外，避免导出未审稿件。")
    source = encode(load(template))
    result = {"characters": [], "strings": {}, "stories": []}
    for i in range(1, count + 1):
        serial = f"{i:03d}"
        row = source.replace("{{id}}", f"{prefix}_{serial}").replace("{{n}}", serial)
        combine(result, json.loads(row, object_pairs_hook=unique), template)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8", newline="\n") as stream:
        stream.write(encode(result))
    print(f"已生成 {count} 组草稿 · {path}")


def verify(file):
    command = [find_engine(), "--headless", "--path", GAME, "--script",
               "res://tests/content_check.gd", "--", file.resolve()]
    run = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         timeout=90, encoding="utf-8", errors="replace")
    print(run.stdout.strip())
    if run.returncode or "ERROR:" in run.stdout or "CONTENT_OK" not in run.stdout.splitlines():
        raise ValueError("校验失败，未写入游戏。")


def process(paths, apply=False):
    baseline = ADDITIONS.read_bytes()
    for table in DATA.glob("*.json"):
        if table != ADDITIONS:
            load(table)
    batch = load(ADDITIONS)
    for path in paths:
        combine(batch, load(path), path)
    if not paths:
        verify(ADDITIONS)
        return
    # 临时文件与目标在同一卷，写盘中断不会截断上一版。
    with tempfile.TemporaryDirectory(dir=DATA, prefix=".draft-") as folder:
        candidate = Path(folder) / "candidate.tmp"
        candidate.write_text(encode(batch), encoding="utf-8", newline="\n")
        verify(candidate)
        if apply:
            if baseline != ADDITIONS.read_bytes():
                raise ValueError("校验期间扩展表已变化，请重新校验。")
            os.replace(candidate, ADDITIONS)
            print(f"已追加 {len(paths)} 份草稿 · {ADDITIONS}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    create = sub.add_parser("new", help="按模板生成草稿")
    create.add_argument("path", type=Path)
    create.add_argument("--prefix", required=True)
    create.add_argument("--count", type=int, default=1)
    create.add_argument("--template", type=Path, default=TEMPLATES / "field_note.json")
    sub.add_parser("check", help="只检查，可带多份草稿").add_argument("files", nargs="*", type=Path)
    sub.add_parser("add", help="全部校验成功才追加").add_argument("files", nargs="+", type=Path)
    args = parser.parse_args()
    if args.action == "new":
        new(args.path, args.template, args.prefix, args.count)
    else:
        process(args.files, args.action == "add")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, RuntimeError, OSError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
