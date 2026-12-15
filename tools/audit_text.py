"""Check a batch of source text CSV files without writing to them."""
import argparse
import csv
import re
from pathlib import Path
from string import Formatter

FIELDS = ("key", "text", "context")
KEY = re.compile(r"[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+")


def audit(paths, limit=30):
    seen, examples = {}, []
    rows = errors = 0

    def issue(where, message):
        nonlocal errors
        errors += 1
        if len(examples) < limit:
            examples.append(f"{where} {message}")

    csv.field_size_limit(4 * 1024 * 1024)
    for path in paths:
        with Path(path).open(encoding="utf-8-sig", newline="") as stream:
            records = csv.DictReader(stream, strict=True)
            if sorted(records.fieldnames or []) != sorted(FIELDS):
                raise ValueError(f"{path} 需要列 {','.join(FIELDS)}")
            start = rows
            for record in records:
                rows += 1
                location = f"{path}:{records.line_num}"
                if None in record or not all((v or "").strip() for v in record.values()):
                    issue(location, "字段缺失、为空或多余")
                    continue
                key = record["key"]
                if not KEY.fullmatch(key):
                    issue(location, "键不规范 " + key)
                    continue
                if key in seen:
                    issue(location, f"{key} 重复，首次在 {seen[key]}")
                else:
                    seen[key] = location
                try:
                    for _, name, spec, conv in Formatter().parse(record["text"]):
                        if name is not None and (not name.isidentifier() or conv or spec):
                            raise ValueError("请使用简单命名变量")
                except ValueError as exc:
                    issue(location, f"{key} 变量语法错误 {exc}")
            if rows == start:
                issue(path, "没有文本记录")
    return rows, len(seen), errors, examples


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, nargs="+")
    parser.add_argument("--limit", type=int, default=30)
    args = parser.parse_args()
    try:
        count, keys, problems, details = audit(args.files, args.limit)
    except (OSError, ValueError, csv.Error) as exc:
        parser.error(str(exc))
    for error in details:
        print(error)
    print(f"扫描 {count} 行，索引 {keys} 个键，发现 {problems} 个问题")
    raise SystemExit(int(bool(problems)))
