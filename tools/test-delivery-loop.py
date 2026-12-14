#!/usr/bin/env python3
"""Installation/discovery fixtures; do not claim model behavior from these checks."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class DeliveryLoopInstallTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="tic-delivery-install-")
        self.addCleanup(self.tmp.cleanup)
        self.project = Path(self.tmp.name)

    def bootstrap(self):
        subprocess.run(["bash", str(ROOT / "tools/bootstrap-project.sh"), "--yes", "--rules-dir", str(ROOT), str(self.project)],
                       check=True, capture_output=True, text=True, timeout=30)

    def test_known_previous_entry_updates_without_overwriting_adapter(self):
        old = (ROOT / "tools/fixtures/agents-before-autonomous-delivery.md").read_text().replace("{{TIC_VERSION}}", "0.5.4")
        agents = self.project / "AGENTS.md"
        agents.write_text("# Company\n<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\n" + old + "<!-- TIC_LIGHT_AUTOMATION_END -->\nKeep company policy.\n")
        adapter = self.project / "ai-harness/project-adapter.md"
        adapter.parent.mkdir()
        adapter.write_text("# Existing project\nUse the company CI and current design library.\n")
        self.bootstrap()
        self.assertIn("Workflow/quality-loop.md", agents.read_text())
        self.assertIn("Keep company policy.", agents.read_text())
        self.assertEqual(adapter.read_text(), "# Existing project\nUse the company CI and current design library.\n")
        first = agents.read_text()
        self.bootstrap()
        self.assertEqual(agents.read_text(), first)

    def test_new_adapter_exposes_unknown_sources_without_installing_tools(self):
        self.bootstrap()
        adapter = (self.project / "ai-harness/project-adapter.md").read_text()
        for label in ("相关能力与旅程", "质量与评估", "运行控制"):
            row = next(line for line in adapter.splitlines() if line.startswith("| " + label + " |"))
            self.assertIn("待核实", row)
        for unwanted in ("node_modules", "package.json", "docs/test-evidence", "docs/design"):
            self.assertFalse((self.project / unwanted).exists())

    def test_customized_old_entry_is_preserved(self):
        old = (ROOT / "tools/fixtures/agents-before-autonomous-delivery.md").read_text()
        original = "<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\n" + old + "\nCompany-specific restriction.\n<!-- TIC_LIGHT_AUTOMATION_END -->\n"
        agents = self.project / "AGENTS.md"
        agents.write_text(original)
        self.bootstrap()
        self.assertEqual(agents.read_text(), original)

    def test_discovery_assets_and_compatibility_are_explicit(self):
        manifest = json.loads((ROOT / "manifest.json").read_text())
        self.assertEqual(manifest["automation_policy"]["workflow_model"], "outcome_evidence_repair_loop")
        for key in ("quality_loop", "delivery_tooling"):
            self.assertTrue((ROOT / manifest["source_assets"][key]).is_file())
        skill = (ROOT / "Skills/tic-workflow-orchestrator.md").read_text()
        self.assertNotIn("五个维度必须分别给出事实依据", skill)
        self.assertNotIn("workflow_decision:", skill)


if __name__ == "__main__":
    unittest.main(verbosity=2)
