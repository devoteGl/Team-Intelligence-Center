#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PACKAGE_ROOT"

failures=0
warnings=0

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  failures=$((failures + 1))
}

pass() {
  printf 'PASS: %s\n' "$1"
}

warn() {
  printf 'WARN: %s\n' "$1" >&2
  warnings=$((warnings + 1))
}

sha256_file() {
  local target="$1"
  if command -v shasum >/dev/null 2>&1; then
    sed 's/\r$//' "$target" | shasum -a 256 | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sed 's/\r$//' "$target" | sha256sum | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    sed 's/\r$//' "$target" | openssl dgst -sha256 | awk '{print $NF}'
  else
    return 1
  fi
}

require_file() {
  if [ -f "$1" ]; then
    pass "file exists: $1"
  else
    fail "missing file: $1"
  fi
}

require_dir() {
  if [ -d "$1" ]; then
    pass "dir exists: $1"
  else
    fail "missing dir: $1"
  fi
}

require_file VERSION
require_file manifest.json
require_file README.md
require_file USAGE.md
require_file CHANGELOG.md
require_file LICENSE
require_file CONTRIBUTING.md
require_file SECURITY.md
require_file .github/PULL_REQUEST_TEMPLATE.md
require_file .github/ISSUE_TEMPLATE/bug_report.yml
require_file .github/ISSUE_TEMPLATE/feature_request.yml
require_file .github/ISSUE_TEMPLATE/config.yml
require_file Global-Rules/coding-rules.md
require_file Global-Rules/git-rules.md
require_file Prompts/ai-prd-generator.rules.md
require_file Prompts/ai-prd-editor.rules.md
require_file Skills/prd-author.md
require_file Skills/prd-review-checklist.md
require_file Skills/post-dev-prd-sync.md
require_file templates/codex-global/skills/tic-prd-author/SKILL.md
require_file templates/codex-global/skills/tic-prd-review/SKILL.md
require_file templates/codex-global/skills/tic-post-dev-prd-sync/SKILL.md
require_dir Workflow
require_file Workflow/core.md
require_file Workflow/dispatch.md
require_file Workflow/quality-loop.md
require_file Design/design-methods.md
require_file Design/delivery-tooling.md
require_file templates/ai-harness/engineering-baseline.md
require_file tools/managed-template-history.sha256
require_file tools/delivery-checks/gate.mjs
require_file tools/delivery-checks/loop.mjs
require_file tools/delivery-checks/schemas.json
require_file tools/delivery-checks/turn-delivery.mjs
require_file tools/delivery-checks/codex.mjs
require_file tools/delivery-checks/antigravity.mjs
require_file tools/delivery-checks/goals.mjs
require_file tools/delivery-checks/goals.test.mjs
require_file tools/delivery-checks/install-codex.mjs
require_file tools/delivery-checks/install-antigravity.mjs
require_file docs/releases/0.5.15/README.md
require_file docs/releases/0.5.15/evidence.md
require_file docs/releases/0.5.14/README.md
require_file docs/releases/0.5.14/evidence.md
require_file docs/releases/0.5.13/README.md
require_file docs/releases/0.5.13/evidence.md
require_file docs/releases/0.5.12/README.md
require_file docs/releases/0.5.12/evidence.md
require_file docs/releases/0.5.11/README.md
require_file docs/releases/0.5.11/evidence.md
require_file docs/releases/0.5.10/README.md
require_file docs/releases/0.5.10/evidence.md
require_file docs/releases/0.5.9/README.md
require_file docs/releases/0.5.9/evidence.md
require_file docs/releases/0.5.8/README.md
require_file docs/releases/0.5.8/evidence.md
require_file tools/release_lifecycle.py
require_file tools/release_finish.py
require_file tools/merge_closeout.py
require_file tools/test-worktree-closeout.py
require_file tools/test-release-lifecycle.py
require_file tools/test-connected-update.py
require_file docs/release-lifecycle.md
require_file docs/releases/0.5.7/README.md
require_file docs/releases/0.5.7/evidence.md

require_file docs/releases/0.5.6/README.md
require_file docs/releases/0.5.6/evidence.md
require_file docs/releases/0.5.5/README.md
require_file docs/releases/0.5.5/evidence.md
require_file Workflow/release.md
require_file tools/release-check.py
require_file tools/test-release-check.py
require_file Workflow/capability-schema.md
require_file Workflow/scenarios.json
require_file Workflow/artifacts.md
require_file templates/openspec/config-fragment.yaml
require_file templates/openspec/schemas/tic-prd-sdd-tdd/schema.yaml
require_file tools/test-development-chain.py
require_dir Skills
require_dir Design
require_file templates/AGENTS.md
require_file templates/docs/ai-rules-usage.md
require_file templates/ai-harness/project-adapter.md
require_file templates/ai-harness/agent-session-protocol.md
require_file templates/tool-rules/cursorrules.md
require_file templates/tool-rules/windsurfrules.md
require_file templates/tool-rules/rules/team-intelligence-center.md
require_file templates/codex-global/AGENTS.md
require_file templates/codex-global/resolve.md
require_file tools/resolve-rules.sh
require_file tools/test-rule-discovery.py
require_file docs/automation.md
require_file docs/sdd/tic-0.2.0-codex-gpt56.md
require_file docs/sdd/tic-0.2.1-project-adapter-preservation.md
require_file docs/sdd/tic-0.2.2-bash32-update.md
require_file docs/sdd/tic-0.3.0-e2e-verification-standardization.md
require_file docs/sdd/tic-0.5.0-workflow-core-redesign.md
require_file docs/sdd/tic-0.5.0-collaboration-intelligence-loop.md
require_file docs/sdd/tic-0.5.1-native-workflow-convergence.md
require_file docs/sdd/tic-0.5.2-skill-capability-convergence.md
require_file docs/sdd/tic-0.5.3-product-baseline-prd-workflow.md
require_file docs/sdd/tic-0.5.3-git-workflow-standardization.md
require_file docs/releases/0.1.0/README.md
require_file docs/releases/0.2.0/README.md
require_file docs/releases/0.2.1/README.md
require_file docs/releases/0.2.1/evidence.md
require_file docs/releases/0.2.2/README.md
require_file docs/releases/0.2.2/evidence.md
require_file docs/releases/0.2.2/changes/bash32-update/README.md
require_file docs/releases/0.3.0/README.md
require_file docs/releases/0.3.0/evidence.md
require_file docs/releases/0.3.0/changes/e2e-verification-standardization/README.md
require_file docs/releases/0.5.0/README.md
require_file docs/releases/0.5.0/evidence.md
require_file docs/releases/0.5.0/changes/collaboration-intelligence-loop/README.md
require_file docs/releases/0.5.1/README.md
require_file docs/releases/0.5.1/evidence.md
require_file docs/releases/0.5.2/README.md
require_file docs/releases/0.5.2/evidence.md
require_file docs/releases/0.5.3/README.md
require_file docs/releases/0.5.3/evidence.md
require_file docs/releases/0.5.4/README.md
require_file docs/releases/0.5.4/evidence.md
require_file docs/test-evidence/tic-0.2.0/README.md
require_file docs/test-evidence/tic-0.2.1/README.md
require_file docs/test-evidence/tic-0.2.2/README.md
require_file docs/test-evidence/tic-0.3.0/README.md
require_file docs/test-evidence/tic-0.5.0/README.md
require_file docs/test-evidence/tic-0.5.1/README.md
require_file docs/test-evidence/tic-0.5.2/README.md
require_file docs/test-evidence/tic-0.5.3/README.md
require_file docs/walkthroughs/tic-0.2.1-project-adapter-preservation.md
require_file docs/walkthroughs/tic-0.2.2-bash32-update.md
require_file docs/walkthroughs/tic-0.3.0-e2e-verification-standardization.md
require_file docs/walkthroughs/tic-0.5.0-collaboration-intelligence-loop.md
require_file docs/walkthroughs/tic-0.5.1-native-workflow-convergence.md
require_file docs/walkthroughs/tic-0.5.2-skill-capability-convergence.md
require_file docs/walkthroughs/tic-0.5.3-product-baseline-prd-workflow.md
require_file Skills/project-adapter-maintainer.md
require_file templates/codex-global/skills/tic-project-adapter-maintainer/SKILL.md
require_file Skills/e2e-verification.md
require_file templates/codex-global/skills/tic-e2e-verification/SKILL.md
require_file Skills/collaboration-memory-maintainer.md
require_file templates/codex-global/skills/tic-collaboration-memory-maintainer/SKILL.md
require_file templates/ai-harness/memory/README.md
require_file templates/ai-harness/memory/design-principles.md
require_file templates/ai-harness/memory/project-goals.md
require_file templates/ai-harness/memory/project-context.md
require_file templates/ai-harness/memory/decision-log.md
require_file templates/ai-harness/memory/runbooks.md
require_file templates/ai-harness/memory/team-collaboration.md
require_file templates/tic-local/collaboration-profile.md
require_file templates/tic-local/memory-candidates.md
require_file tools/bootstrap-project.ps1
require_file tools/bootstrap-project.sh
require_file tools/codegraph-helper.ps1
require_file tools/codegraph-helper.sh
require_file tools/git-advice.ps1
require_file tools/git-advice.sh
require_file tools/install-codex-global.ps1
require_file tools/install-codex-global.sh
require_file tools/install.ps1
require_file tools/install.sh
require_file tools/legacy-tic-skill-bundles.sha256
require_file tools/update.ps1
require_file tools/update.sh
require_file tools/validate-branch-name.ps1
require_file tools/validate-branch-name.sh
require_file tools/validate-commit-msg.ps1
require_file tools/validate-commit-msg.sh
require_file tools/validate-pack.sh

if bash tools/validate-branch-name.sh feature/settlement-batch-approval >/dev/null &&
   bash tools/validate-branch-name.sh release/0.5.3 >/dev/null &&
   bash tools/validate-branch-name.sh release/4.4.405 >/dev/null &&
   ! bash tools/validate-branch-name.sh release/0.5 >/dev/null 2>&1 &&
   ! bash tools/validate-branch-name.sh feature/20261214 >/dev/null 2>&1 &&
   ! bash tools/validate-branch-name.sh feature/2026-12-14 >/dev/null 2>&1 &&
   ! bash tools/validate-branch-name.sh feature/project >/dev/null 2>&1 &&
   ! bash tools/validate-branch-name.sh feature/运营人员 >/dev/null 2>&1; then
  pass "Git branch validator enforces tic-gitflow-v1"
else
  fail "Git branch validator must accept concrete type branches and reject generic or non-ASCII names"
fi

if bash tools/validate-commit-msg.sh --message \
     'feat(settlement): 增加结算批次审批' >/dev/null &&
   ! bash tools/validate-commit-msg.sh --message \
     'feat: 发布财务平台首期完整基线' >/dev/null 2>&1 &&
   ! bash tools/validate-commit-msg.sh --message \
     'feat(project): 发布财务平台首期完整基线' >/dev/null 2>&1 &&
   ! bash tools/validate-commit-msg.sh --message \
     'fix(vip): expire pending orders by payment channel' >/dev/null 2>&1; then
  pass "Git commit validator enforces scoped Chinese Conventional Commits"
else
  fail "Git commit validator must reject missing/generic scopes and English subjects"
fi

crlf_manifest_fixture="$(mktemp)"
printf '%s\r\n' \
  'interface:' \
  '  display_name: "Release Train Handoff"' \
  '  short_description: "全量多项目发版总控与交付包生成"' \
  '  default_prompt: "Use $release-train-handoff to create a Chinese release train handoff package for a full or multi-project release."' \
  > "$crlf_manifest_fixture"
crlf_expected_hash="$(awk -F'|' \
  '$1 == "release-train-handoff" && $4 == "agents/openai.yaml" { print $3 }' \
  tools/legacy-tic-skill-bundles.sha256)"
