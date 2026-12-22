"""Verify refresh defaults in disposable projects, never in personal Codex home."""

from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parent


class Update(unittest.TestCase):
    def run_update(self, shell):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            pkg = root / "rules"
            project = root / "target"
            project.mkdir()
            shutil.copytree(TOOLS.parent, pkg, ignore=shutil.ignore_patterns(".git", "node_modules"))
            # Avoid recursively running validate-pack from inside this fixture.
            (pkg / "tools/validate-pack.sh").write_text("exit 0\n")
            env = dict(
                os.environ,
                HOME=temp,
                CODEX_HOME=str(root / "home"),
                POWERSHELL_TELEMETRY_OPTOUT="1",
                GIT_CONFIG_GLOBAL=os.devnull,
                GIT_CONFIG_NOSYSTEM="1",
            )

            def invoke(*args):
                p = subprocess.run(args, cwd=project, env=env, capture_output=True, text=True, timeout=40)
                self.assertEqual(p.returncode, 0, p.stdout[-260:] + p.stderr[-650:])
                return p.stdout

            invoke("git", "init", "-q")
            invoke("git", "init", "-q", str(pkg))
            harness = project / "ai-harness"
            (harness / "memory").mkdir(parents=True)
            for p in [
                project / "AGENTS.md",
                harness / "project-adapter.md",
                harness / "memory/project-context.md",
            ]:
                p.write_text("my project " + p.name + "\n")
            invoke(
                "bash",
                str(pkg / "tools/bootstrap-project.sh"),
                "--yes",
                "--rules-dir",
                str(pkg),
                str(project),
            )
            agents = project / "AGENTS.md"
            lock = project / ".tic-rules.lock"
            version = (pkg / "VERSION").read_text().strip()
            for p in (agents, lock):
                p.write_text(p.read_text().replace(version, "0.5.6"))
            policy = harness / "release-lifecycle.json"
            policy.write_text('{"local":"keep"}')
            if shell == "bash":
                command = [
                    "bash",
                    str(pkg / "tools/update.sh"),
                    "--codex-home",
                    str(root / "home"),
                    "--no-pull",
                    "--project",
                    str(project),
                ]
                refresh = "--refresh-entry"
            else:
                command = [
                    "pwsh",
                    "-NoProfile",
                    "-NonInteractive",
                    "-File",
                    str(pkg / "tools/update.ps1"),
                    "-CodexHome",
                    str(root / "home"),
                    "-NoPull",
                    "-ProjectRoot",
                    str(project),
                ]
                refresh = "-RefreshEntry"

            def snapshot():
                return {
                    str(p): p.read_bytes()
                    for p in project.rglob("*")
                    if p.is_file() and ".git" not in p.parts
                }

            (root / "home").mkdir(exist_ok=True)
            personal = root / "home/AGENTS.md"
            personal.write_text("personal global rules\n")
            before = snapshot()
            self.assertIn("Preserving connected project entry", invoke(*command))
            self.assertEqual(before, snapshot())
            invoke(*command, refresh)
            self.assertIn("personal global rules", personal.read_text())
            self.assertEqual(personal.read_text().count("TIC_CODEX_GLOBAL_BEGIN"), 1)
            self.assertIn(version, agents.read_text())
            self.assertIn(version, lock.read_text())
            self.assertEqual(policy.read_bytes(), before[str(policy)])
            self.assertIn("my project AGENTS.md", agents.read_text())
            for p in [harness / "project-adapter.md", harness / "memory/project-context.md"]:
                self.assertEqual(p.read_bytes(), before[str(p)])

    def test_shell(self):
        self.run_update("bash")

    @unittest.skipUnless(shutil.which("pwsh"), "PowerShell unavailable")
    def test_powershell(self):
        self.run_update("pwsh")


if __name__ == "__main__":
    unittest.main(verbosity=2)
