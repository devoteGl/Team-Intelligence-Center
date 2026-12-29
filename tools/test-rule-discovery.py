#!/usr/bin/env python3
"""Exercise project isolation and managed blocks without touching a user's checkout."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent


class DiscoveryTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="tic discovery ")
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name).resolve()
        self.project = self.base / "project"
        self.git = shutil.which("git")
        self.init(self.project)
        self.local = self.project / ".tic-rules.local"
        self.lock = self.project / ".tic-rules.lock"
        self.source = self.rules(self.base / "local = rules")
        self.vendor = self.rules(self.project / "vendor")
        self.env = dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")

    def init(self, path):
        subprocess.run([self.git, "init", "-q", str(path)], check=True)

    def rules(self, path):
        (path / "Workflow").mkdir(parents=True)
        for name in ("core.md", "dispatch.md"):
            (path / "Workflow" / name).touch()
        return path

    def configure(self, root):
        (root / ".gitignore").write_text(".tic-rules.local\n")
        (root / ".tic-rules.local").write_bytes(
            f"rules_source=local_config\r\nrules_dir={self.source}\r\n".encode()
        )

    def expect(self, source=None, cwd=None):
        result = subprocess.run(["bash", str(TOOLS / "resolve-rules.sh"), str(cwd or self.project)],
                                capture_output=True, text=True, env=self.env)
        self.assertEqual(result.returncode, 0 if source else 1, result.stderr)
        self.assertEqual(result.stdout, f"{source}\n" if source else "")

    def test_unconnected_and_nested_repository_do_not_borrow_rules(self):
        self.expect()
        self.configure(self.project)
        child = self.project / "child"
        self.init(child)
        self.expect(cwd=child)

    def test_incomplete_rule_source_must_not_shadow_a_working_project_fallback(self):
        self.configure(self.project)
        self.lock.write_text("rules_path=vendor\n")
        (self.source / "VERSION").write_text("0.5.5\n")
        (self.source / "Workflow/dispatch.md").write_text(
            "[repair](quality-loop.md) [release](release.md)\n")
        self.expect(self.vendor)
        (self.source / "Workflow/quality-loop.md").write_text("# Repair\n")
        self.expect(self.vendor)
        (self.source / "Workflow/release.md").write_text("# Release\n")
        self.expect(self.source)

    def test_local_override_lock_and_legacy_fallback(self):
        self.lock.write_text("rules_path=vendor\n")
        self.configure(self.project)
        self.expect(self.source, self.vendor / "Workflow")
        (self.project / ".gitignore").unlink()
        self.expect(self.vendor)
        self.local.write_text(f"rules_dir={self.source}\n")
        self.expect(self.vendor)
        self.lock.write_text("rules_path=\n")
        self.expect(self.source)

    def test_invalid_or_absolute_lock_does_not_select_another_project(self):
        self.lock.write_text(f"rules_path={self.source}\n")
        self.expect()
        self.lock.write_text("rules_path=vendor\n")
        self.configure(self.project)
        (self.source / "Workflow/dispatch.md").unlink()
        self.expect(self.vendor)

    def test_nested_project_owns_its_lock_even_if_empty(self):
        self.configure(self.project)
        (self.vendor / ".tic-rules.lock").write_text("rules_path=.\n")
        self.expect(self.vendor, self.vendor / "Workflow")
        (self.vendor / ".tic-rules.lock").write_text("rules_path=\n")
        self.expect(cwd=self.vendor)
        (self.vendor / ".tic-rules.lock").unlink()
        (self.vendor / "AGENTS.md").write_text("<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\n")
        self.expect(cwd=self.vendor)

    def test_configuration_is_data(self):
        sentinel = self.base / "should not exist"
        self.local.write_text(f'rules_dir=$(touch "{sentinel}")\n')
        self.expect()
        self.assertFalse(sentinel.exists())

    def simulate_link(self):
        # Stub only worktree metadata. Git still checks roots and ignore rules.
        main = self.base / "main tree"
        self.init(main)
        self.configure(main)
        shim = self.base / "git"
        shim.write_text("""#!/bin/sh