if crlf_actual_hash="$(sha256_file "$crlf_manifest_fixture")" &&
   [ -n "$crlf_expected_hash" ] &&
   [ "$crlf_actual_hash" = "$crlf_expected_hash" ]; then
  pass "legacy production manifest hashes normalize CRLF text to LF"
else
  fail "legacy production manifest hashes must normalize CRLF text to LF"
fi
rm -f "$crlf_manifest_fixture"

version_file="$(tr -d '[:space:]' < VERSION 2>/dev/null || true)"
version_manifest="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' manifest.json | head -1)"

if [ -n "$version_file" ] && [ "$version_file" = "$version_manifest" ]; then
  pass "VERSION matches manifest.json ($version_file)"
else
  fail "VERSION ($version_file) does not match manifest.json ($version_manifest)"
fi

if [ -f Workflow/core.md ] &&
   grep -q '`outcome`' Workflow/core.md &&
   grep -q '`boundaries`' Workflow/core.md &&
   grep -q '`done`' Workflow/core.md &&
   grep -q '`verification`' Workflow/core.md &&
   grep -q '`authority`' Workflow/core.md &&
   grep -q '`planning_depth`' Workflow/core.md &&
   grep -q '`execution_authority`' Workflow/core.md &&
   grep -q '`verification_scope`' Workflow/core.md &&
   grep -q '`review_level`' Workflow/core.md &&
   grep -q '`fact_persistence`' Workflow/core.md &&
   ! grep -Eq '三种执行模式|所有任务从 `direct` 开始' Workflow/core.md; then
  pass "workflow core separates task contract, planning, authority, verification, review, and persistence"
else
  fail "workflow core must use the five independent decision dimensions"
fi

if [ -f Workflow/dispatch.md ] &&
   grep -q '唯一入口' Workflow/dispatch.md &&
   grep -q '三取一任务路由' Workflow/dispatch.md &&
   grep -q 'quick' Workflow/dispatch.md &&
   grep -q 'standard' Workflow/dispatch.md &&
   grep -q 'protected' Workflow/dispatch.md &&
   grep -q 'execution_authority' Workflow/dispatch.md &&
   grep -q 'verification_scope' Workflow/dispatch.md &&
   grep -q 'Skill 速查' Workflow/dispatch.md &&
   grep -q '深水区触发条件' Workflow/dispatch.md; then
  pass "dispatch.md provides the agent entry point with routing, dimensions, and skill index"
else
  fail "dispatch.md must be the agent entry point with task routing and decision dimensions"
fi

scenario_block() {
  awk -v target="\"id\": \"$1\"" '
    /"id"[[:space:]]*:/ {
      if (printing) {
        exit
      }
      if (index($0, target) > 0) {
        printing = 1
      }
    }
    printing {
      print
    }
  ' Workflow/scenarios.json
}

scenario_matches() {
  local scenario_content
  local expected_pattern
  scenario_content="$(scenario_block "$1")"
  shift
  for expected_pattern in "$@"; do
    if ! printf '%s\n' "$scenario_content" | grep -q "$expected_pattern"; then
      return 1
    fi
  done
}

if scenario_matches coding-context-missing '"context_action": "repair-index"' '"implementation_allowed": false' &&
   scenario_matches coding-context-current '"context_action": "reuse-verified-context"' '"implementation_allowed": true' &&
   scenario_matches implementation-placement-conflict '"design_action": "correct-placement"' '"implementation_allowed": false' &&
   scenario_matches sample-does-not-close-parent '"parent_acceptance_complete": false' &&
   scenario_matches handoff-draft-only '"handoff_state": "prepared"' '"integration_allowed": false' &&
   scenario_matches acked-contract-runtime-pending '"additional_confirmation": false' '"integration_allowed": false' '"independent_work_allowed": true' &&
   scenario_matches golden-expected-from-implementation '"verification_reliable": false' &&
   scenario_matches runtime-feature-disabled '"runtime_ready": false' '"deployment_allowed": false' &&
   scenario_matches verified-structure-sync '"sync_action": "update-existing-index"' &&
   scenario_matches unapproved-product-drift '"promotion_allowed": false'; then
  pass "project-to-delivery fixtures cover context, placement, acceptance, handoff, samples, runtime, and factual sync"
else
  fail "project-to-delivery fixtures must distinguish evidence-backed progress from missing context or approval"
fi

if grep -q '编码前按.*§1.2' Workflow/dispatch.md &&
   grep -q '方案落位与影响分析' Workflow/core.md &&
   grep -q '项目上下文索引' Skills/project-adapter-maintainer.md &&
   grep -q 'discovery-required' tools/bootstrap-project.sh &&
   grep -q 'discovery-required' tools/bootstrap-project.ps1 &&
   grep -q 'discovery-required' templates/ai-harness/project-adapter.md; then
  pass "coding entrypoints require project context and bootstrap placeholders do not claim structural readiness"
else
  fail "project context must be read before coding and placeholders must remain discovery-required"
fi

if scenario_matches local-bug-fix \
     '"planning_depth": "inline"' '"execution_authority": "autonomous"' \
     '"verification_scope": "targeted"' '"review_level": "self"' \
     '"fact_persistence": "task-context"' '"checkpoint": false' &&
   scenario_matches large-local-refactor \
     '"planning_depth": "living"' '"execution_authority": "autonomous"' \
     '"verification_scope": "integration"' '"review_level": "independent"' &&
   scenario_matches shared-api-change \
     '"planning_depth": "brief"' '"execution_authority": "autonomous"' \
     '"verification_scope": "integration"' '"review_level": "independent"' \
     '"fact_persistence": "openspec"' &&
   scenario_matches key-user-journey \
     '"verification_scope": "e2e"' '"review_level": "self"' &&
   scenario_matches production-migration \
     '"planning_depth": "living"' '"execution_authority": "confirmation-required"' \
     '"verification_scope": "operational"' '"review_level": "independent"' \
     '"checkpoint": true' &&
   scenario_matches collaboration-memory-candidate \
     '"fact_persistence": "local-candidate"' '"checkpoint": false' &&
   scenario_matches release-branch-push \
     '"execution_authority": "confirmation-required"' \
     '"review_level": "independent"' '"checkpoint": true' &&
   scenario_matches greenfield-product-without-baseline \
     '"planning_depth": "living"' '"review_level": "user-decision"' \
     '"fact_persistence": "prd"' '"checkpoint": true' \
     '"implementation_allowed": false' \
     '"capabilities": \["prd-author", "prd-review-checklist"\]' &&
   scenario_matches confirmed-product-baseline \
     '"planning_depth": "living"' '"checkpoint": false' \
     '"implementation_allowed": true' &&
   scenario_matches local-ui-bug-with-stable-product \
     '"planning_depth": "inline"' '"fact_persistence": "task-context"' \
     '"capabilities": \[\]' &&
   scenario_matches post-dev-spec-drift \
     '"review_level": "user-decision"' '"checkpoint": true' \
     '"promotion_allowed": false' \
     '"capabilities": \["post-dev-prd-sync"\]' &&
   ! grep -Eq '"mode"[[:space:]]*:' Workflow/scenarios.json; then
  pass "workflow scenarios keep planning, authority, verification, review, and persistence independent"
else
  fail "workflow scenarios must exercise the five independent decision dimensions"
fi

if grep -q 'TIC 标记区外' templates/AGENTS.md &&
   grep -q 'ai-harness/project-adapter.md' templates/AGENTS.md &&
   grep -q 'Workflow/dispatch.md' templates/AGENTS.md &&
   grep -q 'Workflow/dispatch.md' templates/codex-global/AGENTS.md &&
   grep -q 'Superpowers.*外部方法' Workflow/core.md &&
   grep -q 'OpenSpec.*长期规格' Workflow/core.md &&
   grep -q 'Workflow/quality-loop.md' templates/AGENTS.md &&
   ! grep -Eq 'core.md.*§|quality-loop.md' templates/codex-global/AGENTS.md &&
   ! grep -Eq 'risk_floor|Skill DAG|single adaptive workflow|新任务最多检索|Intake 最多|Closeout|^## (默认协作|工作边界)|Superpowers|OpenSpec|Skills/' \
     templates/AGENTS.md templates/codex-global/AGENTS.md; then
  pass "entrypoints preserve project ownership and delegate workflow to dispatch"
else
  fail "entrypoints must refer to project context and dispatch without duplicating workflow"
fi

if grep -q 'Apache License' LICENSE &&
   grep -q '"license"[[:space:]]*:[[:space:]]*"Apache-2.0"' manifest.json &&
   grep -q '"release_status"[[:space:]]*:[[:space:]]*"public_preview"' manifest.json; then
  pass "open source metadata is declared"
else
  fail "missing Apache-2.0 license or public preview metadata"
fi

private_scan="$(mktemp)"
# Python bytecode embeds the build path. It must never enter the package.
if [ -n "$(git ls-files -- '*.pyc' 2>/dev/null || true)" ]; then
  fail "tracked Python bytecode in package"
fi
grep -R --exclude='*.cpython-*.pyc' -nE '(ycbl|xadazhihui|NexusAI|https://github.com/<owner>|https://your-repo|https://github.com/YOUR_ORG|YOUR_ORG|/Users/ctrlc|Downloads/dczd)' \
  README.md USAGE.md docs Design Skills Workflow templates Global-Rules Prompts tools manifest.json CONTRIBUTING.md SECURITY.md .github 2>/dev/null |
  grep -v '^tools/validate-pack.sh:' > "$private_scan" || true
if [ -s "$private_scan" ]; then
  fail "private or placeholder source references remain: $(head -5 "$private_scan" | tr '\n' '; ')"
else
  pass "no private source references in distributable files"
fi
rm -f "$private_scan"

template_stack_scan="$(mktemp)"
grep -R -nE '(go-zero|Unibest|Admin Template|admin-template|项目模板组合|技术栈示例|模板组合|组织推荐模板|推荐模板|业务工程模板)' \
  README.md USAGE.md docs Design Skills templates Global-Rules Prompts manifest.json CONTRIBUTING.md SECURITY.md .github 2>/dev/null > "$template_stack_scan" || true
if [ -s "$template_stack_scan" ]; then
  fail "business stack template references remain: $(head -5 "$template_stack_scan" | tr '\n' '; ')"
else
  pass "no business stack template bundle references in distributable docs"
fi
rm -f "$template_stack_scan"

published_version="$(sed -n 's/.*"published_version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' manifest.json)"
if grep -Fq "当前已发布版本为 \`$published_version\`" README.md &&
   grep -Fq "\`$version_file\`" README.md &&
   grep -q '0.1.0.*0.2.0.*0.2.1' README.md &&
   grep -q '`0.2.2`、`0.3.0`、`0.5.0`、`0.5.1`、`0.5.2`、`0.5.3`、`0.5.4`、`0.5.5` 已归档' README.md &&
   grep -q '"previous_version_archive"[[:space:]]*:[[:space:]]*"docs/releases/0.5.14"' manifest.json &&
   [ ! -e docs/releases/0.4.0 ] &&
   [ ! -e docs/test-evidence/tic-0.4.0 ] &&
   grep -q 'd8fe814ad633bd06d6ead7815ad8f7d6d3db5324' docs/releases/0.1.0/README.md; then
  pass "current and archived release records are declared"
else
  fail "README and release archive must identify the current version and preserve earlier releases"
fi

skill_count="$(find Skills -maxdepth 1 -type f -name '*.md' | wc -l | tr -d '[:space:]')"
if [ "$skill_count" -ge 24 ]; then
  pass "skill count >= 24 ($skill_count)"
else
  fail "expected at least 24 skill files, found $skill_count"
fi

if grep -q '确认产品基线前' Workflow/core.md &&
   grep -q '可逆技术探针' Workflow/core.md &&
   grep -q '角色、主旅程、信息架构和关键状态' Workflow/core.md &&
   grep -q '新产品/重大旅程缺少基线' Workflow/dispatch.md &&
   grep -q 'Skills/prd-author.md' Workflow/dispatch.md &&
   grep -q '只拆调查、PRD、原型' Skills/task-decomposer.md &&
   grep -q 'product_baseline:' Skills/tic-workflow-orchestrator.md; then
  pass "greenfield product work requires a confirmed product and UI baseline before durable implementation"
