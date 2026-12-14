---
name: tic-post-dev-prd-sync
description: Use when product maintainers need to sync preapproved delivered behavior into an existing PRD or surface unapproved specification drift.
---

# TIC Post Dev PRD Sync Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Read and follow `<rules_dir>/Skills/post-dev-prd-sync.md`.
3. Do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, report that and return only a consumer-scoped draft based on currently available delivery evidence; do not invent artifact roots, create an initial product baseline, or promote inferred rules.
