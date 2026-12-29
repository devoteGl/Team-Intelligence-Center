#!/usr/bin/env bash
# Print this project's rules directory, or exit 1 without a global fallback.
set -u
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE

EXPLAIN=0
TARGET_ARG=""
HAS_TARGET=0

usage() {
  echo 'Usage: bash tools/resolve-rules.sh [--explain] [project-directory]' >&2
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --explain)
      EXPLAIN=1
      shift
      ;;
    --)
      shift
      if [ "$#" -gt 1 ]; then
        usage
        exit 2
      fi
      if [ "$#" -eq 1 ]; then
        TARGET_ARG="$1"
        HAS_TARGET=1
      fi
      break
      ;;
    -*)
      usage
      exit 2
      ;;
    *)
      if [ "$HAS_TARGET" -eq 1 ]; then
        usage
        exit 2
      fi
      TARGET_ARG="$1"
      HAS_TARGET=1
      shift
      ;;
  esac
done

if ! root="$(cd -P -- "${TARGET_ARG:-.}" && pwd -P 2>/dev/null)"; then
  usage
  exit 2
fi

NOTES=""
add_note() {
  if [ -z "$NOTES" ]; then
    NOTES="$1"
  else
    NOTES="$NOTES;$1"
  fi
}

# Parse literal key=value lines. Never source configuration from a checkout.
value() {
  [ -f "$1" ] && [ -r "$1" ] || return 0
  awk -v key="$2=" 'index($0, key) == 1 {
    sub(/\r$/, ""); print substr($0, length(key) + 1); exit
  }' "$1"
}

emit_resolved() {
  local resolved="$1" kind="$2" ver="unknown"
  if [ "$EXPLAIN" -eq 1 ]; then
    if [ -f "$resolved/VERSION" ] && [ -r "$resolved/VERSION" ]; then
      ver="$(tr -d '[:space:]' < "$resolved/VERSION")"
      [ -n "$ver" ] || ver="unknown"
    fi
    printf 'status=resolved\n'
    printf 'resolved_dir=%s\n' "$resolved"
    printf 'version=%s\n' "$ver"
    printf 'source_kind=%s\n' "$kind"
    printf 'target_root=%s\n' "$root"
    printf 'fallback_notes=%s\n' "${NOTES:-none}"
  else
    printf '%s\n' "$resolved"
  fi
  exit 0
}

select_source() {
  local dir="$1" kind="$2" section resolved
  if [ -z "$dir" ]; then
    return 1
  fi
  case "$dir" in /*) ;; *) dir="$root/$dir" ;; esac
  if [ ! -f "$dir/Workflow/dispatch.md" ] || [ ! -r "$dir/Workflow/dispatch.md" ] ||
     [ ! -f "$dir/Workflow/core.md" ] || [ ! -r "$dir/Workflow/core.md" ]; then
    add_note "$kind:missing_dispatch_or_core"
    return 1
  fi
  # A checkout may have a current VERSION but only part of its workflow.
  for section in quality-loop.md release.md; do
    if grep -Fq "]($section)" "$dir/Workflow/dispatch.md" &&
       { [ ! -f "$dir/Workflow/$section" ] || [ ! -r "$dir/Workflow/$section" ] || [ ! -s "$dir/Workflow/$section" ]; }; then
      add_note "$kind:incomplete_section($section)"
      return 1
    fi
  done
  resolved="$(cd -P -- "$dir" && pwd -P)" || {
    add_note "$kind:unresolvable_path"
    return 1
  }
  emit_resolved "$resolved" "$kind"
}

local_override() {
  local target_dir="$1" kind="$2" config="$1/.tic-rules.local" dir
  if [ "$(value "$config" rules_source)" != local_config ]; then
    add_note "$kind:missing_local_config_mode"
    return 1
  fi
  if ! git -C "$target_dir" check-ignore -q -- .tic-rules.local 2>/dev/null; then
    add_note "$kind:not_gitignored"
    return 1
  fi
  dir="$(value "$config" rules_dir)"
  case "$dir" in
    /*) select_source "$dir" "$kind" ;;
    *)
      add_note "$kind:non_absolute_rules_dir"
      return 1
      ;;
  esac
}

inherit_main() {
  local record candidate main common
  # The first path can be a submodule's Git directory. Resolve its real root.
  IFS= read -r -d '' record < <(git -C "$root" worktree list --porcelain -z 2>/dev/null) || return 1
  case "$record" in "worktree "*) candidate="${record#worktree }" ;; *) return 1 ;; esac
  [ "$candidate" != "$root" ] || return 1
  [ "$(git -C "$candidate" rev-parse --is-bare-repository 2>/dev/null)" = false ] || return 1
  main="$(git -C "$candidate" rev-parse --show-toplevel 2>/dev/null)" || return 1
  [ "$main" != "$root" ] || return 1
  common="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
  [ -n "$common" ] && [ "$common" = "$(git -C "$main" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" ] || return 1
  [ -f "$main/.tic-rules.local" ] || return 1
  local_override "$main" "main_worktree_override"
}

# A nested project can have its own lock, including an intentionally empty one.
top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null || true)"
while [ -n "$top" ] && [ "$root" != "$top" ] && [ "$root" != / ]; do
  if [ -e "$root/.tic-rules.local" ] || [ -L "$root/.tic-rules.local" ] ||
     [ -e "$root/.tic-rules.lock" ] || [ -L "$root/.tic-rules.lock" ] ||
     [ -e "$root/.git" ] || grep -Fq '<!-- TIC_LIGHT_AUTOMATION_BEGIN -->' "$root/AGENTS.md" 2>/dev/null; then
    break
  fi
  root="$(dirname "$root")"
done

config="$root/.tic-rules.local"
if [ -e "$config" ] || [ -L "$config" ]; then
  local_override "$root" "local_override"
elif [ "$root" = "$top" ]; then
  inherit_main
fi
relative="$(value "$root/.tic-rules.lock" rules_path)"
case "$relative" in
  "") ;;
  /*) add_note "lock_relative:absolute_path_rejected" ;;
  *) select_source "$relative" "lock_relative" ;;
esac
legacy_dir="$(value "$config" rules_dir)"
if [ -n "$legacy_dir" ]; then
  select_source "$legacy_dir" "local_legacy"
fi

if [ "$EXPLAIN" -eq 1 ]; then
  printf 'status=unresolved\n'
  printf 'resolved_dir=\n'
  printf 'version=\n'
  printf 'source_kind=none\n'
  printf 'target_root=%s\n' "$root"
  printf 'fallback_notes=%s\n' "${NOTES:-no_configured_source}"
fi
exit 1
