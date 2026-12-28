#!/usr/bin/env bash

set -Eeuo pipefail

# ============================================================
# GitHub Cancel All Runs
#
# Cancels every active (queued / in-progress / waiting) GitHub
# Actions run across scanned repositories — the emergency flush
# for a congested runner queue. Repos named with --keep are
# left untouched, so critical work (for example the release
# pipeline you are waiting on) keeps running while everything
# else is cleared out of its way.
#
# For the gentler variant that only cancels stale runs (dead
# branches and superseded duplicates), use
# github-cancel-stale-runs.sh instead.
#
# Usage:
#   ./shell/github-cancel-all-runs.sh --keep open.version.manager
#   ./shell/github-cancel-all-runs.sh --dry-run
#   ./shell/github-cancel-all-runs.sh --owner hieudoanm --keep ovm
#
# Options:
#   --dry-run        report without cancelling
#   --keep <repo>    skip this repository (repeatable); matches
#                    the plain repo name, not the owner slug
#   --owner <owner>  scan the owner's public non-fork repos via
#                    the API instead of local checkouts
#
# Requires: gh (authenticated).
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCAN_DIR="$(dirname "$REPO_ROOT")"
OWNER=""
DRY_RUN=0
KEEPS=""

print_help() {
  sed -n '5,37p' "$0"
}

args=("$@")
i=0
while [ "$i" -lt "${#args[@]}" ]; do
  arg="${args[$i]}"
  case "$arg" in
    -h | --help)
      print_help
      exit 0
      ;;
    --dry-run) DRY_RUN=1 ;;
    --keep)
      i=$((i + 1))
      KEEPS="${KEEPS}${args[$i]}"$'\n'
      ;;
    --keep=*)
      KEEPS="${KEEPS}${arg#--keep=}"$'\n'
      ;;
    --owner)
      i=$((i + 1))
      OWNER="${args[$i]}"
      ;;
    --owner=*) OWNER="${arg#--owner=}" ;;
    --*)
      echo "error: unknown option $arg" >&2
      exit 2
      ;;
    *) SCAN_DIR="$arg" ;;
  esac
  i=$((i + 1))
done

command -v gh >/dev/null 2>&1 || {
  echo "error: gh is required (https://cli.github.com)" >&2
  exit 1
}

BOLD=$'\033[1m'
YELLOW=$'\033[0;33m'
DIM=$'\033[2m'
RESET=$'\033[0m'

cancelled=0
kept_runs=0
skipped_repos=0
warnings=0

cancel_run() {
  local slug="$1" run_id="$2"
  [ "$DRY_RUN" = "1" ] && return 0
  if ! gh api -X POST "repos/${slug}/actions/runs/${run_id}/cancel" >/dev/null 2>&1; then
    printf '  %swarn%s cancel %s#%s failed (already finished?)\n' \
      "$YELLOW" "$RESET" "$slug" "$run_id" >&2
    warnings=$((warnings + 1))
    return 1
  fi
  return 0
}

sweep_repo() {
  local slug="$1"
  local repo="${slug#*/}"

  if grep -qxF "$repo" <<<"$KEEPS"; then
    printf '  %skeep%s  %s — skipped\n' "$DIM" "$RESET" "$slug"
    skipped_repos=$((skipped_repos + 1))
    return 0
  fi

  local active
  active="$(gh api "repos/${slug}/actions/runs?per_page=50" \
    --jq '.workflow_runs[] | select(.status == "queued" or .status == "in_progress" or .status == "waiting") | [.id, .name, .head_branch] | @tsv' \
    2>/dev/null)" || return 0
  [ -n "$active" ] || return 0

  local line run_id wf branch suffix
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    run_id="$(cut -f1 <<<"$line")"
    wf="$(cut -f2 <<<"$line")"
    branch="$(cut -f3 <<<"$line")"
    suffix=""
    [ "$DRY_RUN" = "1" ] && suffix=" (would cancel)"
    if cancel_run "$slug" "$run_id"; then
      cancelled=$((cancelled + 1))
    else
      [ "$DRY_RUN" = "1" ] || continue
    fi
    printf '  flush %s#%s — %s @ %s%s\n' "$slug" "$run_id" "$wf" "$branch" "$suffix"
    sleep 0.2 # stay friendly to the secondary rate limit
  done <<<"$active"
}

slugs=""
if [ -n "$OWNER" ]; then
  slugs="$(gh api "users/${OWNER}/repos?per_page=100" --paginate \
    --jq '.[] | select(.fork == false and .private == false) | .name' 2>/dev/null |
    sort |
    sed "s|^|${OWNER}/|")"
  printf '%sscanning public non-fork repos of %s%s\n' "$DIM" "$OWNER" "$RESET"
else
  shopt -s nullglob
  for dir in "$SCAN_DIR"/*/; do
    [ -d "$dir/.git" ] || [ -f "$dir/.git" ] || continue
    remote="$(git -C "$dir" remote get-url origin 2>/dev/null)" || continue
    [[ "$remote" =~ github\.com[:/]([^/]+)/([^/]+)$ ]] || continue
    owner="${BASH_REMATCH[1]}"
    repo="${BASH_REMATCH[2]%.git}"
    slugs="${slugs}${owner}/${repo}"$'\n'
  done
  printf '%sscanning git repos under %s%s\n' "$DIM" "$SCAN_DIR" "$RESET"
fi
[ "$DRY_RUN" = "1" ] && printf '%s(dry run)%s\n' "$DIM" "$RESET"

while IFS= read -r slug; do
  [ -n "$slug" ] || continue
  sweep_repo "$slug"
done <<<"$slugs"

printf '\n%s%d run(s)%s cancelled across the fleet, %d repo(s) kept' \
  "$BOLD" "$cancelled" "$RESET" "$skipped_repos"
[ "$warnings" -gt 0 ] && printf ' (%d warning(s))' "$warnings"
printf '\n'
