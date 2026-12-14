---
name: tic-git-flow-operator
description: Use when executing or resuming a release or hotfix involving Git, or when the user requests branch, merge, tag, push, back-merge or Git operation planning.
---

# TIC Git Flow Operator Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
   For actual releases, follow `<rules_dir>/Workflow/release.md` from remote refresh through verified back-merge. Resume from live evidence.
2. Read and follow `<rules_dir>/Skills/git-flow-operator.md` and `<rules_dir>/Global-Rules/git-rules.md`. Apply the project’s commit classification and body requirements.
3. Treat explicit authorization in the current task as sufficient when the remote, refs, version, and impact resolve uniquely; ask again only for ambiguity or expanded scope.
4. Check candidate completeness and temporary-branch closeout against the applicable Git rules. Record authorized cleanup or retention and deployment outcomes separately.
5. After any release/hotfix tag, keep the operation open until the project-required back-merge or closeout evidence, or an explicit user deferral/waiver, is recorded.

If the target TIC Skill is missing, do not perform unresolved Git writes. Report the known authorization, exact refs, remote freshness, ambiguity, and the smallest decision still needed.
