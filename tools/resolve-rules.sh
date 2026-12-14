#!/usr/bin/env bash
# Print this project's rules directory, or exit 1 without a global fallback.
set -u
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
if [ "$#" -gt 1 ] || ! root="$(cd -P -- "${1:-.}" && pwd -P)"; then
  echo 'Usage: bash tools/resolve-rules.sh [project-directory]' >&2
  exit 2
fi

# Parse literal key=value lines. Never source configuration from a checkout.
value() {
  [ -f "$1" ] && [ -r "$1" ] || return 0
  awk -v key="$2=" 'index($0, key) == 1 {
    sub(/\r$/, ""); print substr($0, length(key) + 1); exit
  }' "$1"
}

select_source() {
  local dir="$1" section
  [ -n "$dir" ] || return 1
  case "$dir" in /*) ;; *) dir="$root/$dir" ;; esac
  [ -f "$dir/Workflow/dispatch.md" ] && [ -r "$dir/Workflow/dispatch.md" ] &&
    [ -f "$dir/Workflow/core.md" ] && [ -r "$dir/Workflow/core.md" ] || return 1
  # A checkout may have a current VERSION but only part of its workflow.
  for section in quality-loop.md release.md; do
    if grep -Fq "]($section)" "$dir/Workflow/dispatch.md" &&
       { [ ! -f "$dir/Workflow/$section" ] || [ ! -r "$dir/Workflow/$section" ] || [ ! -s "$dir/Workflow/$section" ]; }; then
      return 1
    fi
  done
  (cd -P -- "$dir" && pwd -P) || return 1
  exit 0
}

local_override() {
  local config="$1/.tic-rules.local" dir
  [ "$(value "$config" rules_source)" = local_config ] || return 1
  git -C "$1" check-ignore -q -- .tic-rules.local 2>/dev/null || return 1
  dir="$(value "$config" rules_dir)"
  case "$dir" in /*) select_source "$dir" ;; esac
}

inherit_main() {
  local record candidate main common
  # The first path can be a submodule's Git directory. Resolve its real root.
  IFS= read -r -d '' record < <(git -C "$root" worktree list --porcelain -z) || return 1
  case "$record" in "worktree "*) candidate="${record#worktree }" ;; *) return 1 ;; esac
  [ "$candidate" != "$root" ] || return 1
  [ "$(git -C "$candidate" rev-parse --is-bare-repository)" = false ] || return 1
  main="$(git -C "$candidate" rev-parse --show-toplevel)" || return 1
  [ "$main" != "$root" ] || return 1
  common="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir)" || return 1
  [ -n "$common" ] && [ "$common" = "$(git -C "$main" rev-parse --path-format=absolute --git-common-dir)" ] || return 1
  local_override "$main"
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
  local_override "$root"
elif [ "$root" = "$top" ]; then
  inherit_main 2>/dev/null
fi
relative="$(value "$root/.tic-rules.lock" rules_path)"
case "$relative" in ""|/*) ;; *) select_source "$relative" ;; esac
select_source "$(value "$config" rules_dir)"
exit 1
