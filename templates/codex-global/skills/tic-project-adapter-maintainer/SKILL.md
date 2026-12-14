---
name: tic-project-adapter-maintainer
description: Use when the user requests project-adapter maintenance, when project context needed for coding is missing or stale, or when authorized work changes module boundaries, repository relations, entrypoints, or verification commands.
---

# TIC Project Adapter Maintainer Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Read and follow `<rules_dir>/Skills/project-adapter-maintainer.md`.
3. Preserve existing non-placeholder content and unknown custom sections by default.
4. When migrating `verification.e2e`, derive runner, commands, environment, auth, data, cleanup, journeys, and evidence roots only from project evidence; never store secrets or personal absolute paths.
5. Do not automatically invoke related capabilities; do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, perform a read-only audit and do not replace an existing adapter with a generated template.
