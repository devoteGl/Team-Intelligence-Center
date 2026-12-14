---
name: tic-shared-domain-arbiter
description: Use when concurrent owners have a real ownership or solution conflict while modifying the same shared domain.
---

# TIC Shared Domain Arbiter Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Prefer `<rules_dir>/Skills/shared-domain-arbiter.md`.
3. If missing, fall back to `<rules_dir>/Skills/conflict-arbiter.md`.
4. Do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, report the missing rule and unresolved ownership conflict; do not infer an arbitration decision.
