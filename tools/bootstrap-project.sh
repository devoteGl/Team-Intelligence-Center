#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_ROOT="$PWD"
DRY_RUN=0
YES=0
FORCE=0
REGENERATE_ADAPTER=0
RULES_DIR=""
STAMP="$(date +%Y%m%d%H%M%S)"
LEGACY_SKILL_MANIFEST="${TIC_LEGACY_SKILL_MANIFEST:-$PACKAGE_ROOT/tools/legacy-tic-skill-bundles.sha256}"

usage() {
  cat <<'USAGE'
Usage:
  bash tools/bootstrap-project.sh [--dry-run] [--yes] [--force] [--regenerate-adapter] [--rules-dir PATH] [PROJECT_ROOT]

Options:
  --dry-run        Show planned writes without changing files.
  --yes, -y        Skip interactive confirmation.
  --force          Refresh recognized generated files; preserve customized files and the project adapter.
  --regenerate-adapter
                   Replace an existing project adapter with a newly detected profile after backup.
  --rules-dir PATH Path to Team-Intelligence-Center. Project-local paths are recorded as relative; external paths are written only to .tic-rules.local.
  --help, -h       Show this help.
USAGE
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --yes|-y)
      YES=1
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --regenerate-adapter)
      REGENERATE_ADAPTER=1
      shift
      ;;
    --rules-dir)
      RULES_DIR="${2:-}"
      if [ -z "$RULES_DIR" ]; then
        echo "--rules-dir requires a path" >&2
        exit 1
      fi
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      PROJECT_ROOT="$1"
      shift
      ;;
  esac
done

if [ ! -d "$PROJECT_ROOT" ]; then
  echo "Project root does not exist: $PROJECT_ROOT" >&2
  exit 1
fi

PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"
RULES_DIR="${RULES_DIR:-$PACKAGE_ROOT}"
RULES_DIR="$(cd "$RULES_DIR" && pwd)"
VERSION="$(tr -d '[:space:]' < "$PACKAGE_ROOT/VERSION" 2>/dev/null || echo unknown)"
PACKAGE_ID="Team_Intelligence_Center_${VERSION}"
BEGIN_MARKER="<!-- TIC_LIGHT_AUTOMATION_BEGIN -->"
END_MARKER="<!-- TIC_LIGHT_AUTOMATION_END -->"

RULES_SOURCE_MODE="local_config"
RULES_PROJECT_PATH=""
if [ "$RULES_DIR" = "$PROJECT_ROOT" ]; then
  RULES_SOURCE_MODE="project_relative"
  RULES_PROJECT_PATH="."
else
  case "$RULES_DIR/" in
    "$PROJECT_ROOT/"*)
      RULES_SOURCE_MODE="project_relative"
      RULES_PROJECT_PATH="${RULES_DIR#$PROJECT_ROOT/}"
      ;;
  esac
fi

if [ "$DRY_RUN" -eq 0 ] && [ "$YES" -eq 0 ] && [ -t 0 ]; then
  printf 'Install Team-Intelligence-Center lightweight rules into %s? [y/N] ' "$PROJECT_ROOT"
  read -r answer
  case "$answer" in
    y|Y|yes|YES)
      ;;
    *)
      echo "Cancelled before writing."
      exit 1
      ;;
  esac
fi

planned=()

plan() {
  planned+=("$1")
}

render_template() {
  local src="$1"
  TIC_RULES_DIR="$RULES_DIR" TIC_VERSION="$VERSION" perl -pe '
    s/\{\{TIC_RULES_DIR\}\}/$ENV{TIC_RULES_DIR}/g;
    s/\{\{TIC_VERSION\}\}/$ENV{TIC_VERSION}/g;
  ' "$src"
}

backup_file() {
  local target="$1"
  local rel="${target#$PROJECT_ROOT/}"
  local backup="$PROJECT_ROOT/.tic-backups/$STAMP/$rel"
  mkdir -p "$(dirname "$backup")"
  cp "$target" "$backup"
}

