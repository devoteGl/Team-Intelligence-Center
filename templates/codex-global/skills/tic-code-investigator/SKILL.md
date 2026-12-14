---
name: tic-code-investigator
description: Use when the user asks to map or trace existing code, or when missing project context, architecture boundaries, or implementation facts prevent a grounded coding decision.
---

# TIC Code Investigator Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Read and follow `<rules_dir>/Skills/code-investigator.md`.
3. Do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, perform a lightweight read-only investigation and clearly mark unresolved gaps.
