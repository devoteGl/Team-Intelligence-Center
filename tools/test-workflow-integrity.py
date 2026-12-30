#!/usr/bin/env python3
"""Validate the installed route graph, not just the version label."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def anchors(text):
    for title in re.findall(r"^#{1,6} +(.+)$", text, re.M):
        yield re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")


class IntegrityTests(unittest.TestCase):
    def test_manifest_is_complete_and_points_to_this_version(self):
        data = json.loads(read("manifest.json"))
        version = read("VERSION").strip()
        self.assertEqual(data["version"], version)
        self.assertEqual(data["package_id"], "Team_Intelligence_Center_" + version)
        published = data["published_version"]
        if published != version:
            self.assertEqual(Path(data["automation_policy"]["previous_version_archive"]).name, published)
            self.assertIn(f"当前工作区版本为 `{version}`", read("README.md"))
        self.assertIn(f"当前已发布版本为 `{published}`", read("README.md"))
        self.assertIn(version, read("CHANGELOG.md"))
        for key in ("workflow_dispatch", "workflow_core", "release_workflow", "quality_loop",
                    "design_methods", "delivery_tooling", "behavior_scenarios"):
            self.assertTrue((ROOT / data["source_assets"][key]).is_file(), key)
        for path in data["templates"] + data["tools"] + [f"docs/releases/{version}/README.md",
                                                        f"docs/releases/{version}/evidence.md"]:
            self.assertTrue((ROOT / path).is_file(), path)
        ids = [row["id"] for row in json.loads(read("Workflow/scenarios.json"))["scenarios"]]
        self.assertEqual(len(ids), len(set(ids)), "ambiguous scenario id")

    def test_reference_graph_has_no_dangling_files_or_sections(self):
        files = [ROOT / name for name in ("README.md", "USAGE.md", "docs/automation.md",
                 "tools/delivery-checks/README.md", "docs/PRD/tic-workflow/prd.md")]
        for folder in ("Workflow", "Skills", "Global-Rules", "Design", "docs/releases/" + read("VERSION").strip()):
            files.extend((ROOT / folder).glob("*.md"))
        for source in files:
            for link in re.findall(r"\]\(([^)\n]+)\)", read(source)):
                if "://" in link or link.startswith("mailto:"):
                    continue
                name, _, anchor = link.partition("#")
                target = (source.parent / name).resolve() if name else source
                with self.subTest(source=source.name, link=link):
                    self.assertIn(ROOT, target.parents)
                    self.assertTrue(target.exists())
                    if anchor and target.suffix == ".md":
                        self.assertIn(anchor.lower(), set(anchors(read(target))))

    def test_installed_pointers_resolve_and_critical_skills_respect_project_rules(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            for script, flags, folder in (("bootstrap-project.sh", [], "project"),
                                           ("install-codex-global.sh", ["--codex-home"], "home")):
                (root / folder).mkdir()
                subprocess.run(["bash", str(ROOT / "tools" / script), "--yes", *flags, str(root / folder)],
                               check=True, capture_output=True)
                entry = read(root / folder / "AGENTS.md")
                self.assertIn(read("VERSION").strip(), entry)
                self.assertIn("Workflow/dispatch.md", entry)
                self.assertNotIn("{{TIC_", entry)
            resolved = subprocess.check_output(["bash", str(ROOT / "tools/resolve-rules.sh"),
                                                str(root / "project")], text=True).strip()
            self.assertEqual(Path(resolved).resolve(), ROOT)
            for link in re.findall(r"`((?:Workflow|Design)/[\w.-]+\.md)`", read(root / "project/AGENTS.md")):
                self.assertTrue((Path(resolved) / link).is_file(), link)
            for wrapper in (root / "home/skills").glob("tic-*/SKILL.md"):
                text = read(wrapper)
                self.assertIn("tools/resolve-rules.sh", text)
                self.assertNotIn("{{TIC_", text)
                for name in re.findall(r"<rules_dir>/([\w./-]+\.md)", text):
                    self.assertTrue((ROOT / name).is_file(), name)
        for section in ("1.0", "1.5", "2.3.3", "3.3", "4.2"):
            self.assertIn("### " + section + " ", read("Workflow/core.md"))
        core_text = read("Workflow/core.md")
        for token in ("design-principles.md", "project-goals.md", "盲测校准", "Left Shift"):
            self.assertIn(token, core_text)
        mem_skill = read("Skills/collaboration-memory-maintainer.md")
        for token in ("design-principles.md", "project-goals.md", "盲测校准", "archive/"):
            self.assertIn(token, mem_skill)
        for tpl in ("templates/ai-harness/memory/design-principles.md",
                    "templates/ai-harness/memory/project-goals.md"):
            self.assertTrue((ROOT / tpl).is_file(), tpl)
        self.assertIn("quality-loop.md", read("Workflow/dispatch.md"))
        self.assertIn("release.md", read("Workflow/dispatch.md"))

    def test_branch_rules_match_on_both_platforms(self):
        for tool, flags, ext in (("bash", [], "sh"), ("pwsh", ["-NoProfile", "-File"], "ps1")):
            if not shutil.which(tool):
                continue
            for branch, valid in [("feature/20261214", False), ("feature/2026-12-14", False),
                                  ("Fix/API", False), ("fix/api-20261214", True), ("release/0.5.5", True)]:
                with self.subTest(tool=tool, branch=branch):
                    result = subprocess.run([tool, *flags, str(ROOT / f"tools/validate-branch-name.{ext}"),
                                             branch], capture_output=True)
                    self.assertEqual(result.returncode == 0, valid)


if __name__ == "__main__":
    unittest.main(verbosity=2)