backup_path() {
  local target="$1"
  local rel="${target#$PROJECT_ROOT/}"
  local backup="$PROJECT_ROOT/.tic-backups/$STAMP/$rel"
  mkdir -p "$(dirname "$backup")"
  if [ -d "$target" ]; then
    cp -R "$target" "$backup"
  else
    cp "$target" "$backup"
  fi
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

legacy_skill_bundle_matches() {
  local skill_name="$1"
  local skill_dir="$2"
  local actual_count bundle_id expected_count matched
  local entry_skill entry_bundle expected_hash relative_asset skill_asset actual_hash

  [ -f "$LEGACY_SKILL_MANIFEST" ] || return 1
  actual_count="$(find "$skill_dir" \( -type f -o -type l \) | wc -l | tr -d '[:space:]')"

  while IFS= read -r bundle_id; do
    [ -n "$bundle_id" ] || continue
    expected_count="$(awk -F'|' -v skill="$skill_name" -v bundle="$bundle_id" \
      '$1 == skill && $2 == bundle { count++ } END { print count + 0 }' \
      "$LEGACY_SKILL_MANIFEST")"
    [ "$actual_count" = "$expected_count" ] || continue

    matched=1
    while IFS='|' read -r entry_skill entry_bundle expected_hash relative_asset; do
      case "$relative_asset" in
        ""|/*|../*|*/../*)
          matched=0
          break
          ;;
      esac
      skill_asset="$skill_dir/$relative_asset"
      if [ ! -f "$skill_asset" ] || [ -L "$skill_asset" ]; then
        matched=0
        break
      fi
      actual_hash="$(sha256_file "$skill_asset")" || {
        matched=0
        break
      }
      if [ "$actual_hash" != "$expected_hash" ]; then
        matched=0
        break
      fi
    done < <(awk -F'|' -v skill="$skill_name" -v bundle="$bundle_id" \
      '$1 == skill && $2 == bundle { print }' "$LEGACY_SKILL_MANIFEST")

    if [ "$matched" -eq 1 ]; then
      return 0
    fi
  done < <(awk -F'|' -v skill="$skill_name" \
    '$1 == skill { print $2 }' "$LEGACY_SKILL_MANIFEST" | sort -u)

  return 1
}

remove_legacy_tic_codex_skill() {
  local skill_name="$1"
  local skill_dir="$PROJECT_ROOT/.codex/skills/$skill_name"
  local skill_file="$skill_dir/SKILL.md"

  if [ ! -f "$skill_file" ] ||
     ! grep -Fq "name: $skill_name" "$skill_file"; then
    return
  fi

  if ! legacy_skill_bundle_matches "$skill_name" "$skill_dir"; then
    plan "preserve unrecognized or customized skill bundle .codex/skills/$skill_name"
    return
  fi

  plan "remove backed-up legacy TIC skill bundle .codex/skills/$skill_name"
  if [ "$DRY_RUN" -eq 0 ]; then
    backup_path "$skill_dir"
    rm -rf "$skill_dir"
  fi
}

migrate_legacy_tic_codex_skills() {
  remove_legacy_tic_codex_skill "release-train-handoff"
  remove_legacy_tic_codex_skill "git-flow-operator"
}

normalize_managed_text() {
  TIC_NORMALIZE_DIR="$RULES_DIR" perl -0777 -pe '
    s/\r\n/\n/g; s/^\xEF\xBB\xBF//;
    s/\Q$ENV{TIC_NORMALIZE_DIR}\E/{{TIC_RULES_DIR}}/g;
    s/^((?:Rules source:|规则来源：)[ \t]*`)[^`\r\n]*`/${1}{{TIC_RULES_DIR}}`/mg;
    s/^((?:Rules version:|规则版本：)[ \t]*`)[0-9]+\.[0-9]+\.[0-9]+`/${1}{{TIC_VERSION}}`/mg;
    s/^\s+|\s+$//g;
  ' "$1"
}

known_managed_template() {
  local target="$1" template="$2" normalized actual current
  normalized="$(mktemp)"
  normalize_managed_text "$target" > "$normalized"
  actual="$(sha256_file "$normalized")"
  normalize_managed_text "$PACKAGE_ROOT/$template" > "$normalized"
  current="$(sha256_file "$normalized")"
  rm -f "$normalized"
  [ "$actual" = "$current" ] ||
    grep -Fxq "$template|$actual" "$PACKAGE_ROOT/tools/managed-template-history.sha256"
}

engineering_sources() {
  local name
  render_template "$PACKAGE_ROOT/templates/ai-harness/engineering-baseline.md"
  printf '\n已发现的规范候选（读取后核实适用范围）：\n'
  for name in AGENTS.md CLAUDE.md GEMINI.md CODING_STANDARDS.md CONTRIBUTING.md docs/CODING_STANDARDS.md; do
    if [ -f "$PROJECT_ROOT/$name" ]; then
      printf -- '- [%s](../%s)\n' "$name" "$name"
    fi
  done
}

merge_agents() {
  local template="$PACKAGE_ROOT/templates/AGENTS.md"
  local target="$PROJECT_ROOT/AGENTS.md"
  local rendered block tmp

  if [ -L "$target" ]; then
    plan "preserve linked AGENTS.md"
    return
  fi
  if [ -f "$target" ] && ! BEGIN="$BEGIN_MARKER" END="$END_MARKER" perl -0777 -ne '
    my $starts = () = /\Q$ENV{BEGIN}\E/g;
    my $ends = () = /\Q$ENV{END}\E/g;
    exit 1 if ($starts || $ends) && !($starts == 1 && $ends == 1 && /\Q$ENV{BEGIN}\E.*?\Q$ENV{END}\E/s);
  ' "$target"; then
    plan "preserve malformed or duplicate TIC markers in AGENTS.md"
    return
  fi
  rendered="$(mktemp)"
  block="$(mktemp)"
  tmp="$(mktemp)"
  render_template "$template" > "$rendered"
  {
    printf '%s\n' "$BEGIN_MARKER"
    cat "$rendered"
    printf '%s\n' "$END_MARKER"
  } > "$block"

  if [ ! -e "$target" ]; then
    plan "create AGENTS.md"
    if [ "$DRY_RUN" -eq 0 ]; then
      cp "$block" "$target"
    fi
  elif grep -Fq "$BEGIN_MARKER" "$target" && grep -Fq "$END_MARKER" "$target"; then
    BEGIN="$BEGIN_MARKER" END="$END_MARKER" perl -0777 -ne '
      if (/\Q$ENV{BEGIN}\E(.*?)\Q$ENV{END}\E/s) { print $1 }
    ' "$target" > "$tmp"
    if ! known_managed_template "$tmp" "templates/AGENTS.md"; then
      plan "preserve customized TIC block in AGENTS.md; review project restrictions before migration"
      rm -f "$rendered" "$block" "$tmp"
      return
    fi
    plan "replace TIC block in AGENTS.md"
    if [ "$DRY_RUN" -eq 0 ]; then
      backup_file "$target"
      BLOCK_FILE="$block" BEGIN="$BEGIN_MARKER" END="$END_MARKER" perl -0pi -e '
        my $block_file = $ENV{"BLOCK_FILE"};
        my $begin = quotemeta($ENV{"BEGIN"});
        my $end = quotemeta($ENV{"END"});
        open my $fh, "<", $block_file or die $!;
        local $/;
        my $block = <$fh>;
        $block =~ s/\n\z//;
        s/$begin.*?$end/$block/s;
        s/($end\r?\n)(?:[ \t]*\r?\n)+\z/$1/;
      ' "$target"
    fi
  else
    plan "append TIC block to AGENTS.md"
    if [ "$DRY_RUN" -eq 0 ]; then
      backup_file "$target"
      {
        cat "$target"
        printf '\n\n'
        cat "$block"
      } > "$tmp"
      mv "$tmp" "$target"
    fi
  fi

  rm -f "$rendered" "$block" "$tmp"
}

install_template_file() {
  local src="$1"
  local dst="$2"
  local rel="${dst#$PROJECT_ROOT/}"

  if [ -L "$dst" ]; then
    plan "preserve linked template $rel"
    return
  fi
  if [ -e "$dst" ] && [ "$FORCE" -eq 0 ]; then
    plan "skip existing $rel"
    return
  fi

  if [ -e "$dst" ] && ! known_managed_template "$dst" "${src#$PACKAGE_ROOT/}"; then
    plan "preserve customized template $rel"
    return
  fi

  if [ -e "$dst" ]; then
    plan "overwrite $rel with backup"
  else
    plan "create $rel"
  fi

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ]; then
      backup_file "$dst"
    fi
    render_template "$src" > "$dst"
  fi
}

install_preserved_template_file() {
  local src="$1"
  local dst="$2"
  local rel="${dst#$PROJECT_ROOT/}"

  if [ -e "$dst" ]; then
    plan "preserve existing $rel"
    return
  fi

  plan "create $rel"
  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$(dirname "$dst")"
    render_template "$src" > "$dst"
  fi
}

detect_package_manager() {
  if [ -f "$PROJECT_ROOT/pnpm-lock.yaml" ]; then
    printf 'pnpm'
  elif [ -f "$PROJECT_ROOT/yarn.lock" ]; then
    printf 'yarn'
  elif [ -f "$PROJECT_ROOT/package-lock.json" ]; then
    printf 'npm'
  elif [ -f "$PROJECT_ROOT/bun.lockb" ] || [ -f "$PROJECT_ROOT/bun.lock" ]; then
    printf 'bun'
  elif [ -f "$PROJECT_ROOT/package.json" ]; then
    printf 'npm 或项目约定'
  else
    printf '未检测到 Node 包管理器'
  fi
}

detect_stack_files() {
  local files=(
    "package.json"
    "pnpm-workspace.yaml"
    "turbo.json"
    "vite.config.ts"
    "vite.config.js"
    "next.config.js"
    "nuxt.config.ts"
    "tsconfig.json"
    "pyproject.toml"
    "requirements.txt"
    "go.mod"
    "pom.xml"
    "build.gradle"
    "Cargo.toml"
    "Dockerfile"
    "docker-compose.yml"
  )
  local found=()
  local file
  for file in "${files[@]}"; do
    if [ -e "$PROJECT_ROOT/$file" ]; then
      found+=("\`$file\`")
    fi
  done
  if [ "${#found[@]}" -eq 0 ]; then
    printf '未检测到常见技术栈文件'
  else
    local IFS='、'
    printf '%s' "${found[*]}"
  fi
}

detect_submodule_paths() {
  if [ ! -f "$PROJECT_ROOT/.gitmodules" ]; then
    return
  fi

  awk '
    /^[[:space:]]*path[[:space:]]*=/ {
      sub(/^[^=]*=[[:space:]]*/, "")
      sub(/[[:space:]]*$/, "")
      if (length($0) > 0) print
    }
  ' "$PROJECT_ROOT/.gitmodules"
}

