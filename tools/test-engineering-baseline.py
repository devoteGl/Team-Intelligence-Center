#!/usr/bin/env python3
"""Exercise engineering baseline discovery and preservation through real installers."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ShellBaselineTests(unittest.TestCase):
    backend = "bash"

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="tic-engineering-")
        self.addCleanup(self.tmp.cleanup)
        self.project = Path(self.tmp.name) / "project"
        self.project.mkdir()

    def install(self, preview=False, refresh=False):
        if self.backend == "bash":
            cmd = ["bash", str(ROOT / "tools/bootstrap-project.sh"), "--yes"]
            if preview:
                cmd.append("--dry-run")
            if refresh:
                cmd.append("--force")
            cmd += ["--rules-dir", str(ROOT), str(self.project)]
        else:
            cmd = ["pwsh", "-NoProfile", "-File", str(ROOT / "tools/bootstrap-project.ps1"), "-Yes"]
            if preview:
                cmd.append("-DryRun")
            if refresh:
                cmd.append("-Force")
            cmd += ["-RulesDir", str(ROOT), "-ProjectRoot", str(self.project)]
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def test_discovers_existing_standards_without_rewriting_them(self):
        policy = self.project / "CLAUDE.md"
        original = "# Project policy\nUse the existing theme and request client.\n"
        policy.write_text(original)
        gemini_policy = self.project / "GEMINI.md"
        gemini_original = "# Gemini rules\nKeep read-only discovery intact.\n"
        gemini_policy.write_text(gemini_original)
        self.install()
        adapter = (self.project / "ai-harness/project-adapter.md").read_text()
        self.assertIn("## 工程基线", adapter)
        self.assertIn("[CLAUDE.md](../CLAUDE.md)", adapter)
        self.assertIn("[GEMINI.md](../GEMINI.md)", adapter)
        self.assertEqual(policy.read_text(), original)
        self.assertEqual(gemini_policy.read_text(), gemini_original)
        self.assertIn("discovery-required", adapter)

    def test_repository_clues_do_not_assign_release_authority(self):
        root = self.project
        for label, files in {
            "unknown": {},
            "pipeline": {"Jenkinsfile": "pipeline { agent any; stages {} }\n"},
            "offline": {"Cargo.toml": '[package]\nname = "device-kit"\nversion = "0.1.0"\n'},
        }.items():
            with self.subTest(project=label):
                self.project = root / label
                self.project.mkdir()
                for name, content in files.items():
                    (self.project / name).write_text(content)
                self.install()
                adapter = (self.project / "ai-harness/project-adapter.md").read_text()
                release = adapter.split("release_ownership:\n", 1)[1].split("```", 1)[0]
                fields = {line.strip().split(":", 1)[0]: line.split(":", 1)[1].split("#", 1)[0].strip().strip('"')
                          for line in release.splitlines() if ":" in line}
                for key in ("owner_type", "owner_id", "deployment_trigger"):
                    self.assertEqual(fields[key], "待确认", (label, key, fields[key]))
                for name, content in files.items():
                    self.assertEqual((self.project / name).read_text(), content)

    def test_project_conventions_remain_discoverable_and_project_owned(self):
        policy = self.project / "AGENTS.md"
        policy.write_text("# Project conventions\nOnly the device team signs offline bundles.\n")
        self.install()
        adapter = self.project / "ai-harness/project-adapter.md"
        self.assertIn("[AGENTS.md](../AGENTS.md)", adapter.read_text())
        self.assertIn("## 项目专属约定", adapter.read_text())
        custom = (adapter.read_bytes() + b"\n## Device delivery\n"
                  b"Owner: device team; offline signed bundle; no hosted service.\n")
        adapter.write_bytes(custom)
        before = policy.read_bytes()
        self.install(refresh=True)
        self.assertEqual(adapter.read_bytes(), custom)
        self.assertEqual(policy.read_bytes(), before)

    def test_refresh_preserves_project_owned_rules_and_adapter(self):
        self.install()
        files = [".cursorrules", ".windsurfrules", ".rules/team-intelligence-center.md",
                 "docs/ai-rules-usage.md", "ai-harness/agent-session-protocol.md",
                 "ai-harness/project-adapter.md", "ai-harness/memory/project-context.md"]
        originals = {}
        for name in files:
            path = self.project / name
            path.write_bytes(path.read_bytes() + b"\nCUSTOM_PROJECT_FACT\n")
            originals[name] = path.read_bytes()
        self.install(refresh=True)
        for name, content in originals.items():
            self.assertEqual((self.project / name).read_bytes(), content, name)

    def test_custom_managed_block_is_reported_and_preserved(self):
        self.install()
        agents = self.project / "AGENTS.md"
        content = agents.read_text().replace("<!-- TIC_LIGHT_AUTOMATION_END -->", "Custom company restriction.\n<!-- TIC_LIGHT_AUTOMATION_END -->")
        agents.write_text(content)
        output = self.install(refresh=True)
        self.assertEqual(agents.read_text(), content)
        self.assertIn("customized TIC block", output)

    def test_portable_fallback_and_local_custom_fields_survive(self):
        self.install()
        lock = self.project / ".tic-rules.lock"
        lock.write_text(lock.read_text().replace("rules_source=local_config", "rules_source=project_relative").replace("rules_path=", "rules_path=ai-rules/pinned") + "custom_owner=team\n")
        local = self.project / ".tic-rules.local"
        local.write_text(local.read_text() + "custom_environment=local-only\n")
        self.install(refresh=True)
        self.assertIn("rules_source=project_relative", lock.read_text())
        self.assertIn("rules_path=ai-rules/pinned", lock.read_text())
        self.assertIn("custom_owner=team", lock.read_text())
        self.assertIn("custom_environment=local-only", local.read_text())
        self.assertIn("rules_source=local_config", local.read_text())

    def test_historical_template_moves_from_old_machine_source(self):
        for name in ["legacy-agents-0.1.0.md", "legacy-agents-zh-0.1.0.md"]:
            with self.subTest(template=name):
                fixture = ROOT / "tools/fixtures" / name
                agents = self.project / "AGENTS.md"
                old = fixture.read_text().replace("{{TIC_VERSION}}", "0.1.0").replace("{{TIC_RULES_DIR}}", "/old-machine/rules")
                agents.write_text("<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\n" + old + "<!-- TIC_LIGHT_AUTOMATION_END -->\n")
                self.install(refresh=True)
                rendered = agents.read_text()
                self.assertNotIn("/old-machine/rules", rendered)
                self.assertIn("`Workflow/core.md` §1", rendered)
                self.assertIn("`ai-harness/project-adapter.md`", rendered)
                self.assertIn("Core §2.2", rendered)

    def test_unknown_duplicate_and_incomplete_markers_are_preserved(self):
        self.install()
        agents = self.project / "AGENTS.md"
        known = agents.read_text()
        for content in ("<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\ncustom", known + known,
                        "<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\nold\n<!-- TIC_LIGHT_AUTOMATION_END -->"):
            with self.subTest(content=content[:30]):
                agents.write_text(content)
                self.install(refresh=True)
                self.assertEqual(agents.read_bytes(), content.encode())

    def test_preserve_linked_project_entry_and_custom_owner(self):
        source = self.project / "shared-rules"
        source.write_text("# Keep this team policy\n")
        entry = self.project / "AGENTS.md"
        entry.symlink_to(source)
        self.install(refresh=True)
        self.assertTrue(entry.is_symlink())
        self.assertEqual(source.read_bytes(), b"# Keep this team policy\n")

    def test_matching_local_profile_is_byte_stable(self):
        self.install()
        path = self.project / ".tic-rules.local"
        original = path.read_bytes() + b"\n# project setting\nextra_option=xyz\n"
        path.write_bytes(original)
        self.install(refresh=True)
        self.assertEqual(path.read_bytes(), original)

    def test_empty_custom_rule_is_preserved(self):
        (self.project / ".cursorrules").write_bytes(b"")
        self.install(refresh=True)
        self.assertEqual((self.project / ".cursorrules").read_bytes(), b"")

    def test_preview_does_not_change_any_file(self):
        (self.project / "AGENTS.md").write_text("# Custom only\n")
        before = {str(p.relative_to(self.project)): p.read_bytes() for p in self.project.rglob("*") if p.is_file()}
        self.install(preview=True, refresh=True)
        after = {str(p.relative_to(self.project)): p.read_bytes() for p in self.project.rglob("*") if p.is_file()}
        self.assertEqual(before, after)

    def test_refresh_keeps_git_index_and_business_wip(self):
        subprocess.run(["git", "init", "-q", str(self.project)], check=True)
        business = self.project / "business.txt"
        business.write_text("staged\n")
        subprocess.run(["git", "-C", str(self.project), "add", "business.txt"], check=True)
        business.write_text("unstaged\n")
        self.install(refresh=True)
        self.assertEqual(business.read_text(), "unstaged\n")
        # git status may refresh stat data; staged content must stay unchanged.
        staged = subprocess.check_output(["git", "-C", str(self.project), "show", ":business.txt"], text=True)
        self.assertEqual(staged, "staged\n")
        self.assertEqual(subprocess.check_output(["git", "-C", str(self.project), "diff", "--cached", "--name-only"], text=True).strip(), "business.txt")


@unittest.skipUnless(shutil.which("pwsh"), "PowerShell runtime unavailable")
class PowerShellBaselineTests(ShellBaselineTests):
    backend = "pwsh"


class ScenarioContractTests(unittest.TestCase):
    def test_existing_authorization_retains_protected_action_boundary(self):
        scenarios = {row["id"]: row for row in json.loads((ROOT / "Workflow/scenarios.json").read_text())["scenarios"]}
        for key in ["authorized-test-release", "push-only-delivery"]:
            with self.subTest(scenario=key):
                self.assertEqual(scenarios[key]["execution_authority"], "confirmation-required")
                self.assertFalse(scenarios[key]["checkpoint"])
                self.assertFalse(scenarios[key]["additional_confirmation"])
        self.assertIn("git-flow-operator", scenarios["push-only-delivery"]["capabilities"])


if __name__ == "__main__":
    unittest.main()
