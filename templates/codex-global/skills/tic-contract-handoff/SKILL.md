---
name: tic-contract-handoff
description: Use when a shared contract crosses implementation boundaries and independent consumers need compatible semantics, versioning, or migration decisions.
---

# TIC Contract Handoff Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Prefer `<rules_dir>/Skills/contract-handoff.md`.
3. If missing, fall back to `<rules_dir>/Skills/api-contract-freezer.md` and `<rules_dir>/Skills/fe-be-handoff.md`.
4. Do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, report the missing rule and return only the contract facts already known; do not infer a mandatory handoff.