detect_common_dirs() {
  local dirs=(src app apps packages components pages router routes api server backend frontend web admin miniapp tests test docs config scripts)
  local found=()
  local dir submodule display
  for dir in "${dirs[@]}"; do
    if [ -d "$PROJECT_ROOT/$dir" ]; then
      found+=("\`$dir/\`")
    fi
  done
  while IFS= read -r submodule; do
    [ -n "$submodule" ] || continue
    [ -d "$PROJECT_ROOT/$submodule" ] || continue
    display="\`$submodule/\`"
    case " ${found[*]} " in
      *" $display "*)
        ;;
      *)
        found+=("$display")
        ;;
    esac
  done < <(detect_submodule_paths)
  if [ "${#found[@]}" -eq 0 ]; then
    printf '未检测到常见模块目录'
  else
    local IFS='、'
    printf '%s' "${found[*]}"
  fi
}

detect_workspace_owner_type() {
  if [ -f "$PROJECT_ROOT/.gitmodules" ] ||
     [ -f "$PROJECT_ROOT/pnpm-workspace.yaml" ] ||
     [ -d "$PROJECT_ROOT/apps" ] ||
     [ -d "$PROJECT_ROOT/packages" ]; then
    printf 'workspace'
  else
    printf 'project'
  fi
}

