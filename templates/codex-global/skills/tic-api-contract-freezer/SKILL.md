---
name: tic-api-contract-freezer
description: Use when the user explicitly invokes the legacy tic-api-contract-freezer name; re-evaluate the canonical contract-handoff activation boundary.
---

# TIC API Contract Freezer Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Prefer `<rules_dir>/Skills/contract-handoff.md`.
3. If missing, read and follow `<rules_dir>/Skills/api-contract-freezer.md`.
4. Do not copy TIC Skills into project-local or global skills.

If the canonical Skill is missing, report the missing rule; do not restore the legacy workflow.
