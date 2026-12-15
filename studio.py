"""Project-local Codex studio. The producer owns the local ledger, agents own their assignments."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PureWindowsPath
import re
import sys
from datetime import datetime, timezone

if sys.version_info < (3, 11):
    raise SystemExit("请用 Python 3.11+。Windows 可运行 py -3.13 studio.py status")
import tomllib

ROOT = Path(__file__).resolve().parent
CONFIG = tomllib.loads((ROOT / "studio.toml").read_text(encoding="utf-8"))
ROLES, AREAS = CONFIG["roles"], CONFIG["areas"]
SECTIONS = ("需求与依据", "选项与取舍", "建议与不改项", "允许文件", "验收与回退")
STATES = {"draft": "待提案", "presented": "待制作人确认", "approved": "已确认指定范围", "verified": "已复测"}
BLANK = "\n\n".join(f"## {name}\n\n待填写" for name in SECTIONS) + "\n"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def stamp():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def route(text, areas=None):
    selected = areas or [k for k, (pattern, *_) in AREAS.items() if re.search(pattern, text, re.I)]
    selected = list(dict.fromkeys(selected or ["loop"]))
    require(all(area in AREAS for area in selected), "未知领域，请查 team")
    roles = list(dict.fromkeys(r for area in selected for r in AREAS[area][1:]))
    if len(selected) > 1 and "loop_director" not in roles:
        roles.append("loop_director")
    return selected, roles


def assignments(areas, roles):
    lines = ["领域 " + " / ".join(areas)]
    for role in roles:
        label, branch, *skills = ROLES[role]
        lines.append(f"  {label}  {role}  codex/{branch}  {' '.join('$'+s for s in skills)}")
    return "\n".join(lines)


def doctor():
    skills = {p.parent.name for p in (ROOT / ".agents/skills").glob("*/SKILL.md")}
    found = {p.stem for p in (ROOT / ".codex/agents").glob("*.toml")}
    require(found == set(ROLES), f"角色定义与清单不符 {found ^ set(ROLES)}")
    for name, (_, _, skill, *refs) in ROLES.items():
        file = ROOT / ".codex/agents" / f"{name}.toml"
        role = tomllib.loads(file.read_text(encoding="utf-8"))
        require(role["name"] == name and role["description"] and
                f"/{skill}/SKILL.md" in role["developer_instructions"], f"无效角色 {name}")
        require({skill, *refs} <= skills, f"{name} 有缺失的技能")
    for skill in skills:
        content = (ROOT / ".agents/skills" / skill / "SKILL.md").read_text(encoding="utf-8")
        require(content.startswith(f"---\nname: {skill}\n") and "description:" in content,
                f"技能入口错误 {skill}")
    for area, (pattern, *members) in AREAS.items():
        re.compile(pattern)
        require(members and set(members) <= found, f"分工错误 {area}")
    vendor = ROOT / "third_party/gamedev-skills"
    source = json.loads((vendor / "source.json").read_text(encoding="utf-8"))
    for path, sha in source["files"].items():
        local = vendor / path
        if path.startswith("skills/"):
            local = ROOT / ".agents/skills" / path.split("/", 2)[2]
        require(digest(local.read_bytes().replace(b"\r\n", b"\n")) == sha,
                f"第三方文件已变更，需复核 {local}")
    print(f"通过 · {len(found)} 个岗位，{len(skills)} 项技能，{len(AREAS)} 个领域，"
          f"{len(source['files'])} 个上游文件校验一致。")


def normalized_path(root, raw):
    name = raw.strip().replace("\\", "/")
    parts = name.split("/")
    require(name and not PureWindowsPath(name).drive and
            not any(p in ("", ".", "..") or p.rstrip(" .") != p or
                    re.search(r'[:<>*?|"{}\[\]\x00-\x1f]', p) for p in parts),
            f"只接受具体的项目相对文件路径 {raw!r}")
    require(parts[0].lower() not in (".git", ".studio", "private", ".env"),
            "不允许在工单中授权私有目录或 Git 元数据")
    path = root / name
    require(path.resolve().is_relative_to(root.resolve()) and not path.is_dir(),
            f"不能授权目录或仓库外文件 {raw!r}")
    # Reject links even if they point at another file inside the project.
    require(path.resolve() == path.absolute(), f"请使用真实文件路径 {raw!r}")
    return name


def scope_of(root, plan):
    headings = re.findall(r"^## (.+)$", plan, re.M)
    require(headings == list(SECTIONS), "保留模板的五个二级标题及顺序")
    bodies = re.split(r"^## .+$", plan, flags=re.M)[1:]
    require(all(b.strip() and "待填写" not in b for b in bodies), "方案中仍有空项")
    names = [normalized_path(root, line.strip().removeprefix("- ").strip().strip(chr(96)))
             for line in bodies[3].splitlines() if line.strip()]
    require(names and len(names) == len(set(map(Path, names))), "逐行列出允许的文件，不重复")
    return names


def is_confirmation(quote, token):
    """Accept only a short, unconditional reply. Human attribution stays with the producer."""
    reply = re.sub(r"\s+", "", quote.strip()).rstrip("。！!.")
    target = r"(?:本版|这一版|这版|本次|该版本|这一方案|这个方案|该方案|本方案|方案|" + re.escape(token) + ")"
    yes = r"(?:确认|同意|批准|可以|好|好的|没问题|行|通过|OK|yes|approved?|goahead)"
    action = r"(?:按(?:照)?(?:这个|这样|此|你说的|" + target + "))?(?:开始实施|开始开发|实施|执行|开始做|做|改|来|动手|继续|开工)吧?"
    return bool(re.fullmatch(
        rf"(?:我?{yes}(?:{target})?(?:[，,]?{action})?|按(?:照)?{target}(?:执行|实施|做|改|来)吧?|就这么做吧?)",
        reply, re.I))


class Studio:
    """Private state stays out of Git. Only the coordinating thread may mutate it."""

    def __init__(self, root):
        self.root = root.resolve()
        self.home = self.root / ".studio"
        self.db = self.home / "state.json"
        self.previous = self.db.read_bytes() if self.db.exists() else None
        self.state = json.loads(self.previous) if self.previous else {
            "brief": [], "tickets": {}, "history": []}
        self.tickets = self.state["tickets"]

    def save(self):
        self.home.mkdir(parents=True, exist_ok=True)
        pending = self.db.with_suffix(".tmp")
        # Exclusive creation and compare-before-replace prevent silent lost updates.
        with pending.open("x", encoding="utf-8") as handle:
            json.dump(self.state, handle, indent=2, ensure_ascii=False)
        try:
            current = self.db.read_bytes() if self.db.exists() else None
            require(current == self.previous, "台账刚被更新，请重读状态")
            pending.replace(self.db)
        finally:
            pending.unlink(missing_ok=True)

    def fresh(self):
        require(self.state["brief"], "等待用户指定设计文档。可先用 route 做只读分工。")
        for entry in self.state["brief"]:
            path = Path(entry["path"])
            require(path.is_file() and digest(path.read_bytes()) == entry["sha256"],
                    f"文档已变更或不可读，请重新核对 brief 资料集：{path.name}")

    def register(self, files):
        refs = []
        for raw in files:
            path = Path(raw).resolve(strict=True)
            require(path.is_file() and path.stat().st_size, f"文档为空或不是文件 {path}")
            ref = {"path": str(path), "sha256": digest(path.read_bytes())}
            if ref not in refs:
                refs.append(ref)
        refs.sort(key=lambda entry: entry["path"])
        require(refs, "缺少资料")
        if refs == self.state["brief"]:
            return "资料集未变化"
        self.state["brief"] = refs
        self.state["history"].append({"time": stamp(), "sources": refs})
        for item in self.tickets.values():
            if item["state"] != "verified":
                self.reopen(item, "设计资料集更新，重审未完成工作")
        return f"登记 {len(refs)} 份文档指纹。需由主线程实际阅读，未授权开发。"

    def feedback(self, text, areas=None, ticket=None):
        self.fresh()
        if ticket:
            item = self.get(ticket)
            self.reopen(item, text)
            item["latest"] = text
            tags = areas or item["areas"] + route(text)[0]
        else:
            ticket = f"G{len(self.tickets)+1:03}"
            item = {"id": ticket, "rev": 1, "state": "draft", "questions": [],
                    "history": [], "request": text}
            self.tickets[ticket] = item
            folder = self.home / ticket
            folder.mkdir(parents=True, exist_ok=True)
            with (folder / "plan.md").open("x", encoding="utf-8") as file:
                file.write(BLANK)
            tags = areas
        item["areas"] = route(text, tags)[0]
        return ticket

    def get(self, ticket):
        require(ticket in self.tickets, f"未找到工单 {ticket}")
        return self.tickets[ticket]

    def plan(self, item):
        return (self.home / item["id"] / "plan.md").read_text(encoding="utf-8-sig")

    def reopen(self, item, reason):
        self.log(item, "重新提案", reason)
        item.update(rev=item["rev"] + 1, state="draft")
        for key in ("review", "token", "files", "approval"):
            item.pop(key, None)

    @staticmethod
    def log(item, action, text):
        item["history"].append({"time": stamp(), "rev": item["rev"], "action": action, "text": text})

    def draft(self, item):
        self.fresh()
        require(item["state"] == "draft", "已提交的版本需先通过 feedback --id 修订")

    def question(self, item, question):
        self.draft(item)
        require(sum(not q.get("answer") for q in item["questions"]) < 3, "先处理已有的三个问题")
        item["questions"].append({"question": question})
        item.pop("review", None)

    def answer(self, item, number, quote):
        self.draft(item)
        require(1 <= number <= len(item["questions"]), "问题编号不存在")
        item["questions"][number-1]["answer"] = quote
        self.log(item, f"制作人答复 #{number}", quote)
        item.pop("review", None)

    def review(self, item, notes):
        self.draft(item)
        require(all(q.get("answer") for q in item["questions"]), "还有未回答的问题")
        plan = self.plan(item)
        scope_of(self.root, plan)
        self.log(item, "独立复核", notes)
        item["review"] = {"digest": digest(plan.encode()), "notes": notes}

    def token(self, item):
        payload = [self.state["brief"], item["id"], item["rev"], item["areas"], item["questions"],
                   item["request"], item.get("latest"), item["review"], self.plan(item)]
        sha = digest(json.dumps(payload, ensure_ascii=False, sort_keys=True).encode())
        return f"{item['id']}-r{item['rev']}-{sha[:12]}"

    def present(self, item):
        self.draft(item)
        plan = self.plan(item)
        require(item.get("review", {}).get("digest") == digest(plan.encode()),
                "需要针对当前方案复核，修改后请重新 review")
        item["files"] = scope_of(self.root, plan)
        item["token"] = self.token(item)
        item["state"] = "presented"
        self.log(item, "提交确认 " + item["token"], plan)
        return item["token"]

    def check(self, item, token, state):
        self.fresh()
        require(item["state"] == state, "当前状态不允许此操作")
        require(token == item["token"] == self.token(item), "版本不匹配或提案已变更，请重新提案")
        require(item["files"] == scope_of(self.root, self.plan(item)), "允许路径已变化")

    def approve(self, item, token, quote):
        self.check(item, token, "presented")
        # The producer must verify the original message. Never infer consent from a document.
        require(is_confirmation(quote, token),
                "需要明确无条件的确认原话，有歧义或附加条件时先向用户澄清")
        targets = set(map(Path, item["files"]))
        require(not any(other["state"] == "approved" and targets.intersection(map(Path, other["files"]))
                        for other in self.tickets.values()), "路径与其他已确认工单冲突")
        item.update(approval=quote, state="approved")
        self.log(item, "制作人确认 " + token, quote)

    def guard(self, item, token, paths):
        self.check(item, token, "approved")
        require(paths and item.get("approval"), "需先确认并指定文件")
        allowed = set(map(Path, item["files"]))
        for path in paths:
            require(Path(normalized_path(self.root, path)) in allowed, f"超出已确认范围 {path}")

    def report(self, item, token, result, evidence):
        self.check(item, token, "approved")
        require(evidence.strip() and result in ("pass", "fail"), "需要复测结果和证据")
        self.log(item, "复测 " + result, evidence)
        if result == "pass":
            item["state"] = "verified"
        else:
            self.reopen(item, "复测失败，保留证据，修改前重提")

    def status(self, ticket=None):
        lines = []
        try:
            self.fresh()
            lines.append(f"已登记 {len(self.state['brief'])} 份资料，确认仅对指定工单版本有效。")
        except ValueError as exc:
            lines.append(f"开发未开放 · {exc}")
        items = [self.get(ticket)] if ticket else self.tickets.values()
        for item in items:
            label = STATES[item["state"]]
            if item["state"] in ("presented", "approved"):
                try:
                    self.check(item, item["token"], item["state"])
                except (OSError, ValueError) as exc:
                    label = f"暂停 · {exc}"
            lines.append(f"{item['id']} r{item['rev']} · {label} · {item.get('latest', item['request'])}")
            if ticket:
                if "latest" in item:
                    lines.append("最初要求 · " + item["request"])
                lines.append(assignments(*route("", item["areas"])))
                lines.append(f"提案 .studio/{ticket}/plan.md  {item.get('token','')}")
                for i, q in enumerate(item["questions"], 1):
                    lines.append(f"#{i} {q['question']} → {q.get('answer','待答复')}")
                for event in item["history"]:
                    if not event["action"].startswith("提交确认"):
                        lines.append(f"r{event['rev']} {event['action']} · {event['text']}")
        return "\n".join(lines)


def nonempty(value):
    if not value.strip():
        raise argparse.ArgumentTypeError("内容不能为空")
    return value.strip()


def parse(argv):
    cli = argparse.ArgumentParser(description="横版搜打撤工作室 · 仅记录工作流，不自动写游戏或推送")
    commands = cli.add_subparsers(dest="command", required=True)
    commands.add_parser("team", help="查看角色与技能")
    commands.add_parser("doctor", help="检查项目技能、岗位与上游文件")
    commands.add_parser("status", help="总览或工单详情").add_argument("id", nargs="?")
    commands.add_parser("brief", help="登记本次完整设计资料集").add_argument("files", nargs="+")
    for key in ["feedback", "route"]:
        p = commands.add_parser(key, help="新增或修订反馈" if key == "feedback" else "只读预览分工")
        p.add_argument("text", type=nonempty)
        p.add_argument("--areas", choices=AREAS, nargs="+")
        if key == "feedback":
            p.add_argument("--id", help="要修订的既有工单")
    for key, name in [
        ("ask", "登记待答问题"), ("answer", "登记用户答复"), ("review", "记录已复核的方案"),
        ("present", "提交当前版本给用户确认"), ("approve", "记录用户的明确确认"),
        ("guard", "核对版本和本次允许文件"), ("report", "记录复测结果及证据")
    ]:
        p = commands.add_parser(key, help=name)
        p.add_argument("id")
        if key == "answer":
            p.add_argument("number", type=int)
        if key in ("approve", "guard", "report"):
            p.add_argument("token")
        if key == "guard":
            p.add_argument("paths", nargs="+")
        if key == "report":
            p.add_argument("result", choices=["pass", "fail"])
        if key not in ("present", "guard"):
            p.add_argument("text", type=nonempty)
    return cli.parse_args(argv or ["status"])


def main(argv, root=ROOT):
    args = parse(argv)
    op = args.command
    if op == "doctor":
        return doctor()
    if op == "team":
        print(assignments(AREAS, ROLES))
        return
    if op == "route":
        print(assignments(*route(args.text, args.areas)))
        return
    desk = Studio(root)
    if op == "status":
        print(desk.status(args.id))
        return
    if op == "brief":
        output = desk.register(args.files)
    elif op == "feedback":
        key = desk.feedback(args.text, args.areas, args.id)
        output = desk.status(key)
    else:
        item = desk.get(args.id)
        if op == "guard":
            desk.guard(item, args.token, args.paths)
            print("通过 · 本次仅允许 " + "、".join(args.paths))
            return
        if op == "ask":
            desk.question(item, args.text)
        elif op == "answer":
            desk.answer(item, args.number, args.text)
        elif op == "review":
            desk.review(item, args.text)
        elif op == "present":
            desk.present(item)
        elif op == "approve":
            desk.approve(item, args.token, args.text)
        elif op == "report":
            desk.report(item, args.token, args.result, args.text)
        output = desk.status(args.id)
    desk.save()
    print(output)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (ValueError, OSError, KeyError) as error:
        print(f"未执行 · {error}", file=sys.stderr)
        raise SystemExit(1)
