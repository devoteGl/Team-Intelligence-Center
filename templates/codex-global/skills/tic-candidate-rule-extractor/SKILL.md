---
name: tic-candidate-rule-extractor
description: Use when the user explicitly requests candidate business-rule extraction from traceable evidence without promoting candidates to formal rules.
---

# TIC Candidate Rule Extractor Wrapper

This is a Codex global wrapper for Team-Intelligence-Center.

When invoked:
1. {{TIC_RESOLVE}}
2. Read and follow `<rules_dir>/Skills/candidate-rule-extractor.md`.
3. Do not automatically invoke code investigation or any related capability.
4. Do not copy TIC Skills into project-local or global skills.

If the target TIC Skill is missing, extract only candidate rules with source evidence and confidence labels; never promote inferred rules automatically.