detect_monorepo_summary() {
  local parts=()
  local submodules=()
  local submodule

  while IFS= read -r submodule; do
    [ -n "$submodule" ] && submodules+=("\`$submodule/\`")
  done < <(detect_submodule_paths)
  if [ "${#submodules[@]}" -gt 0 ]; then
    local IFS='、'
    parts+=("检测到 \`.gitmodules\`，子项目 ${submodules[*]}")
  fi
  if [ -f "$PROJECT_ROOT/pnpm-workspace.yaml" ]; then
    parts+=("检测到 \`pnpm-workspace.yaml\`")
  fi
  if [ -d "$PROJECT_ROOT/apps" ]; then
    parts+=("检测到 \`apps/\`")
  fi
  if [ -d "$PROJECT_ROOT/packages" ]; then
    parts+=("检测到 \`packages/\`")
  fi

  if [ "${#parts[@]}" -eq 0 ]; then
    printf '未检测到常见 monorepo 或多仓工作区结构'
  else
    local IFS='；'
    printf '%s' "${parts[*]}"
  fi
}

yaml_double_quote() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '%s' "$value"
}

detect_child_projects_yaml() {
  local paths=()
  local submodule
  while IFS= read -r submodule; do
    [ -n "$submodule" ] && paths+=("$submodule")
  done < <(detect_submodule_paths)

  if [ "${#paths[@]}" -eq 0 ]; then
    printf ' []'
    return
  fi

  printf '\n'
  for submodule in "${paths[@]}"; do
    printf '    - "%s"\n' "$(yaml_double_quote "$submodule")"
  done
}

node_version_summary() {
  local parts=()
  if [ -f "$PROJECT_ROOT/.nvmrc" ]; then
    parts+=(".nvmrc=$(tr -d '[:space:]' < "$PROJECT_ROOT/.nvmrc")")
  fi
  if [ -f "$PROJECT_ROOT/.node-version" ]; then
    parts+=(".node-version=$(tr -d '[:space:]' < "$PROJECT_ROOT/.node-version")")
  fi
  if command -v node >/dev/null 2>&1 && [ -f "$PROJECT_ROOT/package.json" ]; then
    local engines
    engines="$(PROJECT_ROOT="$PROJECT_ROOT" node <<'NODE'
const fs = require('fs');
const path = require('path');
try {
  const pkg = JSON.parse(fs.readFileSync(path.join(process.env.PROJECT_ROOT, 'package.json'), 'utf8'));
  process.stdout.write(pkg.engines && pkg.engines.node ? `package.json engines.node=${pkg.engines.node}` : '');
} catch (_) {}
NODE
)"
    if [ -n "$engines" ]; then
      parts+=("$engines")
    fi
  fi
  if [ "${#parts[@]}" -eq 0 ]; then
    printf '未声明；请在项目中补充 .nvmrc、.node-version 或 package.json engines.node'
  else
    local IFS='；'
    printf '%s' "${parts[*]}"
  fi
}

