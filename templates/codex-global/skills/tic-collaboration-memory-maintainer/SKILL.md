---
name: tic-collaboration-memory-maintainer
description: Use when the user explicitly requests collaboration-memory extraction, review, promotion, reconciliation, audit, or deprecation. Read-only project-memory lookup does not require this capability.
---

# TIC Collaboration Memory Maintainer Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:

1. {{TIC_RESOLVE}}
2. Read `<rules_dir>/Workflow/core.md` section 4.1, then read and follow
   `<rules_dir>/Skills/collaboration-memory-maintainer.md`.
3. Do not read other tasks or chats without explicit user authorization.
4. Read project `AGENTS.md`, `ai-harness/project-adapter.md`, shared memory,
   and local profile only as required by the selected mode.
5. Never copy raw conversations, secrets, PII, or private task transcripts
   into committed assets.
6. Do not copy TIC Skills into project-local or global skills.

If the canonical Skill is missing, do not promote inferred memories. Produce a
candidate summary in the current task with evidence and sensitivity labels and
report the missing rule. Any write still requires explicit authorization.