else
  fail "greenfield product work must stop durable implementation until product and UI baselines are confirmed"
fi

if grep -q '^status: canonical$' Skills/prd-author.md &&
   grep -q '大型新产品' Skills/prd-author.md &&
   grep -q 'Prompts/ai-prd-generator.rules.md' Skills/prd-author.md &&
   grep -q '保持 `DRAFT`' Skills/prd-author.md &&
   grep -q '规格漂移' Skills/post-dev-prd-sync.md &&
   grep -q '不得用已交付代码反向改写产品意图' Skills/post-dev-prd-sync.md &&
   grep -q '产品基线' Skills/prd-review-checklist.md; then
  pass "PRD authoring, review, and post-development sync have distinct non-destructive contracts"
else
  fail "PRD authoring, review, and post-development sync must remain distinct and fail closed on drift"
fi

if grep -q '按需求形状选择章节' Prompts/ai-prd-generator.rules.md &&
   grep -q '用户旅程' Prompts/ai-prd-generator.rules.md &&
   grep -q '界面状态' Prompts/ai-prd-generator.rules.md &&
   grep -q '验收标准' Prompts/ai-prd-generator.rules.md &&
   ! grep -q '100% 遵循' Prompts/ai-prd-generator.rules.md &&
   ! grep -q '自动生成前后端任务清单' Prompts/ai-prd-generator.rules.md; then
  pass "PRD prompt is outcome-led, UI-aware, and avoids rigid implementation decomposition"
else
  fail "PRD prompt must define product outcomes and UI behavior without rigid FE/BE decomposition"
fi

if [ ! -e Skills/sdd-writer.md ] &&
   [ ! -e Skills/tdd-operator.md ] &&
   [ ! -d templates/codex-global/skills/tic-sdd-writer ] &&
   [ ! -d templates/codex-global/skills/tic-tdd-operator ]; then
  pass "SDD/TDD stays workflow semantics, not standalone skill chain"
else
  fail "do not add standalone sdd-writer/tdd-operator skills that bypass OpenSpec or Superpowers"
fi

while IFS= read -r skill_file; do
  if grep -q '^# ' "$skill_file" && grep -q '^## 技能用途' "$skill_file"; then
    pass "skill structure: $skill_file"
  else
    fail "skill missing title or 技能用途 section: $skill_file"
  fi

  skill_header="$(sed -n '1,52p' "$skill_file")"
  if printf '%s\n' "$skill_header" | grep -q '^schema: tic_capability.v1$' &&
     printf '%s\n' "$skill_header" | grep -q '^id: ' &&
     printf '%s\n' "$skill_header" | grep -q '^status: ' &&
     printf '%s\n' "$skill_header" | grep -q '^category: ' &&
     printf '%s\n' "$skill_header" | grep -q '^activation:$' &&
     printf '%s\n' "$skill_header" | grep -q '^  when:$' &&
     printf '%s\n' "$skill_header" | grep -q '^  not_when:$' &&
     printf '%s\n' "$skill_header" | grep -q '^side_effects: ' &&
     printf '%s\n' "$skill_header" | grep -q '^artifacts:$' &&
     printf '%s\n' "$skill_header" | grep -q '^  default: ' &&
     printf '%s\n' "$skill_header" | grep -q '^  when_needed:' &&
     printf '%s\n' "$skill_header" | grep -q '^requires:' &&
     printf '%s\n' "$skill_header" | grep -q '^related:' &&
     ! printf '%s\n' "$skill_header" | grep -q '^risk_min: ' &&
     ! printf '%s\n' "$skill_header" | grep -q '^delegates_to:'; then
    pass "capability contract: $skill_file"
  else
    fail "skill missing tic_capability.v1 contract fields or retains workflow routing: $skill_file"
  fi
done < <(find Skills -maxdepth 1 -type f -name '*.md' | sort)

orchestrator_lines="$(wc -l < Skills/tic-workflow-orchestrator.md | tr -d '[:space:]')"
orchestrator_max_lines=240
if [ "$orchestrator_lines" -le "$orchestrator_max_lines" ] &&
   grep -q '^status: compatibility$' Skills/tic-workflow-orchestrator.md &&
   grep -q '普通任务可以在授权范围内直接调查、修改和验证' Skills/tic-workflow-orchestrator.md &&
   grep -q 'Workflow/core.md' Skills/tic-workflow-orchestrator.md &&
   grep -q '能力不得自动级联另一个能力' Workflow/core.md &&
   ! sed -n '1,45p' Skills/tic-workflow-orchestrator.md | grep -q '^delegates_to:'; then
  pass "workflow orchestrator is a bounded explicit planning and compatibility capability ($orchestrator_lines/$orchestrator_max_lines lines)"
else
  fail "workflow orchestrator must remain optional, bounded, and free of routing metadata"
fi

if grep -q 'Workflow/core.md.*§2.2' Global-Rules/coding-rules.md &&
   grep -q '确认只保护具体动作' Workflow/core.md &&
   grep -q 'execution_authority' Workflow/core.md &&
   grep -q 'checkpoint_policy' manifest.json &&
   grep -q '风险只保护产生风险的具体动作和必要范围' Global-Rules/coding-rules.md; then
  pass "checkpoints are action-triggered rather than stage-triggered"
else
  fail "checkpoint policy must pause on material decisions and high-risk actions, not every phase"
fi

if scenario_matches authorized-external-write \
     '"execution_authority": "confirmation-required"' \
     '"checkpoint": false' '"additional_confirmation": false' &&
   scenario_matches authorized-repository-expansion \
     '"checkpoint": true' '"additional_confirmation": true' \
     '"safe_preparation_allowed": true' &&
   scenario_matches revoked-authorization \
     '"checkpoint": false' '"additional_confirmation": false' \
     '"write_allowed": false' &&
   scenario_matches skill-redundant-approval \
     '"execution_authority": "autonomous"' '"checkpoint": false' \
     '"additional_confirmation": false'; then
  pass "authorization fixtures distinguish valid reuse, expansion, revocation, and redundant Skill approval"
else
  fail "authorization fixtures must reuse valid authorization while protecting expanded or revoked actions"
fi

if scenario_matches verification-final-state-unchanged \
     '"verification_action": "reuse"' '"delivery_allowed": true' &&
   scenario_matches verification-final-state-changed \
     '"verification_action": "rerun"' '"delivery_allowed": false' &&
   scenario_matches verification-external-state-changed \
     '"verification_action": "rerun"' '"delivery_allowed": false' &&
   scenario_matches verification-missing-journey-evidence \
     '"verification_scope": "e2e"' '"verification_action": "extend"' \
     '"delivery_allowed": false' &&
   scenario_matches verification-required-check-failed \
     '"verification_action": "resolve-failure"' '"delivery_allowed": false'; then
  pass "verification fixtures distinguish reusable evidence from changed state, coverage gaps, and failed checks"
else
  fail "verification fixtures must stop only with valid final-state evidence and passing required checks"
fi

if scenario_matches status-question-during-work \
     '"continuation_action": "answer-and-resume"' '"preserve_completed": true' &&
   scenario_matches correction-during-work \
     '"continuation_action": "update-and-resume"' '"preserve_completed": true' \
     '"invalidate_affected_evidence": true' &&
   scenario_matches resume-after-compaction \
     '"continuation_action": "verify-state-and-resume"' \
     '"mandatory_artifacts": \[\]' &&
   scenario_matches cancel-during-work \
     '"continuation_action": "stop-cancelled-work"' '"notify_affected_workers": true'; then
  pass "continuation fixtures preserve valid work through status questions, corrections, resumption, and cancellation"
else
  fail "continuation fixtures must resume the current goal and stop explicitly cancelled work"
fi

if scenario_matches functional-parallel-work \
     '"delegation_action": "independent-units"' '"ownership_basis": "functional-outcome"' \
     '"integration_owner": "main-agent"' &&
   scenario_matches parallel-contract-not-ready \
     '"delegation_action": "independent-only"' '"contract_dependent_work_allowed": false' &&
   scenario_matches delegation-not-permitted \
     '"delegation_action": "single-agent"' &&
   grep -q 'Workflow/core.md.*§3.2' Skills/task-decomposer.md &&
   ! grep -q '共享域写入前已完成共享域仲裁' templates/ai-harness/agent-session-protocol.md; then
  pass "delegation fixtures require permission, functional ownership, ready dependencies, and parent integration"
else
  fail "delegation fixtures must respect host limits and prevent independent shared-contract definitions"
fi

if scenario_matches relevant-project-memory-read \
     '"memory_action": "read-only"' '"write_allowed": false' '"capabilities": \[\]' &&
   scenario_matches self-contained-task-without-memory \
     '"memory_action": "skip"' '"write_allowed": false' &&
   scenario_matches stale-project-memory \
     '"memory_action": "verify-current"' '"write_allowed": false' '"capabilities": \[\]' &&
   scenario_matches memory-write-not-requested \
     '"memory_action": "report-only"' '"write_allowed": false' &&
   scenario_matches explicit-memory-write \
     '"memory_action": "maintain"' '"write_allowed": true' \
     '"additional_confirmation": false' '"capabilities": \["collaboration-memory-maintainer"\]' &&
   ! grep -q 'or confirms long-term reuse value' \
     templates/codex-global/skills/tic-collaboration-memory-maintainer/SKILL.md; then
  pass "memory fixtures separate relevant reads, stale facts, and explicitly authorized writes"
else
  fail "memory fixtures must not turn read access or reuse value into maintenance or write authorization"
fi

if grep -q 'Capability 是按事实选择的方法库' Workflow/core.md &&
   grep -q '不作为固定调用链' Skills/tic-workflow-orchestrator.md &&
   ! grep -q 'Intake -> Planning -> Discovery' Skills/tic-workflow-orchestrator.md; then
  pass "workflow capabilities have no mandatory phase pipeline"
else
  fail "workflow must not restore a mandatory phase pipeline"
fi

if grep -q '只接入 TIC 轻量入口' Skills/project-governance-bootstrap.md &&
   grep -q '不安装 OpenSpec、Superpowers' Skills/project-governance-bootstrap.md &&
   grep -q 'tools/bootstrap-project' Skills/project-governance-bootstrap.md &&
   ! grep -Eq '自动检测并尽力安装|npm install -g|git submodule add' \
     Skills/project-governance-bootstrap.md; then
  pass "project bootstrap stays cohesive and does not install external workflow systems"
else
  fail "project bootstrap must only install TIC entrypoints and leave external tools explicit"
fi

if grep -q '只有共享契约跨越实现边界' Skills/contract-handoff.md &&
   grep -q '单个内部实现' Skills/contract-handoff.md &&
   ! grep -q '满足任一条件即触发' Skills/contract-handoff.md &&
   ! grep -q '任务需要 FE/BE 并行。' Skills/contract-handoff.md; then
  pass "contract handoff is triggered by shared-contract coordination, not API keywords"
else
  fail "contract handoff must not become an automatic gate for every API or parallel task"
fi

if grep -q '切换任务或' Global-Rules/coding-rules.md &&
   grep -q '跨独立任务、跨工具、长时异步' Skills/agent-session-protocol.md &&
   grep -q '同一宿主任务内的原生 subagent' templates/ai-harness/agent-session-protocol.md &&
   grep -q 'core.md#24-review_level' Workflow/dispatch.md &&
   ! grep -q '否则 self' Workflow/dispatch.md &&
   grep -q '\.tic/agent-runs/' Skills/agent-session-protocol.md &&
   grep -q 'status.json' Skills/agent-session-protocol.md &&
   grep -q 'ready_for_review' Skills/agent-session-protocol.md &&
   grep -q 'completed' Skills/agent-session-protocol.md &&
   grep -q 'cancelled' Skills/agent-session-protocol.md &&
   grep -q 'needs-input' templates/ai-harness/agent-session-protocol.md &&
   grep -q 'completed' templates/ai-harness/agent-session-protocol.md &&
   grep -q 'cancelled' templates/ai-harness/agent-session-protocol.md &&
   ! grep -q 'status.md' Skills/agent-session-protocol.md &&
   ! grep -q '`aborted`' templates/ai-harness/agent-session-protocol.md &&
   ! grep -R -nE '每次 AI 响应结束.*强制|每次响应结束.*强制|每次响应结束时自动执行' Global-Rules Skills README.md USAGE.md templates docs >/dev/null 2>&1; then
  pass "cross-task snapshot, dispatch review link, and unified agent session protocol are consistent"
