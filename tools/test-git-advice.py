#!/usr/bin/env python3
"""Verify read-only Git advice preserves authorization and existing work."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

class BashAdviceTests(unittest.TestCase):
    backend = "bash"

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="tic-advice-")
        self.addCleanup(self.temp.cleanup)
        self.repo = Path(self.temp.name)
        self.env = {**os.environ, "GIT_OPTIONAL_LOCKS": "0"}
        self.git("init", "-q", "-b", "develop")
        self.git("config", "user.name", "Fixture")
        self.git("config", "user.email", "fixture@example.invalid")
        (self.repo / "data.txt").write_text("baseline\n")
        self.git("add", "data.txt")
        self.git("commit", "-qm", "fixture")
        self.git("branch", "feature/quota-fix")
        (self.repo / "ai-harness").mkdir()
        (self.repo / "ai-harness/project-adapter.md").write_text("feature_base: develop\nauthoritative_remote: origin\n")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.repo), *args], env=self.env)

    def snapshot(self):
        return {str(p.relative_to(self.repo)): p.read_bytes() for p in self.repo.rglob("*") if p.is_file()}

    def advice(self, task_type="feature"):
        before = self.snapshot()
        if self.backend == "bash":
            cmd = ["bash", str(ROOT / "tools/git-advice.sh"), "--type", task_type, "quota-fix"]
        else:
            cmd = ["pwsh", "-NoProfile", "-File", str(ROOT / "tools/git-advice.ps1"), "-Type", task_type, "-Task", "quota-fix"]
        r = subprocess.run(cmd, cwd=self.repo, env=self.env, text=True, capture_output=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(self.snapshot(), before, "Advice must not mutate refs, index, or working files")
        return r.stdout

    def test_existing_branch_reuses_authorization_without_automatic_pause(self):
        output = self.advice()
        self.assertIn("suggested_branch_exists_local: yes", output)
        self.assertNotIn("pause for user decision", output)
        self.assertIn("existing authorization", output)
        self.assertIn("unresolved", output)

    def test_divergence_and_dirty_work_are_reported_without_overwriting(self):
        self.git("remote", "add", "origin", str(self.repo / "nonexistent-remote"))
        self.git("update-ref", "refs/remotes/origin/quota-fix", "HEAD")
        self.git("update-ref", "refs/remotes/origin/feature/quota-fix", "HEAD")
        self.git("checkout", "-q", "feature/quota-fix")
        (self.repo / "data.txt").write_text("local branch\n")
        self.git("add", "data.txt")
        self.git("commit", "-qm", "local")
        self.git("checkout", "-q", "develop")
        (self.repo / "data.txt").write_text("remote branch\n")
        self.git("add", "data.txt")
        self.git("commit", "-qm", "remote")
        self.git("update-ref", "refs/remotes/origin/feature/quota-fix", "HEAD")
        (self.repo / "data.txt").write_text("unrelated uncommitted work\n")
        output = self.advice()
        self.assertIn("suggested_branch_diverged: yes", output)
        self.assertIn("Stage explicit paths only", output)
        self.assertNotIn("pause for user decision", output)
        self.assertIn("existing authorization", output)
        self.assertIn("unresolved", output)

    def test_mixed_tags_only_require_resolution_for_release_targets(self):
        with (self.repo / "ai-harness/project-adapter.md").open("a") as stream:
            stream.write("tag_policy: preserve-existing\n")
        self.git("tag", "1.0.001")
        self.git("tag", "v1.0.002")
        feature = self.advice()
        self.assertIn("suggested_tag: n/a", feature)
        self.assertNotIn("pause and ask", feature)
        self.assertNotIn("resolve the release tag", feature)
        release = self.advice("release")
        self.assertIn("suggested_tag: unresolved:mixed", release)
        self.assertIn("existing authorization", release)
        self.assertIn("resolve the release tag", release)
        self.assertNotIn("pause and ask", release)

@unittest.skipUnless(shutil.which("pwsh"), "PowerShell runtime unavailable")
class PowerShellAdviceTests(BashAdviceTests):
    backend = "pwsh"

if __name__ == "__main__":
    unittest.main()
