#!/usr/bin/env python3
"""Disposable repositories only. Test the actual Git commands and both receipt layers."""

import json
from pathlib import Path
import runpy
import subprocess
import sys
import time
import unittest

TOOLS = Path(__file__).resolve().parent
_Fixture = runpy.run_path(str(TOOLS / "test-release-check.py"))["ReleaseTests"]


class Lifecycle(unittest.TestCase):
    git = _Fixture.git
    commit = _Fixture.commit
    publish = _Fixture.publish
    deploy = _Fixture.deploy
    advance = _Fixture.advance

    def invoke(self, tool, *args, ok=True):
        p = subprocess.run(
            [sys.executable, "-B", str(TOOLS / tool), *args],
            cwd=self.work,
            env=self.env,
            timeout=45,
            text=True,
            capture_output=True,
        )
        self.assertIn(p.returncode, (0, 2, 3), p.stderr)
        output = json.loads(p.stdout)
        if ok:
            self.assertNotEqual(p.returncode, 2, output)
        return output

    def task(self, *args, ok=True):
        return self.invoke("release_lifecycle.py", *args, ok=ok)

    def setUp(self):
        _Fixture.setUp(self)
        self.link = self.base / "task checkout"
        self.name = "release/" + self.tag
        self.git("switch", "-q", "stable")
        self.git("worktree", "add", "-q", self.link, self.name)
        self.git("branch", "feature/helper", self.source)
        self.git("push", "-q", "company", "feature/helper")
        self.task("register", "--id", "assist", "--branch", "feature/helper")
        self.task("ready", "--id", "assist")
        self.task(
            "register", "--id", "ship", "--branch", self.name, "--base", self.first, "--related", "assist"
        )
        self.task("ready", "--id", "ship")
        self.grant = self.base / "external.json"

    def start(self, *more, ok=True):
        return self.invoke("release-check.py", "start", "--plan", self.plan, *self.args, *more, ok=ok)

    def publish_current(self):
        self.git("merge", "-q", "--ff-only", self.name)
        self.publish()
        self.deploy()

    def check(self, *more, ok=True):
        return self.invoke(
            "release-check.py",
            "check",
            "--plan",
            self.plan,
            "--candidate",
            self.source,
            "--receipt",
            self.receipt,
            *more,
            ok=ok,
        )

    def approve(self, report, **changes):
        obj = dict(
            scope=report["scope"],
            observed_at=int(time.time()),
            cleanup=True,
            backfill=True,
            sessions_clear=True,
            pipelines_clear=True,
            prs_clear=True,
            consumers_clear=True,
            evidence="fixture/clear",
        )
        obj.update(changes)
        self.grant.write_text(json.dumps(obj))
        return ["--clearance", self.grant, "--apply", "--backfill"]

    def test_recovers_helper_without_flags_backfills_and_removes_then_replays(self):
        self.start()
        self.publish_current()
        before = self.check()
        self.assertEqual(before["state"], "back_merge")
        self.assertEqual(before["delivery"], "verified")
        self.assertEqual({r["task"] for r in before["resources"]}, {"ship", "assist"})
        self.assertEqual(self.check(*self.approve(before))["state"], "completed")
        self.assertFalse(self.link.exists())
        self.assertEqual(self.git("ls-remote", "company", "refs/heads/feature/*", "refs/heads/release/*"), "")
        self.assertEqual(self.git("branch", "--list", "feature/*", "release/*"), "")
        self.assertEqual(self.git("rev-parse", "company/integration"), self.source)
        self.assertEqual(self.check()["state"], "completed")
        self.assertEqual(self.task("pending"), [])

    def test_preserves_untracked_ignored_and_locked_work_then_resumes(self):
        self.start()
        self.publish_current()
        for name in ("untracked", ".tic-rules.local"):
            if name.startswith("."):
                with (self.work / ".git/info/exclude").open("a") as f:
                    f.write("\n" + name + "\n")
            path = self.link / name
            path.write_text("never lose")
            result = self.check(*self.approve(self.check()))
            self.assertEqual(result["state"], "closeout_pending")
            self.assertEqual(path.read_text(), "never lose")
            self.assertEqual(self.task("pending")[0]["next"], "resume")
            path.unlink()
        self.git("worktree", "lock", self.link)
        self.assertIn("protected_worktree", str(self.check(*self.approve(result))))
        self.git("worktree", "unlock", self.link)
        self.assertEqual(self.check(*self.approve(result))["state"], "completed")

    def test_active_session_and_missing_clearance_block_mutations(self):
        self.start()
        self.publish_current()
        report = self.check()
        for params in [
            dict(prs_clear=False),
            dict(sessions_clear=False),
            dict(pipelines_clear=False),
            dict(consumers_clear=False),
            dict(observed_at=1),
            dict(scope="unrelated"),
        ]:
            self.assertEqual(self.check(*self.approve(report, **params), ok=False)["state"], "blocked")
            self.assertTrue(self.link.exists())
        self.task("register", "--id", "ship")
        self.assertIn("active_or_changed", str(self.check(*self.approve(report))))
        self.assertTrue(self.link.exists())

    def test_remote_tip_moves_and_integration_diverges(self):
        self.start()
        self.publish_current()
        report = self.check()
        changed = self.advance("integration")
        self.git("checkout", "-q", self.name, cwd=self.peer)
        self.commit("parallel-release", self.peer)
        self.git("push", "-q", "origin", "HEAD", cwd=self.peer)
        result = self.check(*self.approve(report))
        self.assertEqual(result["state"], "back_merge")
        self.assertIn("tip_changed", str(result))
        self.assertTrue(self.link.exists())
        self.assertEqual(self.git("rev-parse", "company/integration"), changed)

    def test_detaching_is_not_cleanup(self):
        self.start()
        self.publish_current()
        self.git("switch", "-q", "--detach", cwd=self.link)
        self.git("branch", "-d", self.name)
        self.git("push", "-q", "company", ":refs/heads/" + self.name)
        result = self.check(*self.approve(self.check()))
        self.assertIn("detached_or_reassigned", str(result))
        self.assertTrue(self.link.exists())

    def test_missing_receipt_wrong_artifact_or_scope_mutation_never_cleans(self):
        self.start()
        self.publish_current()
        self.deploy(running_artifact="wrong")
        self.assertEqual(self.check(ok=False)["state"], "blocked")
        self.deploy()
        plan = json.loads(self.plan.read_bytes())
        plan["lifecycle"]["repositories"]["primary"]["resources"] = []
        self.plan.write_text(json.dumps(plan))
        self.assertEqual(self.check(ok=False)["state"], "blocked")
        self.assertTrue(self.link.exists())

    def test_project_preflight_and_missing_peer_block(self):
        folder = self.work / "ai-harness"
        folder.mkdir()
        config = folder / "release-lifecycle.json"
        spec = dict(schema_version=1, pretag_checks=["storage"], repositories={"peer": {}})
        config.write_text(json.dumps(spec))
        self.assertEqual(self.start(ok=False)["state"], "blocked")
        spec["repositories"] = {}
        config.write_text(json.dumps(spec))
        self.git("add", "ai-harness")
        self.git("commit", "-qm", "adopt lifecycle")
        self.first = self.git("rev-parse", "HEAD")
        self.git("push", "-q", "company", "stable")
        self.git("merge", "-q", "--no-edit", "stable", cwd=self.link)
        self.git("push", "-q", "company", self.name)
        self.source = self.git("rev-parse", self.name)
        self.task("ready", "--id", "ship")
        config.unlink()
        self.assertEqual(self.start(ok=False)["state"], "blocked")
        self.git("restore", "--", "ai-harness")
        self.start()
        self.git("merge", "-q", "--ff-only", self.name)
        self.git("push", "-q", "company", "stable")
        args = ["check", "--plan", self.plan, "--candidate", self.source]
        self.assertEqual(self.invoke("release-check.py", *args, ok=False)["state"], "blocked")
        report = self.base / "pretag"
        data = dict(
            tag=self.tag,
            environment="prod",
            candidate=self.source,
            base=self.first,
            units=["api", "web"],
            observed_at=int(time.time()),
            checks={"storage": "passed"},
        )
        for changes in (dict(candidate=self.first), dict(observed_at=1), dict(checks={"storage": "failed"})):
            report.write_text(json.dumps({**data, **changes}))
            self.assertEqual(
                self.invoke("release-check.py", *args, "--preflight", report, ok=False)["state"], "blocked"
            )
        report.write_text(json.dumps(data))
        self.assertEqual(self.invoke("release-check.py", *args, "--preflight", report)["state"], "tag")

    def test_peer_blocks_all_cleanup_until_back_merge(self):
        peer = self.base / "peerplan.json"
        service = self.base / "service"
        upstream = self.base / "service.git"
        self.git("init", "--bare", "-q", upstream)
        self.git("init", "-q", "-b", "stable", service)
        self.git("remote", "add", "origin", str(upstream), cwd=service)
        self.commit("v1", service)
        self.git("branch", "integration", cwd=service)
        other = self.commit("v2", service)
        self.git("push", "-q", "origin", "stable", "integration", cwd=service)
        peer.write_text(
            json.dumps(
                dict(
                    service=dict(path=str(service), commit=other, target="stable", integration="integration")
                )
            )
        )
        self.start("--peers", peer)
        self.publish_current()
        self.git("push", "-q", "company", "HEAD:integration")
        report = self.check()
        self.assertEqual(report["state"], "closeout_pending")
        self.assertFalse(report["repositories"]["service"]["included"])
        self.assertTrue(self.link.exists())
        self.assertEqual(self.check(*self.approve(report))["state"], "completed")
        self.assertEqual(self.git("rev-parse", "refs/heads/integration", cwd=upstream), other)

    def test_explicit_retention_stays_visible_and_resume_rechecks_scope(self):
        self.start()
        self.publish_current()
        first = self.check()
        retention = self.base / "retain.json"
        item = dict(
            repository="primary",
            branch=self.name,
            reason="handoff",
            review="handoff finished",
            owner="test",
            authority="user decision",
        )
        retention.write_text(json.dumps(dict(scope=first["scope"], retain=[item])))
        result = self.check(*self.approve(first), "--retain", retention)
        self.assertEqual(result["state"], "completed")
        self.assertTrue(self.link.exists())
        self.assertEqual(self.task("pending")[0]["next"], "resume")
        args = ["resume", "--tag", self.tag, "--environment", "prod"]
        self.assertEqual(self.task(*args, *self.approve(first), ok=False)["state"], "blocked")
        retention.write_text(json.dumps(dict(scope=first["scope"], retain=[])))
        self.assertEqual(self.task(*args, *self.approve(first), "--retain", retention)["state"], "completed")
        self.assertFalse(self.link.exists())

    def test_changed_index_and_partial_release_cannot_remove(self):
        self.start("--scope", "selected")
        self.publish_current()
        self.git("update-index", "--assume-unchanged", "base", cwd=self.link)
        result = self.check()
        self.assertIn("hidden_index_entries", str(result))
        self.assertEqual(self.check(*self.approve(result), ok=False)["state"], "blocked")
        self.assertTrue(self.link.exists())


if __name__ == "__main__":
    unittest.main(defaultTest="Lifecycle", verbosity=2)
