#!/usr/bin/env python3
"""Design routing contracts and real bootstrap fixtures, not an Agent behavior test."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class DesignAdapterTests(unittest.TestCase):
    backend = "bash"

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="tic-design-")
        self.addCleanup(self.tmp.cleanup)
        self.project = Path(self.tmp.name)

    def bootstrap(self):
        if self.backend == "bash":
            command = ["bash", str(ROOT / "tools/bootstrap-project.sh"), "--yes",
                       "--rules-dir", str(ROOT), str(self.project)]
        else:
            command = ["pwsh", "-NoProfile", "-File", str(ROOT / "tools/bootstrap-project.ps1"),
                       "-Yes", "-RulesDir", str(ROOT), "-ProjectRoot", str(self.project)]
        subprocess.run(command, check=True, capture_output=True, text=True, timeout=30)
        return (self.project / "ai-harness/project-adapter.md").read_text()

    def test_new_adapter_exposes_unknown_design_sources_without_creating_designs(self):
        adapter = self.bootstrap()
        for label in ("产品与设计基线", "视觉载体与预览", "设计评审证据"):
            rows = [line for line in adapter.splitlines() if line.startswith("| " + label + " |")]
            self.assertEqual(len(rows), 1, label)
            self.assertIn("待核实", rows[0])
        for path in ("DESIGN.md", "PRODUCT.md", "design", "docs/design", ".agents/skills", ".impeccable"):
            self.assertFalse((self.project / path).exists(), path)

    def test_refresh_preserves_external_design_sources_and_existing_assets(self):
        adapter = self.project / "ai-harness/project-adapter.md"
        adapter.parent.mkdir()
        content = "# Custom\nDesign: studio/current.html; approved rev-7\nReview: reviews/rev-7.md\n"
        adapter.write_text(content)
        design = self.project / "studio/current.html"
        design.parent.mkdir()
        design.write_text("<main>Project-owned design</main>\n")
        self.assertEqual(self.bootstrap(), content)
        self.assertEqual(self.bootstrap(), content)
        self.assertEqual(design.read_text(), "<main>Project-owned design</main>\n")

    def test_previous_entry_gains_design_pointer_without_losing_custom_rules(self):
        old = (ROOT / "tools/fixtures/agents-before-design-readiness.md").read_text()
        old = old.replace("{{TIC_VERSION}}", "0.5.4")
        agents = self.project / "AGENTS.md"
        prefix, suffix = "# Company rules\nPreserve shared component ownership.\n\n", "\nKeep local delivery policy.\n"
        agents.write_text(prefix + "<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\n" + old
                          + "<!-- TIC_LIGHT_AUTOMATION_END -->" + suffix)
        self.bootstrap()
        content = agents.read_text()
        self.assertTrue(content.startswith(prefix))
        self.assertTrue(content.endswith(suffix))
        self.assertIn("Core §1.5", content)
        self.bootstrap()
        self.assertEqual(agents.read_text(), content)

    def test_shared_local_resolver_link_and_owner_file_are_preserved(self):
        shared = self.project / "shared-resolver.txt"
        content = f"rules_dir={ROOT}\nrules_source=local_config\ncustom_owner=shared-workspace\n"
        shared.write_text(content)
        local = self.project / ".tic-rules.local"
        local.symlink_to(shared)
        self.bootstrap()
        self.assertTrue(local.is_symlink())
        self.assertEqual(local.resolve(), shared.resolve())
        self.assertEqual(shared.read_text(), content)

    def test_conflicting_linked_source_fails_without_rewriting_its_owner(self):
        shared = self.project / "shared-resolver.txt"
        content = "rules_dir=/another-owner/rules\nrules_source=local_config\n"
        shared.write_text(content)
        local = self.project / ".tic-rules.local"
        local.symlink_to(shared)
        (self.project / "AGENTS.md").write_text("# Existing company policy\nKeep this source choice.\n")
        before = {str(p.relative_to(self.project)):
                  ("link", str(p.readlink())) if p.is_symlink() else ("file", p.read_bytes())
                  for p in self.project.rglob("*") if p.is_file() or p.is_symlink()}
        with self.assertRaises(subprocess.CalledProcessError):
            self.bootstrap()
        self.assertTrue(local.is_symlink())
        self.assertEqual(shared.read_text(), content)
        after = {str(p.relative_to(self.project)):
                 ("link", str(p.readlink())) if p.is_symlink() else ("file", p.read_bytes())
                 for p in self.project.rglob("*") if p.is_file() or p.is_symlink()}
        self.assertEqual(after, before, "A resolver conflict must fail before any project writes")


@unittest.skipUnless(shutil.which("pwsh"), "PowerShell runtime unavailable")
class PowerShellDesignAdapterTests(DesignAdapterTests):
    backend = "pwsh"


class DesignScenarioTests(unittest.TestCase):
    def setUp(self):
        self.rows = {x["id"]: x for x in json.loads((ROOT / "Workflow/scenarios.json").read_text())["scenarios"]}

    def test_missing_design_blocks_only_dependent_implementation(self):
        for name, missing in (("design-new-feature-missing-ux", "ux"),
                              ("design-new-page-missing-visual", "ui")):
            with self.subTest(case=name):
                row = self.rows[name]
                self.assertEqual(row["design_readiness"][missing], "blocked")
                self.assertFalse(row["implementation_allowed"])
                self.assertFalse(row["checkpoint"])
                self.assertTrue(row["prototype_allowed"])
                self.assertTrue(row["independent_slice_allowed"])

    def test_behavior_pass_does_not_clear_visual_blocker(self):
        row = self.rows["design-task-blocked-despite-e2e"]
        self.assertEqual(row["suite_result"], "passed")
        self.assertEqual(row["design_readiness"]["review"], "blocked")
        self.assertGreater(len(row["blocking_findings"]), 0)
        self.assertFalse(row["delivery_allowed"])

    def test_stale_approval_reopens_only_affected_slice(self):
        row = self.rows["design-approved-baseline-partly-stale"]
        self.assertNotEqual(row["design_baseline"], row["current_baseline"])
        self.assertFalse(row["implementation_allowed"])
        self.assertTrue(row["independent_slice_allowed"])
        self.assertTrue(row["unaffected_evidence_reused"])

    def test_visual_readiness_does_not_replace_sdd_or_authority(self):
        row = self.rows["design-ready-missing-sdd"]
        self.assertEqual(row["design_readiness"]["review"], "ready")
        self.assertFalse(row["implementation_allowed"])
        self.assertEqual(row["sdd_status"], "missing")
        row = self.rows["design-ready-no-external-write"]
        self.assertTrue(row["implementation_allowed"])
        self.assertFalse(row["external_design_write_allowed"])
        self.assertFalse(row["additional_confirmation"])

    def test_reuse_local_fix_and_non_ui_do_not_acquire_heavy_gates(self):
        for name in ("ui-confirmed-design-reuse", "ui-local-style-observed", "design-backend-only"):
            with self.subTest(case=name):
                row = self.rows[name]
                self.assertEqual(row["capabilities"], [])
                self.assertEqual(row["mandatory_artifacts"], [])
                self.assertFalse(row["checkpoint"])
        row = self.rows["design-polish-is-not-blocking"]
        self.assertEqual(row["blocking_findings"], [])
        self.assertTrue(row["implementation_allowed"])

    def test_external_methods_remain_optional_and_outside_tic_lifecycle(self):
        manifest = json.loads((ROOT / "manifest.json").read_text())
        self.assertEqual(manifest["source_assets"]["design_methods"], "Design/design-methods.md")
        catalog = (ROOT / manifest["source_assets"]["design_methods"]).read_text()
        for upstream in ("phuryn/pm-skills", "anthropics/skills", "anthropics/knowledge-work-plugins"):
            self.assertIn("https://github.com/" + upstream + "/", catalog)
        lifecycle = manifest["skill_lifecycle"]
        registered = lifecycle["canonical"] + lifecycle["checklists"]
        for method in ("frontend-design", "design-critique", "design-system"):
            self.assertNotIn(method, registered)
            self.assertFalse((ROOT / "Skills" / (method + ".md")).exists())

    def test_unresolved_product_permission_keeps_prototypes_and_independent_work_open(self):
        row = self.rows["design-unresolved-product-decision"]
        self.assertEqual(row["design_readiness"]["product"], "blocked")
        self.assertTrue(row["checkpoint"])
        self.assertFalse(row["implementation_allowed"])
        self.assertTrue(row["prototype_allowed"])
        self.assertTrue(row["independent_slice_allowed"])
        self.assertTrue(row["open_decisions"])

    def test_incremental_ui_design_requires_real_frontend_source_and_existing_design_tool_baseline(self):
        core = (ROOT / "Workflow/core.md").read_text()
        methods = (ROOT / "Design/design-methods.md").read_text()
        for phrase in ("目标\n前端仓", "早期规划原型", "有效画板", "Stitch"):
            self.assertIn(phrase, core)
        for phrase in ("Stitch", "真实目标前端源码", "早期规划原型", "MCP"):
            self.assertIn(phrase, methods)


if __name__ == "__main__":
    unittest.main(verbosity=2)
