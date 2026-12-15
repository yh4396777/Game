"""All work-order tests use isolated synthetic material. Nothing is recorded in the real project."""
import contextlib
import io
import os
from pathlib import Path
import tempfile
import unittest

import studio


class StudioTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = self.root / "spec.txt"
        self.source.write_text("synthetic-v1", encoding="utf8")

    def run_command(self, *args):
        with contextlib.redirect_stdout(io.StringIO()) as output:
            studio.main(args, self.root)
        return output.getvalue()

    def ticket(self):
        return studio.Studio(self.root).tickets["G001"]

    @property
    def plan(self):
        return self.root / ".studio/G001/plan.md"

    def draft(self, scope="- sample/a.txt\n- sample/b.txt"):
        self.run_command("brief", str(self.source))
        self.run_command("feedback", "测试用背包和库存")
        self.plan.write_text(studio.BLANK.replace("## 允许文件\n\n待填写", "## 允许文件\n\n" + scope)
                             .replace("待填写", "TEST"), encoding="utf8")

    def present(self):
        self.draft()
        self.run_command("review", "G001", "QA test")
        self.run_command("present", "G001")
        return self.ticket()["token"]

    def approved(self):
        token = self.present()
        self.run_command("approve", "G001", token, "确认本版")
        return token

    def test_before_documents(self):
        self.assertIn("等待用户", self.run_command("status"))
        self.assertIn("ui_artist", self.run_command("route", "看不清界面"))
        with self.assertRaises(ValueError):
            self.run_command("feedback", "未发资料")
        self.assertFalse((self.root / ".studio").exists())

    def test_route(self):
        areas, roles = studio.route("满包时拖拽和手柄焦点异常，影响撤离回店后订单收益")
        self.assertTrue({"pack", "ui", "raid", "money"} <= set(areas))
        self.assertEqual(len(roles), len(set(roles)))
        self.assertEqual(studio.route("库存", ["art"])[0], ["art"])
        self.assertIn("qa_lead", studio.route("改好再复测")[1])

    def test_confirmation_matches_whole_reply(self):
        for quote in ["好", "可以", "没问题", "我同意这个方案", "确认本版", "确认 T1", "按这个方案做吧"]:
            self.assertTrue(studio.is_confirmation(quote, "T1"), quote)
        for quote in ["我还没确认", "撤销批准", "确认后再动手", "确认并顺便加个音效",
                      "可以？", "批准 T2", "可以先别开工", "确认收到", "I don't approve"]:
            self.assertFalse(studio.is_confirmation(quote, "T1"), quote)

    def test_active_scopes_cannot_overlap(self):
        self.approved()
        self.run_command("feedback", "交叉任务")
        conflict = self.root / ".studio/G002/plan.md"
        contents = self.plan.read_text(encoding="utf8")
        if os.name == "nt":
            contents = contents.replace("sample/", "Sample/")
        conflict.write_text(contents, encoding="utf8")
        self.run_command("review", "G002", "qa")
        self.run_command("present", "G002")
        token = studio.Studio(self.root).tickets["G002"]["token"]
        with self.assertRaisesRegex(ValueError, "冲突"):
            self.run_command("approve", "G002", token, "确认本版")

    def test_questions_block_presentation(self):
        self.draft()
        self.run_command("ask", "G001", "问题")
        with self.assertRaises(ValueError):
            self.run_command("review", "G001", "premature")
        self.run_command("answer", "G001", "1", "答复")
        with self.assertRaises(ValueError):
            self.run_command("present", "G001")
        self.run_command("review", "G001", "reviewed")
        self.plan.write_text(self.plan.read_text(encoding="utf8") + "\nchange", encoding="utf8")
        with self.assertRaises(ValueError):
            self.run_command("present", "G001")

    def test_no_implicit_approval(self):
        token = self.present()
        for quote in ["我不同意", "可以实施吗？", "暂时不确认", "还要想想"]:
            with self.assertRaises(ValueError):
                self.run_command("approve", "G001", token, quote)
        with self.assertRaises(ValueError):
            self.run_command("guard", "G001", token, "sample/a.txt")
        self.assertEqual(self.ticket()["state"], "presented")

    def test_paths_and_approved_version(self):
        token = self.approved()
        self.run_command("guard", "G001", token, "sample/a.txt", r"sample\b.txt")
        for path in ["sample/c.txt", "../sample/a.txt", "*", "C:/another", ".git/index", "sample/"]:
            with self.assertRaises(ValueError):
                self.run_command("guard", "G001", token, path)
        with self.assertRaises(ValueError):
            self.run_command("guard", "G001", token + "x", "sample/a.txt")

    def test_bad_scope_before_review(self):
        self.draft("- ../escape")
        with self.assertRaises(ValueError):
            self.run_command("review", "G001", "x")

    def test_changed_plan(self):
        token = self.approved()
        self.plan.write_text(self.plan.read_text(encoding="utf8").replace("TEST", "T2"), encoding="utf8")
        self.assertIn("暂停", self.run_command("status"))
        with self.assertRaises(ValueError):
            self.run_command("guard", "G001", token, "sample/a.txt")

    def test_document_replacement(self):
        token = self.approved()
        self.source.write_text("v2", encoding="utf8")
        with self.assertRaises(ValueError):
            self.run_command("guard", "G001", token, "sample/a.txt")
        self.run_command("brief", str(self.source))
        self.assertEqual(self.ticket()["state"], "draft")
        self.assertNotIn("approval", self.ticket())

    def test_feedback_voids_prior_approval(self):
        token = self.approved()
        self.run_command("feedback", "还有手柄问题", "--id", "G001")
        self.assertEqual(self.ticket()["rev"], 2)
        self.assertIn("ui", self.ticket()["areas"])
        self.assertIn("还有手柄问题", self.run_command("status", "G001"))
        self.assertIn("还有手柄问题", self.run_command("status"))
        self.assertIn("测试用背包和库存", self.run_command("status", "G001"))
        with self.assertRaises(ValueError):
            self.run_command("guard", "G001", token, "sample/a.txt")

    def test_failed_test_reopens(self):
        token = self.approved()
        self.run_command("report", "G001", token, "fail", "fixture failed")
        self.assertEqual(self.ticket()["state"], "draft")
        self.assertNotIn("token", self.ticket())
        self.assertIn("fixture failed", self.run_command("status", "G001"))
        self.run_command("review", "G001", "second review")
        self.run_command("present", "G001")
        revised = self.ticket()["token"]
        self.assertNotEqual(token, revised)
        with self.assertRaises(ValueError):
            self.run_command("approve", "G001", token, "确认本版")
        self.run_command("approve", "G001", revised, "确认本版")
        self.run_command("guard", "G001", revised, "sample/a.txt")
        self.run_command("report", "G001", revised, "pass", "second run log")
        self.assertEqual(self.ticket()["state"], "verified")

    def test_pass_closes_write_window(self):
        token = self.approved()
        self.run_command("report", "G001", token, "pass", "test log")
        self.assertEqual(self.ticket()["state"], "verified")
        with self.assertRaises(ValueError):
            self.run_command("guard", "G001", token, "sample/a.txt")

    def test_two_operators_cannot_overwrite(self):
        self.draft()
        first, second = studio.Studio(self.root), studio.Studio(self.root)
        first.question(first.get("G001"), "first")
        first.save()
        with self.assertRaises(ValueError):
            second.save()
        self.assertEqual(self.ticket()["questions"][0]["question"], "first")