package_json_section() {
  if [ ! -f "$PROJECT_ROOT/package.json" ]; then
    cat <<'EOF'
未检测到 `package.json`。如果本项目不是 Node 项目，请在“常用命令”和“模块地图”中补充真实技术栈信息。
EOF
    return
  fi

  if ! command -v node >/dev/null 2>&1; then
    cat <<'EOF'
检测到 `package.json`，但当前环境没有可用 `node` 命令，bootstrap 未解析依赖详情。请研发手工补充 scripts、dependencies 和工作区关系。
EOF
    return
  fi

  PROJECT_ROOT="$PROJECT_ROOT" node <<'NODE'
const fs = require('fs');
const path = require('path');
const root = process.env.PROJECT_ROOT;
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
const names = (obj, limit = 40) => {
  const list = Object.keys(obj || {}).sort();
  if (!list.length) return '无';
  const shown = list.slice(0, limit).map((name) => `\`${name}\``).join('、');
  return list.length > limit ? `${shown} 等 ${list.length} 项` : shown;
};
const scripts = Object.entries(pkg.scripts || {});
const scriptLines = scripts.length
  ? scripts.map(([name, value]) => `| \`${name}\` | \`${value}\` |`).join('\n')
  : '| 未声明 |  |';
let workspaces = '未声明';
if (Array.isArray(pkg.workspaces)) {
  workspaces = pkg.workspaces.map((item) => `\`${item}\``).join('、') || '未声明';
} else if (pkg.workspaces && Array.isArray(pkg.workspaces.packages)) {
  workspaces = pkg.workspaces.packages.map((item) => `\`${item}\``).join('、') || '未声明';
}
const packageManager = pkg.packageManager ? `\`${pkg.packageManager}\`` : '未声明';
const name = pkg.name ? `\`${pkg.name}\`` : '未声明';
const version = pkg.version ? `\`${pkg.version}\`` : '未声明';
const type = pkg.type ? `\`${pkg.type}\`` : '未声明';
console.log(`- package name：${name}`);
console.log(`- package version：${version}`);
console.log(`- package type：${type}`);
console.log(`- packageManager 字段：${packageManager}`);
console.log(`- workspaces：${workspaces}`);
console.log('');
console.log('### package scripts');
console.log('');
console.log('| script | command |');
console.log('| --- | --- |');
console.log(scriptLines);
console.log('');
console.log('### dependencies');
console.log('');
console.log(`- dependencies：${names(pkg.dependencies)}`);
console.log(`- devDependencies：${names(pkg.devDependencies)}`);
console.log(`- peerDependencies：${names(pkg.peerDependencies)}`);
NODE
}

