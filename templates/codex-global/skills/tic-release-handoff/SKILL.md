---
name: tic-release-handoff
description: Use when executing or resuming an actual release, deployment or hotfix, or when a release consumer needs verification, monitoring, recovery or handoff information.
---

# TIC Release Handoff Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
   For actual releases, follow `<rules_dir>/Workflow/release.md` even if the same agent performs deployment. Handoff alone never authorizes deployment.
2. Prefer `<rules_dir>/Skills/release-handoff.md`.
3. If missing, fall back to `<rules_dir>/Skills/release-ops-handoff.md` for single-change handoff or `<rules_dir>/Skills/release-train-handoff.md` for release-train handoff.
4. Do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, report the missing rule and provide only consumer-requested release facts backed by current evidence.
