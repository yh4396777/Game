"""Optional local integrity check for Fog Harbor reference material."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent


def doctor(root):
    def read(relative):
        path = root / relative
        if not path.resolve().is_relative_to(root.resolve()):
            raise ValueError(f"路径超出项目目录 · {relative}")
        return path.read_bytes().replace(b"\r\n", b"\n")

    index = read("docs/skills.md").decode("utf-8-sig")
    names = re.findall(r"\(\.\./fogharbor/skills/([a-z0-9-]+)/SKILL\.md\)", index)
    if len(names) != 21 or len(set(names)) != len(names):
        raise ValueError("技能索引有重复或缺失，请检查 docs/skills.md")
    for name in names:
        path = Path("fogharbor/skills") / name / "SKILL.md"
        data = read(path).decode("utf-8-sig")
        if not data.startswith(f"---\nname: {name}\ndescription: ") or "\n---\n" not in data[4:]:
            raise ValueError(f"技能入口异常 · {name}")
        data = re.sub(r"(?ms)^ {0,3}```.*?^ {0,3}```[^\n]*", "", data)
        data = re.sub(r"`[^`\n]*`", "", data)
        for target in re.findall(r"\]\(([^)\s]+)\)", data):
            if not target.startswith(("https:", "http:", "#", "mailto:")):
                read(path.parent / target.split("#")[0])

    vendor = Path("third_party/gamedev-skills")
    source = json.loads(read(vendor / "source.json"))
    if len(source["skills"]) != 12 or not set(source["skills"]).issubset(names) or len(source["files"]) != 28:
        raise ValueError("请复核上游资料清单")
    for path, expected in source["files"].items():
        local = (Path("fogharbor/skills") / path.split("/", 2)[2]
                 if path.startswith("skills/") else vendor / path)
        if hashlib.sha256(read(local)).hexdigest() != expected:
            raise ValueError(f"上游校验不符 · {local}")
    print(f"通过 · {len(names)} 项技能，{len(source['files'])} 个上游文件校验一致。")


def main(argv, root=ROOT):
    parser = argparse.ArgumentParser(description="雾港杂货铺 · 可选资料检查")
    parser.add_argument("command", nargs="?", default="status", choices=["status", "doctor"])
    if parser.parse_args(argv).command == "doctor":
        doctor(root)
    else:
        print("雾港杂货铺 · 单主 Agent 版 · 资料索引 docs/skills.md")
        print("可选检查 · python studio.py doctor")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (KeyError, OSError, ValueError) as error:
        sys.exit(f"检查失败 · {error}")