else
  fail "snapshot, dispatch review link, and agent session protocol must stay conditional and unified"
fi

alias_ok=1
for alias_file in Skills/api-contract-freezer.md Skills/fe-be-handoff.md Skills/conflict-arbiter.md Skills/release-ops-handoff.md Skills/release-train-handoff.md; do
  alias_lines="$(wc -l < "$alias_file" | tr -d '[:space:]')"
  if [ "$alias_lines" -gt 90 ] ||
     ! sed -n '1,24p' "$alias_file" | grep -q '^status: alias$' ||
     ! grep -q '本文件是兼容入口，不再维护独立正文模板' "$alias_file" ||
     ! grep -q 'canonical Skill' "$alias_file"; then
    alias_ok=0
  fi
done
if [ "$alias_ok" -eq 1 ]; then
  pass "legacy alias skills are thin canonical redirects"
else
  fail "legacy alias skills must stay thin redirects to canonical skills"
fi

for script in tools/bootstrap-project.sh tools/codegraph-helper.sh tools/git-advice.sh tools/install-codex-global.sh tools/install.sh tools/resolve-rules.sh tools/update.sh tools/validate-branch-name.sh tools/validate-commit-msg.sh tools/validate-pack.sh; do
  if [ -x "$script" ]; then
    pass "script executable: $script"
  else
    fail "script is not executable: $script"
  fi
done

if grep -q 'TIC_LIGHT_AUTOMATION_BEGIN' tools/bootstrap-project.ps1 && grep -q '.tic-rules.lock' tools/bootstrap-project.ps1; then
  pass "PowerShell bootstrap has TIC markers and lock writer"
else
  fail "PowerShell bootstrap missing TIC markers or lock writer"
fi

if grep -nE '&[[:space:]]+\$[A-Za-z0-9_]+\[0\]|[A-Za-z0-9_]+\[1\.\.\(\$[A-Za-z0-9_]+\.Count[[:space:]]*-[[:space:]]*1\)\]' tools/*.ps1 >/dev/null 2>&1; then
  fail "PowerShell scripts contain brittle direct array invocation or range slicing"
else
  pass "PowerShell command invocation avoids brittle array indexing"
fi

if command -v pwsh >/dev/null 2>&1; then
  powershell_tmp="$(mktemp -d)"
  powershell_project="$powershell_tmp/sample-project"
  mkdir -p "$powershell_project"
  if pwsh -NoProfile -File tools/bootstrap-project.ps1 -Yes -Force \
       -ProjectRoot "$powershell_project" >/dev/null &&
     grep -q 'memory_root: "ai-harness/memory"' \
       "$powershell_project/ai-harness/project-adapter.md" &&
     sed 's/\r$//' "$powershell_project/.gitignore" | grep -Fxq '.tic/local/' &&
     [ -f "$powershell_project/ai-harness/memory/team-collaboration.md" ] &&
     printf '\nSENTINEL_POWERSHELL_MEMORY\n' >> \
       "$powershell_project/ai-harness/memory/team-collaboration.md" &&
     powershell_memory_before="$(cksum "$powershell_project/ai-harness/memory/team-collaboration.md")" &&
     pwsh -NoProfile -File tools/bootstrap-project.ps1 -Yes -Force \
       -ProjectRoot "$powershell_project" >/dev/null &&
     [ "$powershell_memory_before" = \
       "$(cksum "$powershell_project/ai-harness/memory/team-collaboration.md")" ]; then
    pass "PowerShell bootstrap creates and preserves shared memory"
  else
    fail "PowerShell bootstrap must create and preserve shared memory"
  fi

  powershell_legacy_project="$powershell_tmp/legacy-project"
  mkdir -p \
    "$powershell_legacy_project/.codex/skills/release-train-handoff/agents" \
    "$powershell_legacy_project/.codex/skills/git-flow-operator"
  printf '%s\r\n' '---' 'name: release-train-handoff' \
    'description: Known legacy release train fixture.' '---' \
    '# Release Train Handoff' > \
    "$powershell_legacy_project/.codex/skills/release-train-handoff/SKILL.md"
  printf 'legacy metadata\r\n' > \
    "$powershell_legacy_project/.codex/skills/release-train-handoff/agents/openai.yaml"
  printf '%s\n' '---' 'name: git-flow-operator' \
    'description: Known legacy Git fixture.' '---' '# Git Flow Operator' > \
    "$powershell_legacy_project/.codex/skills/git-flow-operator/SKILL.md"
  powershell_project_manifest="$powershell_tmp/project-legacy.sha256"
  for skill_name in release-train-handoff git-flow-operator; do
    skill_dir="$powershell_legacy_project/.codex/skills/$skill_name"
    find "$skill_dir" -type f -print | sort | while read -r skill_asset; do
      relative_asset="${skill_asset#$skill_dir/}"
      asset_hash="$(sha256_file "$skill_asset")"
      printf '%s|fixture|%s|%s\n' \
        "$skill_name" "$asset_hash" "$relative_asset"
    done
  done > "$powershell_project_manifest"
  cp -R "$powershell_legacy_project/.codex/skills/release-train-handoff" \
    "$powershell_tmp/expected-powershell-release-train"
  printf 'CUSTOM_SENTINEL\n' > \
    "$powershell_legacy_project/.codex/skills/git-flow-operator/CUSTOM_SENTINEL.md"

  if TIC_LEGACY_SKILL_MANIFEST="$powershell_project_manifest" \
       pwsh -NoProfile -File tools/bootstrap-project.ps1 -Yes -Force \
         -RulesDir "$PACKAGE_ROOT" -ProjectRoot "$powershell_legacy_project" \
         >/dev/null &&
     TIC_LEGACY_SKILL_MANIFEST="$powershell_project_manifest" \
       pwsh -NoProfile -File tools/bootstrap-project.ps1 -Yes -Force \
         -RulesDir "$PACKAGE_ROOT" -ProjectRoot "$powershell_legacy_project" \
         >/dev/null &&
     [ ! -e "$powershell_legacy_project/.codex/skills/release-train-handoff" ] &&
     grep -q 'CUSTOM_SENTINEL' \
       "$powershell_legacy_project/.codex/skills/git-flow-operator/CUSTOM_SENTINEL.md" &&
     powershell_project_backup="$(find "$powershell_legacy_project/.tic-backups" \
       -type d -path '*/.codex/skills/release-train-handoff' | sed -n '1p')" &&
     [ -n "$powershell_project_backup" ] &&
     diff -qr "$powershell_tmp/expected-powershell-release-train" \
       "$powershell_project_backup" >/dev/null; then
    pass "PowerShell bootstrap removes exact CRLF legacy bundles and preserves customized skills"
  else
    fail "PowerShell bootstrap must safely migrate exact legacy skill bundles"
  fi

  powershell_codex_home="$powershell_tmp/codex-home"
  mkdir -p \
    "$powershell_codex_home/skills/release-ops-handoff/references" \
    "$powershell_codex_home/skills/git-flow-operator"
  printf '%s\r\n' '---' 'name: release-ops-handoff' \
    'description: Known legacy release operations fixture.' '---' \
    '# Release Ops Handoff' > \
    "$powershell_codex_home/skills/release-ops-handoff/SKILL.md"
  printf 'legacy template\r\n' > \
    "$powershell_codex_home/skills/release-ops-handoff/references/handoff-package-template.md"
  printf '%s\n' '---' 'name: git-flow-operator' \
    'description: Known legacy global Git fixture.' '---' '# Git Flow Operator' > \
    "$powershell_codex_home/skills/git-flow-operator/SKILL.md"
  powershell_global_manifest="$powershell_tmp/global-legacy.sha256"
  for skill_name in release-ops-handoff git-flow-operator; do
    skill_dir="$powershell_codex_home/skills/$skill_name"
    find "$skill_dir" -type f -print | sort | while read -r skill_asset; do
      relative_asset="${skill_asset#$skill_dir/}"
      asset_hash="$(sha256_file "$skill_asset")"
      printf '%s|fixture|%s|%s\n' \
        "$skill_name" "$asset_hash" "$relative_asset"
    done
  done > "$powershell_global_manifest"
  cp -R "$powershell_codex_home/skills/release-ops-handoff" \
    "$powershell_tmp/expected-powershell-release-ops"
  printf 'CUSTOM_SENTINEL\n' > \
    "$powershell_codex_home/skills/git-flow-operator/CUSTOM_SENTINEL.md"

  if TIC_LEGACY_SKILL_MANIFEST="$powershell_global_manifest" \
       pwsh -NoProfile -File tools/install-codex-global.ps1 -Yes -Force \
         -RulesDir "$PACKAGE_ROOT" -CodexHome "$powershell_codex_home" \
         >/dev/null &&
     TIC_LEGACY_SKILL_MANIFEST="$powershell_global_manifest" \
       pwsh -NoProfile -File tools/install-codex-global.ps1 -Yes -Force \
         -RulesDir "$PACKAGE_ROOT" -CodexHome "$powershell_codex_home" \
         >/dev/null &&
     grep -Fq "$PACKAGE_ROOT/tools/resolve-rules.sh" "$powershell_codex_home/skills/tic-prd-author/SKILL.md" &&
     [ ! -e "$powershell_codex_home/skills/release-ops-handoff" ] &&
     grep -q 'CUSTOM_SENTINEL' \
       "$powershell_codex_home/skills/git-flow-operator/CUSTOM_SENTINEL.md" &&
     powershell_global_backup="$(find "$powershell_codex_home/.tic-backups" \
       -type d -path '*/skills/release-ops-handoff' | sed -n '1p')" &&
     [ -n "$powershell_global_backup" ] &&
     diff -qr "$powershell_tmp/expected-powershell-release-ops" \
       "$powershell_global_backup" >/dev/null; then
    pass "PowerShell global install removes exact CRLF legacy bundles and preserves customized skills"
  else
    fail "PowerShell global install must safely migrate exact legacy skill bundles"
  fi
  rm -rf "$powershell_tmp"
else
  warn "pwsh unavailable; PowerShell runtime fixture is partial and remains a long-term validation item"
fi

if grep -q 'rules_path=' tools/bootstrap-project.sh &&
   grep -q 'local_config=.tic-rules.local' tools/bootstrap-project.sh &&
   grep -q '.tic-rules.local' tools/bootstrap-project.sh &&
   grep -q '.tic-rules.local' tools/bootstrap-project.ps1 &&
   grep -q '非空 `rules_path=`' templates/AGENTS.md &&
   grep -q 'tools/resolve-rules.sh' templates/codex-global/AGENTS.md &&
   ! grep -q '{{TIC_RULES_DIR}}' templates/AGENTS.md &&
   ! grep -q '{{TIC_RULES_DIR}}' templates/docs/ai-rules-usage.md; then
  pass "project install avoids committed absolute rules paths"
else
  fail "project install must keep absolute rules paths out of committed templates"
fi

resolver_order_ok=1
for resolver_doc in templates/AGENTS.md USAGE.md; do
  local_line="$(grep -n 'rules_source=local_config' "$resolver_doc" | sed -n '1s/:.*//p' || true)"
  lock_line="$(grep -n 'rules_path=' "$resolver_doc" | sed -n '1s/:.*//p' || true)"
  if [ -z "$local_line" ] || [ -z "$lock_line" ] ||
     [ "$local_line" -ge "$lock_line" ] ||
     ! grep -q 'Workflow/core.md' "$resolver_doc"; then
    resolver_order_ok=0
  fi
