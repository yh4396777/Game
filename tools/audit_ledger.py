"""Check an exported research ledger. No game rules or pricing assumptions."""
import argparse
import csv
from pathlib import Path

COLUMNS = "period kind account unit opening inflow outflow closing reserved".split()


def audit(path):
    last = {}
    rows = 0
    errors = []
    with Path(path).open(encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source, strict=True)
        if sorted(reader.fieldnames or []) != sorted(COLUMNS):
            raise ValueError("需要的列名为 " + ",".join(COLUMNS))
        for data in reader:
            rows += 1
            line = f"{path}:{reader.line_num}"
            if None in data or not all((x or "").strip() for x in data.values()):
                errors.append(f"{line} 缺列、空值或多余字段")
                continue
            kind, account, unit = (data[k].strip() for k in COLUMNS[1:4])
            if kind not in ("cash", "stock"):
                errors.append(f"{line} 未知账户类型 {kind}")
                continue
            try:
                period, start, income, expense, end, reserved = (
                    int(data[k]) for k in ["period", *COLUMNS[4:]]
                )
            except ValueError:
                errors.append(f"{line} 期间和数量必须为整数")
                continue
            if min(income, expense, reserved) < 0:
                errors.append(f"{line} 流入、流出、预留量不能为负")
            if kind == "stock" and (min(start, end) < 0 or reserved > end):
                errors.append(f"{line} 负库存或预留超过期末持有量")
            if kind == "cash" and reserved:
                errors.append(f"{line} 资金账户不能记库存预留")
            if start + income - expense != end:
                errors.append(f"{line} 期末应为 {start + income - expense}，实际 {end}")
            key = kind, account
            if key in last:
                prev, balance, old_unit = last[key]
                if period != prev + 1:
                    errors.append(f"{line} {account} 期间不连续或重复")
                if old_unit != unit or start != balance:
                    errors.append(f"{line} {account} 单位或期初结转错误")
            last[key] = period, end, unit
    if not rows:
        errors.append("没有账目")
    return rows, errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    try:
        count, issues = audit(parser.parse_args().file)
    except (OSError, ValueError, csv.Error) as exc:
        parser.error(str(exc))
    for issue in issues:
        print(issue)
    print(f"核对 {count} 条账目，发现 {len(issues)} 个问题")
    raise SystemExit(int(bool(issues)))