generate_project_adapter_content() {
  local package_manager stack_files common_dirs node_versions generated_at project_name
  local owner_type child_projects_yaml monorepo_summary prd_root
  package_manager="$(detect_package_manager)"
  stack_files="$(detect_stack_files)"
  common_dirs="$(detect_common_dirs)"
  node_versions="$(node_version_summary)"
  owner_type="$(detect_workspace_owner_type)"
  child_projects_yaml="$(detect_child_projects_yaml)"
  monorepo_summary="$(detect_monorepo_summary)"
  generated_at="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  project_name="$(basename "$PROJECT_ROOT")"
  prd_root="docs/PRD"
  if [ ! -d "$PROJECT_ROOT/docs/PRD" ] && [ -d "$PROJECT_ROOT/PRD" ]; then
    prd_root="PRD"
  fi

  cat <<EOF
# 项目适配说明

本文件由 Team-Intelligence-Center bootstrap 在首次接入时生成。现有文件归项目维护，普通安装与升级不会覆盖；请使用 \`project-adapter-maintainer\` 补全、审计、迁移或修复。

生成时间：$generated_at
项目标识：\`$project_name\`
项目根：当前仓库根（安装脚本不写入本机绝对路径）

## 项目上下文索引

结构状态：discovery-required。首次接入的自动探测只生成线索，不能证明已完成
项目梳理。编码前按 Workflow/core.md §1.2 核实模块职责与依赖，并链接已有的
架构/领域、产品基线/计划、契约/交接、样本/验证和运行/恢复事实源。

$(engineering_sources)

## 项目画像

- 产品 / 服务：待补充
- 主要用户：待补充
- 技术栈文件：$stack_files
- 主要模块目录：$common_dirs
- 包管理器推断：$package_manager
- Node 版本声明：$node_versions
- 部署目标：待补充

## Node / 前端项目详情

$(package_json_section)

## 项目关系

- OpenSpec：$([ -d "$PROJECT_ROOT/openspec" ] && printf '已检测到 `openspec/`' || printf '未检测到 `openspec/`')
- Monorepo / 多仓线索：$monorepo_summary
- 规则入口：bootstrap 会生成或更新项目根 \`AGENTS.md\`

## 产物归属与落盘

请按真实情况维护。父工作区、多子项目、独立项目或多仓联动时，AI 以这里的归属为准；未确认项写“待确认”。

\`\`\`yaml
artifact_ownership:
  owner_type: $owner_type # workspace | project | subproject | external
  owner_id: "$project_name"
  parent_workspace: ""
  child_projects:$child_projects_yaml
  related_repositories: []
artifact_roots:
  sdd_root: "$([ -d "$PROJECT_ROOT/openspec" ] && printf 'openspec/changes' || printf 'docs/sdd')"
  tdd_evidence_root: "docs/test-evidence"
  prd_root: "$prd_root"
  prd_draft_root: "$prd_root/drafts"
  walkthrough_root: "docs/walkthroughs"
  memory_root: "ai-harness/memory"
verification:
  e2e:
    policy: risk-based # disabled | risk-based | required
    runner: project-native # project-native | playwright-test | api-suite | manual-assisted | 待确认
    exploration_provider: host-native # host-native | project-native | playwright-cli | playwright-mcp | midscene | manual-assisted | 待确认
    exploration_command: ""
    environment: "待确认" # local | test | staging | external | 待确认
    start_command: ""
    readiness_command: ""
    test_command: ""
    smoke_command: ""
    browser_config_path: "" # 项目相对路径；浏览器与视口以该配置为准
    mock_policy: "待确认" # none | ui-only | mixed | 待确认
    mock_scope: []
    base_url: ""
    test_root: ""
    evidence_root: "docs/test-evidence"
    report_path: "" # 项目相对路径；原始报告需脱敏再进入证据目录
    auth_mode: "待确认" # none | fixture | storage-state | interactive | external | 待确认
    auth_state_path: ""
    auth_state_policy: local-only
    data_strategy: "待确认" # isolated | seeded | disposable | external | 待确认
    setup_command: ""
    cleanup_command: ""
    core_journeys: []
git_policy:
  profile: tic-gitflow-v1
  authoritative_remote: origin
  protected_branches: [master, develop]
  direct_commit_policy: deny
  direct_push_policy: deny
  force_push_policy: deny
  branch_name_policy: type-kebab-v1
  commit_message_policy: conventional-chinese-v1
release_ownership:
  owner_type: "待确认" # workspace | project | subproject | external | 待确认
  owner_id: "待确认"
  release_registry_root: "docs/releases"
  version_policy: independent # shared | independent | external
  version_format: three-digit-patch # semver | three-digit-patch | calendar | custom
  branch_strategy: gitflow # trunk | gitflow | project-defined
  feature_base: develop
  release_base: develop
  release_target: master
  hotfix_base: master
  tag_policy: no-v-prefix # preserve-existing | no-v-prefix | v-prefix | custom
  tag_type: annotated
  back_merge_target: develop
  deployment_source: tag # 正式发布来源，按项目确认的例外调整
  deployment_trigger: "待确认" # tag-push | manual-pipeline | external，按实际流水线核实
\`\`\`

E2E 字段为空或为“待确认”时表示尚未从项目证据确认，不是要求 AI 猜测命令。\`auth_state_path\` 只能记录项目相对路径，\`auth_state_policy=local-only\` 要求认证状态保持本地并 gitignored；现有 adapter 升级时使用 \`project-adapter-maintainer(mode=migrate)\` 保护性补齐。

\`exploration_provider\` 记录探索与排查工具，\`runner\` 记录可重复套件；默认值仅表示
选择策略，工具是否可用须核实。命令从项目实际入口提取，浏览器与视口链接配置，
mock 范围随证据披露。工具选择和回归形成方法见规则源 \`Skills/e2e-verification.md\`。

落档规则见解析出的规则源 Workflow/artifacts.md：PRD 按产品、SDD/任务按 change-id、
证据按 change-id/runs/run-id、发布按版本组织。以上路径仅为新 adapter 的默认索引；
已有自定义目录由项目维护者保留，不自动创建空执行文件。

## 常用命令

请以项目真实命令为准。若上方 package scripts 已列出命令，优先使用其中的 lint、typecheck、test、build。

\`\`\`bash
# 安装依赖

# lint

# 类型检查

# 测试

# 构建
\`\`\`

## 模块地图

| 区域 | 路径 | 说明 |
| --- | --- | --- |
| 前端 | 待补充 |  |
| 后端 | 待补充 |  |
| 测试 | 待补充 |  |
| 文档 | 待补充 |  |

## 风险边界

列出需要额外谨慎、人工确认或回滚方案的区域：

- 认证 / 权限：待补充
- 支付 / 资金：待补充
- 数据迁移：待补充
- 生产配置：待补充
- 外部集成：待补充

## 本地决策

记录未来 AI 会话必须延续的项目级决策：

-
EOF
}

install_project_adapter() {
  local dst="$PROJECT_ROOT/ai-harness/project-adapter.md"
  local rel="${dst#$PROJECT_ROOT/}"

  if [ -e "$dst" ] && [ "$REGENERATE_ADAPTER" -eq 0 ]; then
    plan "preserve existing $rel; use project-adapter-maintainer to audit or migrate it"
    return
  fi

  if [ -e "$dst" ]; then
    plan "overwrite $rel with detected project profile and backup"
  else
    plan "create $rel with detected project profile"
  fi

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ]; then
      backup_file "$dst"
    fi
    generate_project_adapter_content > "$dst"
  fi
}

write_lock() {
  local target="$PROJECT_ROOT/.tic-rules.lock"
  if [ "$RULES_SOURCE_MODE" = local_config ] && [ -f "$target" ] &&
     grep -Eq '^rules_path=.+$' "$target"; then
    plan "preserve project-relative fallback in .tic-rules.lock"
    return
  fi
  plan "write .tic-rules.lock"
  if [ "$DRY_RUN" -eq 0 ]; then
    local tmp line
    tmp="$(mktemp)"
    cat > "$tmp" <<EOF
managed_by=team-intelligence-center
version=2
rules_version=$VERSION
package_id=$PACKAGE_ID
install_mode=minimal
rules_source=$RULES_SOURCE_MODE
rules_path=$RULES_PROJECT_PATH
local_config=.tic-rules.local
EOF
    if [ -f "$target" ]; then
      while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
          managed_by=*|version=*|rules_version=*|package_id=*|install_mode=*|rules_source=*|rules_path=*|local_config=*|"")
            ;;
          *)
            printf '%s\n' "$line" >> "$tmp"
            ;;
        esac
      done < "$target"
    fi
    mv "$tmp" "$target"
  fi
}

validate_local_config() {
  local target="$PROJECT_ROOT/.tic-rules.local"
  if [ -L "$PROJECT_ROOT/.tic-rules.lock" ]; then
    echo "Linked .tic-rules.lock is project-owned; preserve its shared source." >&2
    return 1
  fi
  if [ -L "$target" ]; then
    if [ -f "$target" ] && grep -Fxq "rules_dir=$RULES_DIR" "$target" &&
       grep -Fxq "rules_source=$RULES_SOURCE_MODE" "$target"; then
      return 0
    fi
    echo "Linked .tic-rules.local does not match the requested source; preserve it and update its owner explicitly." >&2
    return 1
  fi
}

write_local_config() {
  local target="$PROJECT_ROOT/.tic-rules.local"
  validate_local_config
  if [ -L "$target" ]; then
    plan "preserve matching symlink .tic-rules.local and its shared owner file"
    return
  fi
  if [ -f "$target" ] && grep -Fxq "rules_dir=$RULES_DIR" "$target" &&
     grep -Fxq "rules_source=$RULES_SOURCE_MODE" "$target" &&
     grep -Fxq "rules_path=$RULES_PROJECT_PATH" "$target"; then
    plan "preserve matching .tic-rules.local"
    return
  fi
  plan "write .tic-rules.local"
  if [ "$DRY_RUN" -eq 0 ]; then
    local tmp
    tmp="$(mktemp)"
    cat > "$tmp" <<EOF
# Local Team-Intelligence-Center resolver.
# This file is machine-specific and must not be committed.
rules_dir=$RULES_DIR
rules_source=$RULES_SOURCE_MODE
rules_path=$RULES_PROJECT_PATH
updated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF
    if [ -f "$target" ]; then
      backup_file "$target"
      sed '/^rules_dir=/d; /^rules_source=/d; /^rules_path=/d; /^updated_at=/d; /^# Local Team-Intelligence-Center resolver\.$/d; /^# This file is machine-specific and must not be committed\.$/d; /^$/d' "$target" >> "$tmp"
    fi
    mv "$tmp" "$target"
  fi
}

ensure_gitignore_local_config() {
  local target="$PROJECT_ROOT/.gitignore"
  local needs_header=1
  local needs_local=1
  local needs_backups=1
  local needs_agent_runs=1
  local needs_tic_local=1

  if [ -f "$target" ]; then
    if grep -Fxq "# Team-Intelligence-Center local files" "$target" ||
       grep -Fxq ".tic-rules.local" "$target" ||
       grep -Fxq ".tic-backups/" "$target"; then
      needs_header=0
    fi
    if grep -Fxq ".tic-rules.local" "$target"; then
      needs_local=0
    fi
    if grep -Fxq ".tic-backups/" "$target"; then
      needs_backups=0
    fi
    if grep -Fxq ".tic/agent-runs/" "$target"; then
      needs_agent_runs=0
    fi
    if grep -Fxq ".tic/local/" "$target"; then
      needs_tic_local=0
    fi
  fi

  if [ "$needs_local" -eq 0 ] && [ "$needs_backups" -eq 0 ] &&
     [ "$needs_agent_runs" -eq 0 ] && [ "$needs_tic_local" -eq 0 ]; then
    plan "skip .gitignore TIC local entries"
    return
  fi

  if [ -f "$target" ]; then
    plan "append TIC local entries to .gitignore"
  else
    plan "create .gitignore with TIC local entries"
  fi

  if [ "$DRY_RUN" -eq 0 ]; then
    if [ -f "$target" ]; then
      backup_file "$target"
    fi
    {
      if [ -f "$target" ]; then
        cat "$target"
        printf '\n'
      fi
      if [ "$needs_header" -eq 1 ]; then
        printf '# Team-Intelligence-Center local files\n'
      fi
      if [ "$needs_local" -eq 1 ]; then
        printf '.tic-rules.local\n'
      fi
      if [ "$needs_backups" -eq 1 ]; then
        printf '.tic-backups/\n'
      fi
      if [ "$needs_agent_runs" -eq 1 ]; then
        printf '.tic/agent-runs/\n'
      fi
      if [ "$needs_tic_local" -eq 1 ]; then
        printf '.tic/local/\n'
      fi
    } > "$target.tmp"
    mv "$target.tmp" "$target"
  fi
}

report_git_durability() {
  local status_output

  if [ "$DRY_RUN" -eq 1 ] || ! command -v git >/dev/null 2>&1 ||
     ! git -C "$PROJECT_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    return
  fi

  status_output="$(git -C "$PROJECT_ROOT" status --short -- \
    AGENTS.md .tic-rules.lock \
    .codex/skills/release-train-handoff \
    .codex/skills/git-flow-operator 2>/dev/null || true)"
  if [ -n "$status_output" ]; then
    plan "WARNING: TIC entrypoint changes remain uncommitted; checkout or stash can restore legacy project-local skills until the project records these changes"
  fi
}

validate_local_config
migrate_legacy_tic_codex_skills
merge_agents
install_template_file "$PACKAGE_ROOT/templates/docs/ai-rules-usage.md" "$PROJECT_ROOT/docs/ai-rules-usage.md"
install_template_file "$PACKAGE_ROOT/templates/tool-rules/cursorrules.md" "$PROJECT_ROOT/.cursorrules"
install_template_file "$PACKAGE_ROOT/templates/tool-rules/windsurfrules.md" "$PROJECT_ROOT/.windsurfrules"
install_template_file "$PACKAGE_ROOT/templates/tool-rules/rules/team-intelligence-center.md" "$PROJECT_ROOT/.rules/team-intelligence-center.md"
install_project_adapter
install_template_file "$PACKAGE_ROOT/templates/ai-harness/agent-session-protocol.md" "$PROJECT_ROOT/ai-harness/agent-session-protocol.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/README.md" "$PROJECT_ROOT/ai-harness/memory/README.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/design-principles.md" "$PROJECT_ROOT/ai-harness/memory/design-principles.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/project-goals.md" "$PROJECT_ROOT/ai-harness/memory/project-goals.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/project-context.md" "$PROJECT_ROOT/ai-harness/memory/project-context.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/decision-log.md" "$PROJECT_ROOT/ai-harness/memory/decision-log.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/runbooks.md" "$PROJECT_ROOT/ai-harness/memory/runbooks.md"
install_preserved_template_file "$PACKAGE_ROOT/templates/ai-harness/memory/team-collaboration.md" "$PROJECT_ROOT/ai-harness/memory/team-collaboration.md"
write_lock
write_local_config
ensure_gitignore_local_config
report_git_durability

printf 'Team-Intelligence-Center bootstrap plan for %s:\n' "$PROJECT_ROOT"
for item in "${planned[@]}"; do
  printf '  - %s\n' "$item"
done

if [ "$DRY_RUN" -eq 1 ]; then
  printf '\nDry run only. No files changed.\n'
  exit 0
fi

printf '\nBootstrap complete.\n'