done
for wrapper_file in templates/codex-global/skills/*/SKILL.md; do
  if ! grep -Fq '{{TIC_RESOLVE}}' "$wrapper_file" ||
     grep -Eq 'rules_source=|rules_path=' "$wrapper_file"; then
    resolver_order_ok=0
  fi
done
if [ "$resolver_order_ok" -eq 1 ] &&
   grep -q 'tools/resolve-rules.sh' docs/automation.md &&
   grep -Fq 'tools/resolve-rules.sh' templates/codex-global/resolve.md &&
   grep -Fq 'Workflow/dispatch.md' templates/codex-global/resolve.md &&
   grep -Fq 'Only an explicit TIC request' templates/codex-global/resolve.md; then
  pass "portable instructions and all wrappers use the shared project-first discovery policy"
else
  fail "check the shared resolver, portable local_config -> lock order and explicit fallback"
fi

bootstrap_tmp="$(mktemp -d)"
bootstrap_project="$bootstrap_tmp/sample-project"
mkdir -p "$bootstrap_project"
cat > "$bootstrap_project/.tic-rules.lock" <<'EOF'
managed_by=team-intelligence-center
risk_floor=critical
custom_policy=keep-me
EOF
if bash tools/bootstrap-project.sh --yes --force "$bootstrap_project" >/dev/null &&
   ! grep -Fq "$bootstrap_tmp" "$bootstrap_project/ai-harness/project-adapter.md" &&
   ! grep -q '项目路径：' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q '项目根：当前仓库根' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'artifact_ownership:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'sdd_root:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'prd_draft_root:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'release_registry_root:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'memory_root: "ai-harness/memory"' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q '^verification:$' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q '^  e2e:$' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'test_command:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'auth_state_path:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'auth_state_policy: local-only' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'data_strategy: "待确认"' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'cleanup_command:' "$bootstrap_project/ai-harness/project-adapter.md" &&
   grep -q 'Agent Session Protocol' "$bootstrap_project/ai-harness/agent-session-protocol.md" &&
   [ -f "$bootstrap_project/ai-harness/memory/README.md" ] &&
   [ -f "$bootstrap_project/ai-harness/memory/design-principles.md" ] &&
   [ -f "$bootstrap_project/ai-harness/memory/project-goals.md" ] &&
   [ -f "$bootstrap_project/ai-harness/memory/project-context.md" ] &&
   [ -f "$bootstrap_project/ai-harness/memory/decision-log.md" ] &&
   [ -f "$bootstrap_project/ai-harness/memory/runbooks.md" ] &&
   [ -f "$bootstrap_project/ai-harness/memory/team-collaboration.md" ] &&
   grep -Fxq '.tic/local/' "$bootstrap_project/.gitignore" &&
   [ ! -e "$bootstrap_project/.tic/local/collaboration-profile.md" ] &&
   [ ! -e "$bootstrap_project/.tic/local/memory-candidates.md" ] &&
   grep -q 'Workflow/dispatch.md' "$bootstrap_project/.cursorrules" &&
   grep -q 'Workflow/dispatch.md' "$bootstrap_project/.windsurfrules" &&
   grep -q 'Workflow/dispatch.md' "$bootstrap_project/.rules/team-intelligence-center.md" &&
   grep -q '^risk_floor=critical$' "$bootstrap_project/.tic-rules.lock" &&
   grep -q '^custom_policy=keep-me$' "$bootstrap_project/.tic-rules.lock" &&
   cp "$bootstrap_project/AGENTS.md" "$bootstrap_tmp/AGENTS.first" &&
   printf '\nSENTINEL_TEAM_MEMORY\n' >> "$bootstrap_project/ai-harness/memory/team-collaboration.md" &&
   team_memory_before="$(cksum "$bootstrap_project/ai-harness/memory/team-collaboration.md")" &&
   printf '\n' >> "$bootstrap_project/AGENTS.md" &&
   bash tools/bootstrap-project.sh --yes --force "$bootstrap_project" >/dev/null &&
   cmp -s "$bootstrap_tmp/AGENTS.first" "$bootstrap_project/AGENTS.md" &&
   [ "$team_memory_before" = "$(cksum "$bootstrap_project/ai-harness/memory/team-collaboration.md")" ] &&
   grep -q 'SENTINEL_TEAM_MEMORY' "$bootstrap_project/ai-harness/memory/team-collaboration.md" &&
   bash tools/bootstrap-project.sh --yes --force "$bootstrap_project" >/dev/null &&
   cmp -s "$bootstrap_tmp/AGENTS.first" "$bootstrap_project/AGENTS.md" &&
   [ "$team_memory_before" = "$(cksum "$bootstrap_project/ai-harness/memory/team-collaboration.md")" ]; then
  pass "bootstrap is idempotent and preserves lock, adapter, and shared memory"
else
  fail "bootstrap must be commit-safe, idempotent, and preserve lock and shared memory"
fi
rm -rf "$bootstrap_tmp"

legacy_skill_tmp="$(mktemp -d)"
legacy_skill_project="$legacy_skill_tmp/sample-project"
mkdir -p \
  "$legacy_skill_project/.codex/skills/release-train-handoff/agents" \
  "$legacy_skill_project/.codex/skills/release-train-handoff/references" \
  "$legacy_skill_project/.codex/skills/git-flow-operator" \
  "$legacy_skill_project/.codex/skills/project-owned-skill"
cat > "$legacy_skill_project/.codex/skills/release-train-handoff/SKILL.md" <<'EOF'
---
name: release-train-handoff
description: Use when planning or documenting full releases, release trains, multi-project or multi-service launch batches, or releases involving SQL, scripts, rollback coordination, smoke checklists, and release evidence.
---

# Release Train Handoff

生成项目级“发版批次 / Release Train”交付包。
EOF
cat > "$legacy_skill_project/.codex/skills/git-flow-operator/SKILL.md" <<'EOF'
---
name: git-flow-operator
description: Use when starting work or coordinating Git Flow across multiple repositories.
---

# Git Flow Operator

涉及 release 文档、SQL、脚本、总冒烟、证据归档时，配合 `$release-train-handoff`。
EOF
printf 'legacy metadata\n' > \
  "$legacy_skill_project/.codex/skills/release-train-handoff/agents/openai.yaml"
printf 'legacy template\n' > \
  "$legacy_skill_project/.codex/skills/release-train-handoff/references/release-structure-template.md"
printf 'legacy git metadata\n' > \
  "$legacy_skill_project/.codex/skills/git-flow-operator/agents-openai.yaml"
printf '%s\n' '---' 'name: project-owned-skill' \
  'description: Use when the project explicitly requests its custom release policy.' \
  '---' '# Project-owned Skill' > \
  "$legacy_skill_project/.codex/skills/project-owned-skill/SKILL.md"
git -C "$legacy_skill_project" init -q
git -C "$legacy_skill_project" add .codex
git -C "$legacy_skill_project" \
  -c user.name='TIC Test' -c user.email='tic-test@example.invalid' \
  commit -qm 'test: add legacy skills'
legacy_test_manifest="$legacy_skill_tmp/legacy-skill-manifest.sha256"
for skill_name in release-train-handoff git-flow-operator; do
  skill_dir="$legacy_skill_project/.codex/skills/$skill_name"
  find "$skill_dir" -type f -print | sort | while read -r skill_asset; do
    relative_asset="${skill_asset#$skill_dir/}"
    asset_hash="$(sha256_file "$skill_asset")"
    printf '%s|fixture|%s|%s\n' \
      "$skill_name" "$asset_hash" "$relative_asset"
  done
done > "$legacy_test_manifest"
cp -R "$legacy_skill_project/.codex/skills/release-train-handoff" \
  "$legacy_skill_tmp/expected-release-train-handoff"
printf 'CUSTOM_SENTINEL\n' > \
  "$legacy_skill_project/.codex/skills/git-flow-operator/CUSTOM_SENTINEL.md"
legacy_bootstrap_output="$legacy_skill_tmp/bootstrap-output.txt"

if TIC_LEGACY_SKILL_MANIFEST="$legacy_test_manifest" \
   bash tools/bootstrap-project.sh --yes --force --rules-dir "$PACKAGE_ROOT" \
     "$legacy_skill_project" > "$legacy_bootstrap_output" &&
   [ ! -e "$legacy_skill_project/.codex/skills/release-train-handoff" ] &&
   grep -q 'CUSTOM_SENTINEL' \
     "$legacy_skill_project/.codex/skills/git-flow-operator/CUSTOM_SENTINEL.md" &&
   [ -f "$legacy_skill_project/.codex/skills/project-owned-skill/SKILL.md" ] &&
   grep -R -q 'name: release-train-handoff' \
     "$legacy_skill_project/.tic-backups" --include='SKILL.md' &&
   release_train_backup="$(find "$legacy_skill_project/.tic-backups" -type d \
     -path '*/.codex/skills/release-train-handoff' | sed -n '1p')" &&
   [ -n "$release_train_backup" ] &&
   diff -qr "$legacy_skill_tmp/expected-release-train-handoff" \
     "$release_train_backup" >/dev/null &&
   grep -q '^rules_source=local_config$' \
     "$legacy_skill_project/.tic-rules.local" &&
   grep -q "^rules_dir=$PACKAGE_ROOT$" \
     "$legacy_skill_project/.tic-rules.local" &&
   grep -q 'TIC entrypoint changes remain uncommitted' \
     "$legacy_bootstrap_output"; then
  pass "bootstrap removes exact legacy TIC bundles and preserves same-name customized skills"
else
  fail "bootstrap must remove only exact legacy TIC bundles and preserve customized skills"
fi
rm -rf "$legacy_skill_tmp"

adapter_tmp="$(mktemp -d)"
adapter_project="$adapter_tmp/workspace"
mkdir -p "$adapter_project/ai-harness" "$adapter_project/live-api" "$adapter_project/live-web"
cat > "$adapter_project/.gitmodules" <<'EOF'
[submodule "live-api"]
	path = live-api
	url = ../live-api.git
[submodule "live-web"]
	path = live-web
	url = ../live-web.git
EOF
cat > "$adapter_project/ai-harness/project-adapter.md" <<'EOF'
# Custom Project Adapter

SENTINEL_PROJECT_FACT
EOF
adapter_before="$(cksum "$adapter_project/ai-harness/project-adapter.md")"
preserve_plan="$adapter_tmp/preserve-plan.txt"
if bash tools/bootstrap-project.sh --yes --force "$adapter_project" > "$preserve_plan" &&
   [ "$adapter_before" = "$(cksum "$adapter_project/ai-harness/project-adapter.md")" ] &&
   grep -q 'preserve existing ai-harness/project-adapter.md' "$preserve_plan"; then
  pass "refresh preserves the existing project adapter byte-for-byte"
else
  fail "refresh and force must preserve the existing project adapter"
fi

if bash tools/bootstrap-project.sh --yes --force --regenerate-adapter "$adapter_project" >/dev/null &&
   ! grep -q 'SENTINEL_PROJECT_FACT' "$adapter_project/ai-harness/project-adapter.md" &&
   grep -R -q 'SENTINEL_PROJECT_FACT' "$adapter_project/.tic-backups" --include='project-adapter.md' &&
   grep -q 'owner_type: workspace' "$adapter_project/ai-harness/project-adapter.md" &&
   grep -q '^verification:$' "$adapter_project/ai-harness/project-adapter.md" &&
   grep -q 'policy: risk-based' "$adapter_project/ai-harness/project-adapter.md" &&
   grep -q '    - "live-api"' "$adapter_project/ai-harness/project-adapter.md" &&
   grep -q '    - "live-web"' "$adapter_project/ai-harness/project-adapter.md"; then
  pass "explicit adapter regeneration backs up content and detects submodule workspace ownership"
else
  fail "explicit adapter regeneration must back up content and detect submodule workspaces"
