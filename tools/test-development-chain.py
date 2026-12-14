#!/usr/bin/env python3
"""Exercise generated project layouts and the optional OpenSpec schema in temp dirs."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCHEMA = "tic-prd-sdd-tdd"


class ProjectFixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="tic-chain-")
        self.addCleanup(self.tmp.cleanup)
        self.project = Path(self.tmp.name)

    def bootstrap(self):
        subprocess.run(
            ["bash", str(ROOT / "tools/bootstrap-project.sh"), "--rules-dir", str(ROOT), str(self.project)],
            check=True, capture_output=True, text=True,
        )
        return (self.project / "ai-harness/project-adapter.md").read_text()


class LayoutTests(ProjectFixture):
    def test_new_project_keeps_execution_directories_lazy(self):
        adapter = self.bootstrap()
        self.assertIn('sdd_root: "docs/sdd"', adapter)
        self.assertIn('prd_root: "docs/PRD"', adapter)
        self.assertIn("Workflow/artifacts.md", adapter)
        self.assertFalse((self.project / "docs/sdd").exists())
        self.assertFalse((self.project / "docs/test-evidence").exists())

    def test_existing_prd_and_openspec_roots_are_reused(self):
        (self.project / "PRD").mkdir()
        (self.project / "openspec").mkdir()
        adapter = self.bootstrap()
        self.assertIn('prd_root: "PRD"', adapter)
        self.assertIn('prd_draft_root: "PRD/drafts"', adapter)
        self.assertIn('sdd_root: "openspec/changes"', adapter)

    def test_existing_adapter_is_preserved(self):
        path = self.project / "ai-harness/project-adapter.md"
        path.parent.mkdir()
        original = (
            '# Custom\nartifact_roots:\n  sdd_root: "engineering/designs"\n'
            'verification:\n  e2e:\n    runner: project-native\n'
            '    exploration_provider: playwright-mcp\n'
            '    test_command: "npm run team-regression"\n'
            '    mock_policy: none\n    custom_team_option: keep-me\n'
        )
        path.write_text(original)
        self.assertEqual(self.bootstrap(), original)

    def test_ui_verification_contract_separates_exploration_from_regression(self):
        commands = [
            ["bash", str(ROOT / "tools/bootstrap-project.sh"), "--rules-dir", str(ROOT), str(self.project)],
        ]
        if shutil.which("pwsh"):
            commands.append([
                "pwsh", "-NoProfile", "-File", str(ROOT / "tools/bootstrap-project.ps1"), "-Yes",
                "-RulesDir", str(ROOT), "-ProjectRoot", str(self.project),
            ])
        expected = {
            "runner": "project-native",
            "exploration_provider": "host-native",
            "environment": '"待确认"',
            "exploration_command": '""',
            "readiness_command": '""',
            "smoke_command": '""',
            "browser_config_path": '""',
            "mock_policy": '"待确认"',
            "mock_scope": "[]",
            "report_path": '""',
        }
        for command in commands:
            with self.subTest(bootstrap=command[0]):
                adapter_path = self.project / "ai-harness/project-adapter.md"
                if adapter_path.exists():
                    adapter_path.unlink()
                subprocess.run(command, check=True, capture_output=True, text=True)
                adapter = adapter_path.read_text()
                lines = adapter.split("  e2e:\n", 1)[1].split("\ngit_policy:", 1)[0].splitlines()
                fields = {}
                for line in lines:
                    key, value = line.strip().split(":", 1)
                    fields[key] = value.split(" #", 1)[0].strip()
                for key, value in expected.items():
                    self.assertEqual(fields.get(key), value, key)
                self.assertFalse((self.project / "node_modules").exists())
                self.assertFalse((self.project / "playwright.config.ts").exists())


@unittest.skipUnless(shutil.which("openspec"), "OpenSpec CLI unavailable; optional integration not verified")
class OpenSpecTests(ProjectFixture):
    def setUp(self):
        super().setUp()
        target = self.project / "openspec/schemas" / SCHEMA
        shutil.copytree(ROOT / "templates/openspec/schemas" / SCHEMA, target)
        (self.project / "openspec/config.yaml").write_text(f"schema: {SCHEMA}\n")
        self.cli("schema", "validate", SCHEMA)
        self.cli("new", "change", "sample-feature")
        self.change = self.project / "openspec/changes/sample-feature"

    def cli(self, *args):
        return subprocess.run(
            ["openspec", *args], cwd=self.project,
            env=dict(os.environ, OPENSPEC_TELEMETRY="0", DO_NOT_TRACK="1"),
            check=True, capture_output=True, text=True,
        ).stdout

    def apply_state(self):
        return json.loads(self.cli("instructions", "apply", "--change", "sample-feature", "--json"))

    def write_artifacts(self):
        (self.change / "proposal.md").write_text("# Proposal\nPRD: fixture; AC-01\n")
        (self.change / "specs/sample").mkdir(parents=True)
        (self.change / "specs/sample/spec.md").write_text("# Sample\n## ADDED Requirements\n### Requirement: Example\nThe system SHALL satisfy AC-01.\n#### Scenario: Example\n- **WHEN** input arrives\n- **THEN** output matches the approved example\n")
        (self.change / "design.md").write_text("# Design\nReuse the existing boundary.\n")
        (self.change / "tasks.md").write_text("- [ ] 1.1 AC-01 Implement and verify behavior\n")

    def test_tasks_alone_do_not_unlock_implementation(self):
        (self.change / "tasks.md").write_text("- [ ] 1.1 Implement\n")
        result = self.apply_state()
        self.assertEqual(result["state"], "blocked")
        self.assertEqual(set(result["missingArtifacts"]), {"proposal", "specs", "design"})

    def test_complete_artifacts_unlock_pending_work(self):
        self.write_artifacts()
        result = self.apply_state()
        self.assertEqual(result["state"], "ready")
        self.assertEqual(result["progress"]["remaining"], 1)
        self.assertEqual(set(result["contextFiles"]), {"proposal", "specs", "design", "tasks"})
        self.assertIn("Red", result["instruction"])
        self.assertIn("Workflow/core.md", result["instruction"])

    def test_checked_tasks_only_report_tracker_completion(self):
        self.write_artifacts()
        (self.change / "tasks.md").write_text("- [x] 1.1 AC-01 Implement and verify behavior\n")
        result = self.apply_state()
        self.assertEqual(result["state"], "all_done")
        self.assertNotIn("business_acceptance", result)


if __name__ == "__main__":
    unittest.main(verbosity=2)
