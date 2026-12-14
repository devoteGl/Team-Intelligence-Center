---
name: tic-release-ops-handoff
description: Use when the user explicitly invokes the legacy tic-release-ops-handoff name; re-evaluate the canonical release-handoff activation boundary.
---

# TIC Release Ops Handoff Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Prefer `<rules_dir>/Skills/release-handoff.md`.
3. If missing, read and follow `<rules_dir>/Skills/release-ops-handoff.md`.
4. Do not copy TIC Skills into project-local or global skills.

If the canonical Skill is missing, report the missing rule; do not restore the legacy release template.