fi
rm -rf "$adapter_tmp"

update_tmp="$(mktemp -d)"
mkdir -p "$update_tmp/tools"
cp tools/update.sh "$update_tmp/tools/update.sh"
cp VERSION "$update_tmp/VERSION"
cat > "$update_tmp/tools/validate-pack.sh" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat > "$update_tmp/tools/install-codex-global.sh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "${TIC_TEST_GLOBAL_ARGS:?}"
EOF
update_default_args="$update_tmp/default-global-args.txt"
update_default_expected="$update_tmp/default-global-args.expected"
update_explicit_args="$update_tmp/explicit-global-args.txt"
update_explicit_expected="$update_tmp/explicit-global-args.expected"
printf '%s\n' --yes --rules-dir "$update_tmp" > "$update_default_expected"
printf '%s\n' --yes --rules-dir "$update_tmp" --codex-home "$update_tmp/codex" > "$update_explicit_expected"
if bash "$update_tmp/tools/update.sh" --preview --no-pull --no-project >/dev/null &&
   TIC_TEST_GLOBAL_ARGS="$update_default_args" \
     bash "$update_tmp/tools/update.sh" --no-pull --no-project >/dev/null &&
   cmp -s "$update_default_expected" "$update_default_args" &&
   TIC_TEST_GLOBAL_ARGS="$update_explicit_args" \
     bash "$update_tmp/tools/update.sh" --no-pull --no-project \
       --codex-home "$update_tmp/codex" >/dev/null &&
   cmp -s "$update_explicit_expected" "$update_explicit_args"; then
  pass "Shell update refreshes the default global loader on Bash 3.2 and forwards explicit Codex home"
else
  fail "Shell update must support empty and explicit Codex home paths on Bash 3.2"
fi
rm -rf "$update_tmp"

if grep -q 'REGENERATE_ADAPTER' tools/bootstrap-project.sh &&
   grep -q -- '--regenerate-adapter' tools/install.sh &&
   grep -q 'RegenerateAdapter' tools/bootstrap-project.ps1 &&
   grep -q -- '-RegenerateAdapter' tools/install.ps1 &&
   grep -q 'project_adapter_lifecycle' manifest.json &&
   grep -q '普通安装与升级不会覆盖' templates/docs/ai-rules-usage.md; then
  pass "Shell, PowerShell, manifest, and project docs declare preservation-first adapter lifecycle"
else
  fail "adapter preservation lifecycle must be consistent across Shell, PowerShell, manifest, and docs"
fi

if grep -q '"git_write_policy".*no_write_without_explicit_authorization' manifest.json &&
   grep -q 'git fetch, switch, add, commit, push, merge, tag' tools/git-advice.ps1 &&
   grep -q 'git fetch, switch, add, commit, push, merge, tag' tools/git-advice.sh; then
  pass "Git advice scripts are read-only by policy"
else
  fail "Git advice scripts or manifest do not record read-only policy"
fi

if grep -q 'Global-Rules/git-rules.md' Skills/git-flow-operator.md &&
   grep -q 'tic-gitflow-v1' Skills/git-flow-operator.md &&
   grep -q 'preserve-existing' Skills/git-flow-operator.md &&
   grep -q '该授权已经充分' Skills/git-flow-operator.md &&
   grep -q 'version_format: three-digit-patch' templates/ai-harness/project-adapter.md &&
   grep -q 'profile: tic-gitflow-v1' tools/bootstrap-project.sh &&
   grep -q 'commit_message_policy: conventional-chinese-v1' tools/bootstrap-project.ps1 &&
   grep -q 'task_branch_policy' tools/git-advice.sh &&
   grep -q 'release_hotfix_version_policy' tools/git-advice.ps1 &&
   grep -q 'suggested_branch_policy_status' tools/git-advice.sh &&
   grep -q 'suggested_tag' tools/git-advice.sh; then
  pass "Git strategy resolves the standardized profile and reuses explicit authorization"
else
  fail "Git strategy must use the standardized profile, validators, and non-redundant authorization"
fi

if grep -q 'git fetch <authoritative-remote> --prune --tags' Skills/git-flow-operator.md &&
   grep -q 'git_branch_creation_remote_freshness_gate' manifest.json &&
   grep -q 'git_advice_reports_remote_freshness_gap' manifest.json &&
   grep -q 'refs/heads/<branch>' Skills/git-flow-operator.md &&
   grep -q 'refs/remotes/<remote>/<branch>' Skills/git-flow-operator.md &&
   grep -q '基线新鲜度' Skills/git-flow-operator.md &&
   grep -q 'git fetch <authoritative-remote> --prune --tags' Global-Rules/git-rules.md &&
   grep -q '普通任务不得直接在其上提交或推送' Global-Rules/git-rules.md &&
   grep -q '核对基线.*同名分支' Global-Rules/git-rules.md &&
   grep -q 'Global-Rules/git-rules.md' Workflow/dispatch.md &&
   grep -q '用户明确授权 Git 写操作' Workflow/dispatch.md &&
   grep -q '创建分支、提交、推送、合并、tag 或正式发布' Workflow/core.md &&
   grep -q 'remote_fetch_status' tools/git-advice.sh &&
   grep -q 'remote_fetch_status' tools/git-advice.ps1 &&
   grep -q 'base_branch_sync_status' tools/git-advice.sh &&
   grep -q 'base_branch_sync_status' tools/git-advice.ps1 &&
   grep -q 'base_policy_source' tools/git-advice.sh &&
   grep -q 'base_policy_source' tools/git-advice.ps1 &&
   grep -q 'git_advice_resolves_project_declared_branch_bases' manifest.json &&
   grep -q 'suggested_branch_exists_remote' tools/git-advice.sh &&
   grep -q 'suggested_branch_exists_remote' tools/git-advice.ps1 &&
   grep -q 'suggested_branch_diverged' tools/git-advice.sh &&
   grep -q 'suggested_branch_diverged' tools/git-advice.ps1 &&
   grep -q 'not_run_by_git_advice' tools/git-advice.sh &&
   grep -q 'not_run_by_git_advice' tools/git-advice.ps1; then
  pass "Git Flow branch creation checks remote freshness, base sync, and local/remote branch occupancy"
else
  fail "Git Flow branch creation must fetch, check base freshness, and inspect local/remote same-name branches"
fi

if grep -q '项目要求 release/hotfix tag 后回灌' Skills/git-flow-operator.md &&
   grep -q '项目集成分支回灌状态' Skills/git-flow-operator.md &&
   grep -q '项目要求的发布证据' Skills/git-flow-operator.md &&
   grep -q '回灌未完成' Skills/git-flow-operator.md &&
   grep -q 'release/hotfix 合入 `master` 后回灌' Global-Rules/git-rules.md &&
   grep -q 'project-required back-merge or closeout evidence' templates/codex-global/skills/tic-git-flow-operator/SKILL.md &&
   grep -q '缺少配置本身不能豁免' Skills/git-flow-operator.md; then
  pass "Git tag closeout requires project-defined back-merge or closeout evidence"
else
  fail "Git tag closeout must keep project-defined back-merge or closeout as a completion gate"
fi

if grep -Fq '(release.md)' Workflow/dispatch.md &&
   grep -Fq '(release.md)' Workflow/core.md &&
   grep -Fq 'Workflow/release.md' Skills/git-flow-operator.md &&
   grep -Fq 'Workflow/release.md' Skills/release-handoff.md &&
   grep -Fq 'Workflow/release.md' templates/codex-global/skills/tic-git-flow-operator/SKILL.md &&
   grep -Fq 'Workflow/release.md' templates/codex-global/skills/tic-release-handoff/SKILL.md &&
   grep -Fq '发布检查器' Workflow/release.md &&
   grep -Fq 'tools/release-check.py' docs/automation.md &&
   scenario_matches authorized-tag-only '"deployment_allowed": false' '"capabilities": \["git-flow-operator"\]' &&
   scenario_matches release-branch-push '"deployment_allowed": false' '"checkpoint": true'; then
  pass "release paths converge on live verification without expanding tag-only or push-only requests"
else
  fail "release execution, limited Git authorization and receipt paths must stay distinct"
fi

for adapter in templates/ai-harness/project-adapter.md tools/bootstrap-project.sh tools/bootstrap-project.ps1; do
  if grep -Fq 'release_target: master' "$adapter" &&
     grep -Fq 'back_merge_target: develop' "$adapter" &&
     grep -Fq 'deployment_source: tag' "$adapter" &&
     grep -Fq 'deployment_trigger: "待确认"' "$adapter"; then
    pass "release source and pipeline trigger are distinct in $adapter"
  else
    fail "missing release defaults or unverified trigger in $adapter"
  fi
done

if grep -q 'Get-ReleaseRegistryRoots' tools/git-advice.ps1 &&
   grep -q 'release_registry_root' tools/git-advice.ps1 &&
   grep -q 'release_registry_roots' tools/git-advice.sh; then
  pass "Git advice scans default and project-declared release registry roots"
else
  fail "Git advice must scan default and project-declared release registry roots"
fi

if grep -q 'release_owner_type' Skills/release-handoff.md &&
   grep -q 'release_registry_root' Skills/release-handoff.md &&
   grep -q 'release_tag' Skills/release-handoff.md &&
   grep -q 'tag_target_commit' Skills/release-handoff.md &&
   grep -q 'SDD / TDD / PRD' Skills/release-handoff.md &&
   grep -q '已 push 的发布 tag 默认不可移动' Skills/release-handoff.md; then
  pass "Release handoff records owner, tag evidence, registry root, and landing status"
else
  fail "Release handoff must record owner, tag evidence, registry root, and landing status"
fi

if grep -q 'artifact_ownership' templates/ai-harness/project-adapter.md &&
   grep -q 'tdd_evidence_root' templates/ai-harness/project-adapter.md &&
   grep -q 'prd_draft_root' Skills/post-dev-prd-sync.md &&
   grep -q '创建额外 artifact 前必须能回答' Workflow/core.md &&
   grep -q 'artifact_policy' manifest.json; then
  pass "artifact roots are preserved and additional artifacts are consumer-driven"
else
  fail "artifact roots and consumer-driven creation policy must both be declared"
fi

if grep -q 'workflow_core' manifest.json &&
   grep -q 'outcome_evidence_repair_loop' manifest.json &&
   grep -q 'quality-loop.md' Workflow/dispatch.md &&
   grep -q '2.3.3 自动修复与停止' Workflow/core.md &&
   grep -q '普通任务直接调查、修改和验证' Workflow/dispatch.md &&
   grep -q '总控型外部 Skill 不得成为项目默认入口' Workflow/core.md; then
  pass "native outcome-driven workflow core is declared"
else
  fail "missing native outcome-driven five-dimension workflow declaration"
fi

if grep -q '规划、授权、验证、Review 和持久化分别判断' templates/docs/ai-rules-usage.md &&
   grep -q 'openspec_integration' manifest.json &&
   grep -q 'verification_policy' manifest.json &&
   grep -q '验证不是收尾阶段' Workflow/core.md &&
   grep -q 'Review 不是固定关卡' Workflow/core.md &&
   grep -q '普通任务不因 OpenSpec 存在而强制创建 change' Global-Rules/coding-rules.md; then
  pass "planning, authority, verification, review, and specification persistence are independent"
else
  fail "workflow dimensions and specification persistence must remain independently triggered"
fi

