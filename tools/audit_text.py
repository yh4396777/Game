"""Validate source and translated text across UTF-8 CSV batches, without editing them."""
import argparse
import csv
import re
from collections import defaultdict
from pathlib import Path
from string import Formatter

FIELDS = ("key", "locale", "text", "context", "source_rev")
KEY = re.compile(r"[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+")


def variables(text):
    found = []
    for _, name, spec, conversion in Formatter().parse(text):
        if name is not None:
            if not name.isidentifier() or conversion or spec:
                raise ValueError("请使用简单命名变量")
            found.append(name)
    return tuple(sorted(found))


def audit(paths, source="zh_CN", required=(), limit=30):
    issues, index = [], defaultdict(dict)
    rows = errors = 0

    def issue(where, message):
        nonlocal errors
        errors += 1
        if len(issues) < limit:
            issues.append(f"{where} {message}")

    csv.field_size_limit(4 * 1024 * 1024)
    for path in paths:
        with Path(path).open(encoding="utf-8-sig", newline="") as stream:
            records = csv.DictReader(stream, strict=True)
            if sorted(records.fieldnames or []) != sorted(FIELDS):
                raise ValueError(f"{path} 需要列 {','.join(FIELDS)}")
            start = rows
            for row in records:
                rows += 1
                where = f"{path}:{records.line_num}"
                if None in row or not all((v or "").strip() for v in row.values()):
                    issue(where, "字段缺失、为空或多余")
                    continue
                key, lang, text, _, rev = (row[k] for k in FIELDS)
                where += f" {key}/{lang}"
                if not KEY.fullmatch(key) or lang != lang.strip():
                    issue(where, "键或语言标识不规范")
                    continue
                if not re.fullmatch("[1-9][0-9]*", rev):
                    issue(where, "源修订应为正整数")
                    continue
                if lang in index.get(key, {}):
                    issue(where, "重复，首次在 " + index[key][lang][0])
                    continue
                try:
                    args = variables(text)
                except ValueError as exc:
                    issue(where, f"变量语法错误 {exc}")
                    continue
                index[key][lang] = where, rev, args
            if rows == start:
                issue(path, "没有文本记录")

    for key, entries in index.items():
        if source not in entries:
            issue(next(iter(entries.values()))[0], f"无源文 {source}")
            continue
        location, revision, params = entries[source]
        for missing in sorted(set(required) - entries.keys()):
            issue(location, "缺少译文 " + missing)
        for where, rev, args in entries.values():
            if revision != rev:
                issue(where, f"修订 {rev} 与源修订 {revision} 不符")
            if params != args:
                issue(where, f"变量应为 {params}，实际 {args}")
    return rows, len(index), errors, issues


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, nargs="+")
    parser.add_argument("--source", default="zh_CN")
    parser.add_argument("--require", nargs="+", default=[])
    parser.add_argument("--limit", type=int, default=30)
    args = parser.parse_args()
    try:
        count, keys, problems, details = audit(args.files, args.source, args.require, args.limit)
    except (OSError, ValueError, csv.Error) as exc:
        parser.error(str(exc))
    for error in details:
        print(error)
    print(f"扫描 {count} 行，索引 {keys} 个键，发现 {problems} 个问题")
    raise SystemExit(int(bool(problems)))