case "$*" in
  *'worktree list --porcelain -z') printf 'worktree %s\\0HEAD deadbeef\\0\\0' "$MAIN";;
  *'rev-parse --path-format=absolute --git-common-dir')
    if [ "$2" = "$PROJECT" ]; then printf '%s\\n' "$COMMON"; else exec "$REAL_GIT" "$@"; fi;;
  *) exec "$REAL_GIT" "$@";;
esac
""")
        shim.chmod(0o755)
        self.env.update(PATH=f"{self.base}:{self.env['PATH']}", REAL_GIT=self.git,
                        MAIN=str(main), COMMON=str(main / ".git"), PROJECT=str(self.project))
        self.lock.write_text("rules_path=vendor\n")
        return main

    def test_linked_inherits_only_ignored_valid_main_config(self):
        main = self.simulate_link()
        self.expect(self.source)
        self.assertFalse(self.local.exists())
        (main / ".gitignore").unlink()
        self.expect(self.vendor)
        self.configure(main)
        (main / ".tic-rules.local").write_text(f"rules_dir={self.source}\n")
        self.expect(self.vendor)

    def test_unrelated_repository_cannot_supply_an_override(self):
        self.simulate_link()
        self.env["COMMON"] = str(self.project / ".git")
        self.expect(self.vendor)

    def test_submodule_metadata_record_resolves_to_real_main_root(self):
        main = self.simulate_link()
        subprocess.run([self.git, "-C", str(main), "config", "core.worktree", ".."], check=True)
        self.env["MAIN"] = str(main / ".git")
        self.expect(self.source)

    def test_broken_local_symlink_or_existing_file_blocks_inheritance(self):
        self.simulate_link()
        self.local.symlink_to("missing")
        self.expect(self.vendor)
        self.local.unlink()
        self.local.touch()
        self.expect(self.vendor)

    def test_repeat_global_refresh_preserves_personal_sections(self):
        home = self.base / "home"
        home.mkdir()
        agents = home / "AGENTS.md"
        prefix, suffix = "# 个人偏好\n", "\n\n# 本机资料\n"
        agents.write_text(prefix + "<!-- TIC_CODEX_GLOBAL_BEGIN -->\nold\n<!-- TIC_CODEX_GLOBAL_END -->" + suffix)
        for _ in range(2):
            subprocess.run(["bash", str(TOOLS / "install-codex-global.sh"), "--yes",
                            "--codex-home", str(home)], check=True, capture_output=True)
            text = agents.read_text()
            self.assertEqual(text.split("<!-- TIC_CODEX_GLOBAL_BEGIN -->")[0], prefix)
            self.assertEqual(text.split("<!-- TIC_CODEX_GLOBAL_END -->")[1], suffix)
            self.assertIn("tools/resolve-rules.sh", text)
            self.assertNotIn("## 工作边界", text)
            wrappers = list((home / "skills").glob("tic-*/SKILL.md"))
            self.assertGreaterEqual(len(wrappers), 17)
            for wrapper in wrappers:
                self.assertIn(str(ROOT / "tools/resolve-rules.sh"), wrapper.read_text())

    def test_explain_reports_source_version_and_fallback_reasons(self):
        def explain(cwd=None):
            result = subprocess.run(
                ["bash", str(TOOLS / "resolve-rules.sh"), "--explain", str(cwd or self.project)],
                capture_output=True, text=True, env=self.env,
            )
            fields = dict(line.split("=", 1) for line in result.stdout.splitlines() if "=" in line)
            return result.returncode, fields

        code, fields = explain()
        self.assertEqual(code, 1)
        self.assertEqual(fields["status"], "unresolved")
        self.assertEqual(fields["source_kind"], "none")
        self.assertEqual(fields["fallback_notes"], "no_configured_source")

        self.configure(self.project)
        self.lock.write_text("rules_path=vendor\n")
        (self.source / "VERSION").write_text("0.5.9\n")
        (self.vendor / "VERSION").write_text("0.5.8\n")
        (self.source / "Workflow/dispatch.md").write_text("[release](release.md)\n")
        code, fields = explain()
        self.assertEqual(code, 0)
        self.assertEqual(fields["status"], "resolved")
        self.assertEqual(fields["resolved_dir"], str(self.vendor))
        self.assertEqual(fields["version"], "0.5.8")
        self.assertEqual(fields["source_kind"], "lock_relative")
        self.assertIn("local_override:incomplete_section(release.md)", fields["fallback_notes"])

        (self.source / "Workflow/release.md").write_text("# Release\n")
        code, fields = explain()
        self.assertEqual(code, 0)
        self.assertEqual(fields["resolved_dir"], str(self.source))
        self.assertEqual(fields["version"], "0.5.9")
        self.assertEqual(fields["source_kind"], "local_override")
        self.assertEqual(fields["fallback_notes"], "none")

        bad = subprocess.run(["bash", str(TOOLS / "resolve-rules.sh"), "--unknown-flag", str(self.project)],
                             capture_output=True, text=True, env=self.env)
        self.assertEqual(bad.returncode, 2)

    def test_global_dry_run_creates_no_target_directory_or_files(self):
        for shell, script, flags in (
            ("bash", "install-codex-global.sh", ["--dry-run", "--codex-home"]),
            ("pwsh", "install-codex-global.ps1", ["-DryRun", "-CodexHome"]),
        ):
            if not shutil.which(shell):
                continue
            with self.subTest(shell=shell):
                missing_home = self.base / f"missing-{shell}-home"
                self.assertFalse(missing_home.exists())
                args = [shell] + (["-NoProfile", "-File"] if shell == "pwsh" else [])
                subprocess.run([*args, str(TOOLS / script), *flags, str(missing_home)],
                               check=True, capture_output=True)
                self.assertFalse(missing_home.exists())

                existing_home = self.base / f"existing-{shell}-home"
                existing_home.mkdir()
                (existing_home / "AGENTS.md").write_text("# Personal\n")
                before = {str(p.relative_to(existing_home)): p.read_bytes() for p in existing_home.rglob("*") if p.is_file()}
                subprocess.run([*args, str(TOOLS / script), *flags, str(existing_home)],
                               check=True, capture_output=True)
                after = {str(p.relative_to(existing_home)): p.read_bytes() for p in existing_home.rglob("*") if p.is_file()}
                self.assertEqual(before, after)

    def previous_block(self):
        template = (TOOLS / "fixtures/agents-before-0.5.5.md").read_text()
        return "<!-- TIC_LIGHT_AUTOMATION_BEGIN -->\n" + template.replace("{{TIC_VERSION}}", "0.5.4") + "<!-- TIC_LIGHT_AUTOMATION_END -->"

    def test_project_refresh_preserves_custom_section_line_endings(self):
        for shell, name, args, newline in (
            ("bash", "bootstrap-project.sh", ["--yes"], b"\r\n"),
            ("pwsh", "bootstrap-project.ps1", ["-Yes", "-ProjectRoot"], b"\n"),
        ):
            if not shutil.which(shell):
                continue
            with self.subTest(shell=shell):
                agents = self.project / "AGENTS.md"
                end = b"<!-- TIC_LIGHT_AUTOMATION_END -->"
                suffix = newline + b"# Custom" + newline
                agents.write_bytes(self.previous_block().encode() + suffix)
                subprocess.run([shell, str(TOOLS / name), *args, str(self.project)],
                               check=True, capture_output=True)
                self.assertEqual(agents.read_bytes().split(end)[1], suffix)
                self.assertIn("Workflow/quality-loop.md", agents.read_text())

    def test_project_refresh_keeps_distinct_local_rules(self):
        for name in ("字幕回归", "支付对账"):
            project = self.base / name
            project.mkdir()
            agents = project / "AGENTS.md"
            prefix, suffix = f"# {name}\n", f"\n\n只跑 {name} 用例\n"
            agents.write_text(prefix + self.previous_block() + suffix)
            for _ in range(2):
                subprocess.run(["bash", str(TOOLS / "bootstrap-project.sh"), "--yes", "--force", str(project)],
                               check=True, capture_output=True)
                text = agents.read_text()
                self.assertEqual(text.split("<!-- TIC_LIGHT_AUTOMATION_BEGIN -->")[0], prefix)
                self.assertEqual(text.split("<!-- TIC_LIGHT_AUTOMATION_END -->")[1], suffix)
                self.assertIn("Workflow/dispatch.md", text)
                self.assertIn("Workflow/quality-loop.md", text)
                self.assertNotIn("## 默认协作", text)
                self.assertNotIn(str(ROOT), text)


if __name__ == "__main__":
    unittest.main(verbosity=2)