if grep -q 'project_tool_rule_entries' manifest.json &&
   grep -q 'templates/tool-rules/cursorrules.md' manifest.json &&
   grep -q 'templates/tool-rules/windsurfrules.md' manifest.json &&
   grep -q 'templates/tool-rules/rules/team-intelligence-center.md' manifest.json &&
   grep -q '\.cursorrules' tools/bootstrap-project.sh &&
   grep -q '\.windsurfrules' tools/bootstrap-project.sh &&
   grep -q '\.rules/team-intelligence-center.md' tools/bootstrap-project.sh &&
   grep -q '\.cursorrules' tools/bootstrap-project.ps1 &&
   grep -q '\.windsurfrules' tools/bootstrap-project.ps1 &&
   grep -q 'team-intelligence-center.md' tools/bootstrap-project.ps1 &&
   grep -q '先读取项目根目录 `AGENTS.md`' templates/tool-rules/cursorrules.md &&
   grep -q '先读取项目根目录 `AGENTS.md`' templates/tool-rules/windsurfrules.md &&
   grep -q '先读取项目根目录 `AGENTS.md`' templates/tool-rules/rules/team-intelligence-center.md; then
  pass "project-level tool rule entries point back to AGENTS.md"
else
  fail "project-level tool rule entries must be installed and point back to AGENTS.md"
fi

if grep -q 'post_dev_prd_sync' manifest.json &&
   grep -q '开发后 PRD 同步' Skills/post-dev-prd-sync.md &&
   grep -q '本能力不因任务完成自动触发' Skills/post-dev-prd-sync.md &&
   grep -q 'post-dev-prd-sync' Workflow/dispatch.md; then
  pass "post-development PRD sync is declared"
else
  fail "missing post-development PRD sync policy"
fi

if grep -q 'delivery_walkthrough' manifest.json &&
   grep -q '交付走查' Skills/delivery-walkthrough.md &&
   grep -q '明确消费者需要异步' Skills/delivery-walkthrough.md &&
   grep -q 'delivery-walkthrough' Workflow/dispatch.md &&
   grep -q 'delivery-walkthrough' templates/codex-global/skills/tic-delivery-walkthrough/SKILL.md; then
  pass "delivery walkthrough is declared"
else
  fail "missing delivery walkthrough policy"
fi

if grep -q 'auto_project_profile' manifest.json &&
   grep -q 'project_adapter_lifecycle' manifest.json &&
   grep -q 'package.json' tools/bootstrap-project.sh &&
   grep -q 'package.json' tools/bootstrap-project.ps1 &&
   grep -q '.gitmodules' tools/bootstrap-project.sh &&
   grep -q '.gitmodules' tools/bootstrap-project.ps1 &&
   grep -q 'project-adapter-maintainer' Skills/tic-workflow-orchestrator.md; then
  pass "bootstrap scaffolds project adapter profiles and routes later maintenance safely"
else
  fail "bootstrap must scaffold adapter profiles, detect workspaces, and route later maintenance safely"
fi

if grep -q 'skills_reference_only_by_default' manifest.json &&
   grep -q 'skill_contract_schema' manifest.json &&
   grep -q 'skill_lifecycle' manifest.json &&
   grep -q 'Skills 默认从解析出的规则源读取' templates/docs/ai-rules-usage.md &&
   grep -q '不自动差量复制到项目本地 skills' templates/docs/ai-rules-usage.md; then
  pass "skills distribution is reference-only by default"
else
  fail "skills distribution policy must avoid automatic local/global copying and declare lifecycle contracts"
fi

if grep -q '"api-contract-freezer"[[:space:]]*:[[:space:]]*"contract-handoff"' manifest.json &&
   grep -q '"fe-be-handoff"[[:space:]]*:[[:space:]]*"contract-handoff"' manifest.json &&
   grep -q '"conflict-arbiter"[[:space:]]*:[[:space:]]*"shared-domain-arbiter"' manifest.json &&
   grep -q '"release-ops-handoff"[[:space:]]*:[[:space:]]*"release-handoff"' manifest.json &&
   grep -q '"release-train-handoff"[[:space:]]*:[[:space:]]*"release-handoff"' manifest.json &&
   grep -q 'candidate-rule-extractor' manifest.json &&
   grep -q '"checklists"' manifest.json &&
   grep -q 'prd-review-checklist' manifest.json &&
   grep -q '"rule_templates"' manifest.json &&
   grep -q 'session-snapshot-manager' manifest.json &&
   grep -q '"compatibility_removal_target"[[:space:]]*:[[:space:]]*"0.6.0"' manifest.json; then
  pass "skill lifecycle aliases, subflows, checklists, and rule templates are declared"
else
  fail "missing skill lifecycle classification or compatibility removal target"
fi

if grep -q 'one_command_user_update' manifest.json &&
   grep -q 'stable_update_policy' manifest.json &&
   grep -q 'UPDATE_CHANNEL="stable"' tools/update.sh &&
   grep -q 'latest_semver_tag' tools/update.sh &&
   grep -q 'TargetRef' tools/update.ps1 &&
   grep -q -- '--channel current' USAGE.md &&
   grep -q -- "--ref $published_version" USAGE.md &&
   grep -q -- "--ref $published_version" docs/automation.md &&
   grep -q 'install-codex-global.sh' tools/update.sh &&
   grep -q 'install.sh' tools/update.sh; then
  pass "stable, current, and explicit-ref update paths are declared"
else
  fail "update path must support stable, current, and explicit-ref sources before refreshing wrappers and projects"
fi

codex_wrapper_count="$(find templates/codex-global/skills -mindepth 2 -maxdepth 2 -type f -name 'SKILL.md' | wc -l | tr -d '[:space:]')"
if [ "$codex_wrapper_count" -ge 17 ] && grep -q 'codex_global_loader' manifest.json && grep -q '优先遵守当前项目' templates/codex-global/AGENTS.md && grep -q '只有用户明确调用 TIC' templates/codex-global/AGENTS.md && grep -q '.tic-rules.local' templates/codex-global/AGENTS.md && grep -q 'Do not copy TIC Skills' templates/codex-global/skills/tic-post-dev-prd-sync/SKILL.md && grep -q '<rules_dir>/Skills/prd-author.md' templates/codex-global/skills/tic-prd-author/SKILL.md && grep -q '<rules_dir>/Skills/prd-review-checklist.md' templates/codex-global/skills/tic-prd-review/SKILL.md && grep -q 'tic-delivery-walkthrough' templates/codex-global/skills/tic-delivery-walkthrough/SKILL.md && grep -q 'tic-git-flow-operator' templates/codex-global/skills/tic-git-flow-operator/SKILL.md && grep -q 'tic-workflow-orchestrator' templates/codex-global/skills/tic-workflow-orchestrator/SKILL.md && grep -q 'tic-contract-handoff' templates/codex-global/skills/tic-contract-handoff/SKILL.md && grep -q 'tic-release-handoff' templates/codex-global/skills/tic-release-handoff/SKILL.md && grep -q 'tic-shared-domain-arbiter' templates/codex-global/skills/tic-shared-domain-arbiter/SKILL.md && grep -q 'project-adapter-maintainer' templates/codex-global/skills/tic-project-adapter-maintainer/SKILL.md && grep -q '<rules_dir>/Skills/e2e-verification.md' templates/codex-global/skills/tic-e2e-verification/SKILL.md && grep -q '<rules_dir>/Skills/collaboration-memory-maintainer.md' templates/codex-global/skills/tic-collaboration-memory-maintainer/SKILL.md && grep -q 'TIC_CODEX_GLOBAL_BEGIN' tools/install-codex-global.sh; then
  pass "Codex global loader is wrapper-only and project-first"
else
  fail "Codex global loader must stay wrapper-only and project-first"
fi

codex_install_tmp="$(mktemp -d)"
mkdir -p \
  "$codex_install_tmp/skills/git-flow-operator" \
  "$codex_install_tmp/skills/release-ops-handoff" \
  "$codex_install_tmp/skills/release-train-handoff" \
  "$codex_install_tmp/skills/project-owned-skill"
cat > "$codex_install_tmp/skills/git-flow-operator/SKILL.md" <<'EOF'
---
name: git-flow-operator
description: Use when starting work, creating feature/release/hotfix branches, or coordinating Git Flow.
---

# Git Flow Operator（分支与发版合并操作技能）

- 服务角色：**PM / Tech Lead / Release Manager**
EOF
cat > "$codex_install_tmp/skills/release-ops-handoff/SKILL.md" <<'EOF'
---
name: release-ops-handoff
description: Generate post-development release handoff packages that connect R&D completion to operations deployment and business operations usage.
---

# Release Ops Handoff
EOF
cat > "$codex_install_tmp/skills/release-train-handoff/SKILL.md" <<'EOF'
---
name: release-train-handoff
description: Use when planning or documenting full releases, release trains, multi-project or multi-service launch batches.
---

# Release Train Handoff
EOF
printf '%s\n' '---' 'name: project-owned-skill' \
  'description: Use when the user requests the project-owned workflow.' \
  '---' '# Project-owned Skill' > \
  "$codex_install_tmp/skills/project-owned-skill/SKILL.md"
global_legacy_test_manifest="$codex_install_tmp/global-legacy-skill-manifest.sha256"
for skill_name in git-flow-operator release-ops-handoff release-train-handoff; do
  skill_dir="$codex_install_tmp/skills/$skill_name"
  find "$skill_dir" -type f -print | sort | while read -r skill_asset; do
    relative_asset="${skill_asset#$skill_dir/}"
    asset_hash="$(sha256_file "$skill_asset")"
    printf '%s|fixture|%s|%s\n' \
      "$skill_name" "$asset_hash" "$relative_asset"
  done
done > "$global_legacy_test_manifest"
cp -R "$codex_install_tmp/skills/release-ops-handoff" \
  "$codex_install_tmp/expected-release-ops-handoff"
cp -R "$codex_install_tmp/skills/release-train-handoff" \
  "$codex_install_tmp/expected-release-train-handoff"
printf 'CUSTOM_SENTINEL\n' > \
  "$codex_install_tmp/skills/git-flow-operator/CUSTOM_SENTINEL.md"
if TIC_LEGACY_SKILL_MANIFEST="$global_legacy_test_manifest" \
   bash tools/install-codex-global.sh --yes --rules-dir "$PACKAGE_ROOT" \
     --codex-home "$codex_install_tmp" >/dev/null &&
   grep -Fq "规则版本：\`$version_file\`" "$codex_install_tmp/AGENTS.md" &&
   grep -q 'TIC_CODEX_GLOBAL_BEGIN' "$codex_install_tmp/AGENTS.md" &&
   grep -q '<rules_dir>/Skills/prd-author.md' \
     "$codex_install_tmp/skills/tic-prd-author/SKILL.md" &&
   grep -q '<rules_dir>/Skills/prd-review-checklist.md' \
     "$codex_install_tmp/skills/tic-prd-review/SKILL.md" &&
   grep -q '<rules_dir>/Skills/collaboration-memory-maintainer.md' \
     "$codex_install_tmp/skills/tic-collaboration-memory-maintainer/SKILL.md" &&
   grep -Fq "$PACKAGE_ROOT/tools/resolve-rules.sh" "$codex_install_tmp/skills/tic-prd-author/SKILL.md" &&
   ! grep -Fq '{{TIC_' "$codex_install_tmp/AGENTS.md" "$codex_install_tmp/skills"/tic-*/SKILL.md &&
   grep -q 'CUSTOM_SENTINEL' \
     "$codex_install_tmp/skills/git-flow-operator/CUSTOM_SENTINEL.md" &&
   [ ! -e "$codex_install_tmp/skills/release-ops-handoff" ] &&
   [ ! -e "$codex_install_tmp/skills/release-train-handoff" ] &&
   [ -f "$codex_install_tmp/skills/project-owned-skill/SKILL.md" ] &&
   release_ops_backup="$(find "$codex_install_tmp/.tic-backups" -type d \
     -path '*/skills/release-ops-handoff' | sed -n '1p')" &&
   release_train_backup="$(find "$codex_install_tmp/.tic-backups" -type d \
     -path '*/skills/release-train-handoff' | sed -n '1p')" &&
   [ -n "$release_ops_backup" ] && [ -n "$release_train_backup" ] &&
   diff -qr "$codex_install_tmp/expected-release-ops-handoff" \
     "$release_ops_backup" >/dev/null &&
   diff -qr "$codex_install_tmp/expected-release-train-handoff" \
     "$release_train_backup" >/dev/null; then
  pass "Codex global install renders wrappers and removes backed-up legacy TIC skills"
else
  fail "Codex global install must render current wrappers and remove only known legacy TIC skills"
fi
rm -rf "$codex_install_tmp"

codex_dry_run_parent="$(mktemp -d)"
codex_dry_run_target="$codex_dry_run_parent/nonexistent-codex-home"
if bash tools/install-codex-global.sh --dry-run --rules-dir "$PACKAGE_ROOT" \
     --codex-home "$codex_dry_run_target" >/dev/null &&
   [ ! -e "$codex_dry_run_target" ]; then
  pass "Codex global --dry-run stays strictly read-only without creating target directory"
else
  fail "Codex global --dry-run must not create target directory or files"
fi
rm -rf "$codex_dry_run_parent"

if grep -q 'e2e_verification' manifest.json &&
   grep -q 'e2e-verification' manifest.json &&
   grep -q 'e2e-verification' Workflow/dispatch.md &&
   grep -q '局部测试不足以证明关键旅程' Workflow/dispatch.md &&
   grep -q '^verification:$' templates/ai-harness/project-adapter.md &&
   grep -q '^  e2e:$' templates/ai-harness/project-adapter.md &&
   grep -q 'auth_state_path:' templates/ai-harness/project-adapter.md &&
   grep -q 'auth_state_policy: local-only' templates/ai-harness/project-adapter.md &&
   grep -q 'cleanup_command:' tools/bootstrap-project.sh &&
   grep -q 'cleanup_command:' tools/bootstrap-project.ps1 &&
   grep -q '项目原生优先' Skills/e2e-verification.md &&
   grep -q 'partial.*blocked.*waived' Skills/e2e-verification.md &&
   grep -q 'E2E gate' Skills/release-handoff.md &&
   grep -q 'UI 改动在环境可运行时核对真实界面' Workflow/dispatch.md; then
  pass "risk-based E2E verification gate is tool-neutral, adapter-driven, and evidence-aware"
else
  fail "E2E verification policy, routing, adapter schema, wrapper, or safety evidence contract is incomplete"
fi

if grep -q 'core.md.*§4.1' Workflow/dispatch.md &&
   grep -q 'mode=extract' Skills/collaboration-memory-maintainer.md &&
   grep -q '提取 0～5 条候选' Skills/collaboration-memory-maintainer.md &&
   ! grep -q '3～5 条候选' Skills/collaboration-memory-maintainer.md &&
   grep -q 'mode=reconcile' Skills/collaboration-memory-maintainer.md &&
   grep -q 'review_after' Skills/collaboration-memory-maintainer.md &&
   grep -q '原始聊天' Skills/collaboration-memory-maintainer.md &&
   grep -q '明确授权' Skills/collaboration-memory-maintainer.md &&
   grep -q 'memory_root:' templates/ai-harness/project-adapter.md &&
   grep -q '.tic/local/' tools/bootstrap-project.sh &&
   grep -q '.tic/local/' tools/bootstrap-project.ps1; then
  pass "collaboration memory separates scoped reads from explicit maintenance and preserves lifecycle controls"
else
  fail "collaboration memory skill, privacy boundary, lifecycle, adapter root, or explicit activation is incomplete"
fi

if grep -q 'codegraph_optional' manifest.json &&
   grep -q 'does not install CodeGraph' tools/codegraph-helper.sh &&
   grep -q '不会通过 npx 自动下载或安装 CodeGraph' tools/codegraph-helper.sh &&
   grep -q '不会通过 npx 自动下载或安装 CodeGraph' tools/codegraph-helper.ps1 &&
   grep -q '不替代 SDD + TDD' tools/codegraph-helper.sh &&
   grep -q '不替代 SDD + TDD' tools/codegraph-helper.ps1 &&
   ! grep -q 'npx codegraph' tools/codegraph-helper.sh tools/codegraph-helper.ps1 docs/automation.md; then
  pass "CodeGraph helper is optional and non-core"
else
  fail "CodeGraph helper must remain optional, non-core, and avoid implicit npx installation"
fi

if grep -q 'ui_visual_verification' manifest.json &&
   grep -q 'ui_design_skill_routing' manifest.json &&
   grep -q 'UI 改动在环境可运行时核对真实界面' Workflow/dispatch.md &&
   grep -q '在可运行环境中实际检查' Workflow/core.md; then
  pass "UI changes require real interface verification when risk warrants"
else
  fail "missing capability-based UI design routing or real interface verification policy"
fi

if grep -q '轻量规则' templates/AGENTS.md && grep -q 'AI 规则使用说明' templates/docs/ai-rules-usage.md && grep -q '项目适配说明' templates/ai-harness/project-adapter.md && grep -q '轻量自动化设计' docs/automation.md; then
  pass "generated Markdown templates are Chinese-first"
else
  fail "generated Markdown templates must be Chinese-first"
fi

if grep -q 'no_git_hooks_by_default' manifest.json &&
   grep -q 'task_context_has_no_mandatory_artifacts' manifest.json &&
   grep -q 'external_method_skills' manifest.json &&
   grep -q 'umbrella_workflow_skills_are_not_default_entrypoints' manifest.json; then
  pass "manifest records lightweight exclusions"
else
  fail "manifest does not record lightweight exclusions"
fi

if grep -Fxq '.omx/' .gitignore &&
   grep -Fxq '.superpowers/' .gitignore &&
   grep -Fxq '.tic/agent-runs/' .gitignore &&
   grep -Fxq '.tic/local/' .gitignore; then
  pass "agent runtime and personal collaboration memory are gitignored"
else
  fail ".omx, .superpowers, .tic/agent-runs, and .tic/local must remain local-only"
fi

canonical_skill_files=(
  Skills/task-decomposer.md
  Skills/prd-author.md
  Skills/code-investigator.md
  Skills/contract-handoff.md
  Skills/shared-domain-arbiter.md
  Skills/agent-session-protocol.md
  Skills/e2e-verification.md
  Skills/delivery-walkthrough.md
  Skills/release-handoff.md
  Skills/post-dev-prd-sync.md
  Skills/changelog-writer.md
  Skills/git-flow-operator.md
  Skills/project-governance-bootstrap.md
  Skills/project-adapter-maintainer.md
  Skills/collaboration-memory-maintainer.md
)

legacy_skill_scan="$(mktemp)"
grep -nE 'effective_tier|Effective tier|CP-[0-9]|CI → PM|PM → CI|PM 拆解|QA → DS|DS → main-prd|推荐链路|总控 Agent' \
  "${canonical_skill_files[@]}" > "$legacy_skill_scan" || true
if [ -s "$legacy_skill_scan" ]; then
  fail "canonical skills retain legacy tier, phase, or role-pipeline language: $(head -8 "$legacy_skill_scan" | tr '\n' '; ')"
else
  pass "canonical skills are capability methods rather than a role or phase pipeline"
fi
rm -f "$legacy_skill_scan"

oversized_skill_scan="$(mktemp)"
for skill_file in "${canonical_skill_files[@]}"; do
  skill_lines="$(wc -l < "$skill_file" | tr -d '[:space:]')"
  if [ "$skill_lines" -gt 180 ]; then
    printf '%s:%s\n' "$skill_file" "$skill_lines" >> "$oversized_skill_scan"
  fi
done
if [ -s "$oversized_skill_scan" ]; then
  fail "canonical skills exceed the 180-line progressive-disclosure budget: $(tr '\n' '; ' < "$oversized_skill_scan")"
else
  pass "canonical skills keep their primary instructions within the progressive-disclosure budget"
fi
rm -f "$oversized_skill_scan"

wrapper_description_scan="$(mktemp)"
grep -nE '^description: (Compatibility wrapper|Use before|Use after)|before non-trivial changes|needs to modify shared domains|requires .*user confirmation' \
  templates/codex-global/skills/*/SKILL.md > "$wrapper_description_scan" || true
if [ -s "$wrapper_description_scan" ]; then
  fail "Codex wrapper descriptions over-trigger or encode workflow order: $(head -8 "$wrapper_description_scan" | tr '\n' '; ')"
else
  pass "Codex wrapper descriptions mirror activation facts without workflow ordering"
fi
rm -f "$wrapper_description_scan"

wrapper_description_count="$(grep -h '^description: Use when ' templates/codex-global/skills/*/SKILL.md | wc -l | tr -d '[:space:]')"
if [ "$wrapper_description_count" -eq "$codex_wrapper_count" ] &&
   ! grep -R -nE 'continue with an evidence-based PRD update draft: collect|git fetch --all --prune --tags' \
     templates/codex-global/skills Skills Global-Rules/coding-rules.md README.md USAGE.md >/dev/null 2>&1; then
  pass "every global wrapper exposes a fact-shaped trigger and avoids legacy artifact or fetch-all fallbacks"
else
  fail "all global wrapper descriptions must start with a fact-shaped trigger and avoid legacy fallbacks"
fi

if scenario_matches explicit-git-release \
     '"capabilities": \["git-flow-operator", "release-handoff"\]' \
     '"additional_confirmation": false' &&
   scenario_matches shared-file-single-owner \
     '"capabilities": \[\]' &&
   scenario_matches implementation-summary-enough \
     '"capabilities": \[\]' &&
   scenario_matches product-fact-without-prd-consumer \
     '"capabilities": \[\]' &&
   scenario_matches focused-code-investigation \
     '"capabilities": \["code-investigator"\]'; then
  pass "capability scenarios cover positive triggers and keyword-shaped non-triggers"
else
  fail "capability scenarios must prove exact triggers, non-triggers, and non-redundant Git authorization"
fi

python_runner=""
while IFS= read -r interpreter; do
  # Some launchers exit successfully without running Python. Require actual output.
  if probe="$("$interpreter" -c 'import sys; print("ready" if sys.version_info >= (3, 9) else "old")' 2>/dev/null)" &&
     [ "$probe" = ready ]; then
    python_runner="$interpreter"
    break
  fi
done < <(type -ap python3 2>/dev/null || true)
if [ -n "$python_runner" ]; then
  if "$python_runner" tools/test-release-check.py; then
    pass "isolated Git release, remote drift, deployment evidence and back-merge fixtures pass"
  else
    fail "release verification fixtures failed"
  fi
  if "$python_runner" tools/test-rule-discovery.py; then
    pass "rule discovery isolates projects and repeat installs preserve custom instructions"
  else
    fail "project rule discovery and refresh fixtures failed"
  fi
  if "$python_runner" tools/test-development-chain.py; then
    pass "development chain bootstrap and available OpenSpec CLI fixtures pass"
  else
    fail "development chain fixtures failed"
  fi
  for suite in release-lifecycle worktree-closeout connected-update engineering-baseline design-readiness delivery-loop git-advice workflow-integrity; do
    if "$python_runner" "tools/test-$suite.py"; then
      pass "$suite regression suite"
    else
      fail "$suite regression suite failed"
    fi
  done
  if ! command -v openspec >/dev/null 2>&1; then
    warn "OpenSpec unavailable; development chain CLI fixtures skipped, no integration claim"
  fi
else
  warn "Python 3.9+ unavailable; release, rule discovery and development chain runtime fixtures were not run"
fi

if [ -d tools/delivery-checks/node_modules/ajv ] && command -v node >/dev/null 2>&1; then
  if (cd tools/delivery-checks && node --test gate.test.mjs loop.test.mjs codex.test.mjs antigravity.test.mjs goals.test.mjs install-codex.test.mjs install-antigravity.test.mjs); then
    pass "delivery evidence and bounded repair loop"
  else
    fail "delivery evidence or repair regression"
  fi
else
  warn "optional delivery tools unavailable; Node acceptance tests not exercised"
fi

if [ "$failures" -eq 0 ]; then
  printf '\nValidation passed.\n'
  if [ "$warnings" -gt 0 ]; then
    printf 'Validation warnings: %s.\n' "$warnings"
  fi
else
  printf '\nValidation failed with %s issue(s).\n' "$failures" >&2
  exit 1
fi
