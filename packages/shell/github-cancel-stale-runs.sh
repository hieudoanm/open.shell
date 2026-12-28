#!/usr/bin/env bash

set -Eeuo pipefail

# ============================================================
# GitHub Cancel Stale Runs
#
# Cancels two classes of stale GitHub Actions runs:
#
#   1. zombies — queued/in-progress runs whose branch no longer
#      exists (merged/deleted PR branches; GitHub never
#      garbage-collects these, and they squat in the runner
#      queue ahead of real work)
#   2. duplicates — older active runs of the same workflow on
#      the same branch, keeping only the newest
#
# By default scans every git repository under a directory and
# matches repos to GitHub remotes via their `origin` URL.
#
# Usage:
#   ./shell/github-cancel-stale-runs.sh
#   ./shell/github-cancel-stale-runs.sh ~/git/github.com/hieudoanm
#   ./shell/github-cancel-stale-runs.sh --dry-run
#   ./shell/github-cancel-stale-runs.sh --owner hieudoanm
#
# Options:
#   --dry-run        report without cancelling
#   --owner <owner>  scan the owner's public non-fork repos via
#                    the API instead of local checkouts
#
# Requires: gh (authenticated), jq not needed — gh --jq is used.
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCAN_DIR="$(dirname "$REPO_ROOT")"
OWNER=""
DRY_RUN=0

for arg in "$@"; do
  case "$arg" in
    -h | --help)
      sed -n '5,32p' "$0"
      exit 0
      ;;
    --dry-run) DRY_RUN=1 ;;
    --owner=*) OWNER="${arg#--owner=}" ;;
    --owner) ;; # consumed with next arg below
    --*) ;;
    *) SCAN_DIR="$arg" ;;
  esac
done
# two-token form: --owner <name>
prev=""
for arg in "$@"; do
  if [ "$prev" = "--owner" ]; then OWNER="$arg"; fi
  prev="$arg"
done

command -v gh >/dev/null 2>&1 || {
  echo "error: gh is required (https://cli.github.com)" >&2
  exit 1
}

zombies=0
dupes=0
kept=0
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

  local active
  active="$(gh api "repos/${slug}/actions/runs?per_page=50" \
    --jq '.workflow_runs[] | select(.status == "queued" or .status == "in_progress" or .status == "waiting") | [.id, .name, .head_branch, .created_at] | @tsv' \
    2>/dev/null)" || return 0
  [ -n "$active" ] || return 0

  local branches
  branches="$(gh api "repos/${slug}/branches?per_page=100" --paginate \
    --jq '.[].name' 2>/dev/null)" || branches=""

  local keys key wf branch alive group run_count i run_id kind suffix
  keys="$(printf '%s\n' "$active" | cut -f2,3 | sort -u)"
  while IFS= read -r key; do
    [ -n "$key" ] || continue
    wf="${key%$'\t'*}"
    branch="${key#*$'\t'}"
    alive=1
    grep -qxF "$branch" <<<"$branches" || alive=0

    group="$(printf '%s\n' "$active" |
      awk -F '\t' -v wf="$wf" -v br="$branch" '$2 == wf && $3 == br' |
      sort -t "$(printf '\t')" -k4 |
      cut -f1)"
    run_count="$(grep -c . <<<"$group" || true)"

    i=0
    while IFS= read -r run_id; do
      [ -n "$run_id" ] || continue
      kind=""
      if [ "$alive" = "0" ]; then
        kind=zombie
      elif [ "$i" -lt $((run_count - 1)) ]; then
        kind=dupe
      fi

      if [ -n "$kind" ]; then
        suffix=""
        [ "$DRY_RUN" = "1" ] && suffix=" (would cancel)"
        if cancel_run "$slug" "$run_id"; then
          if [ "$kind" = zombie ]; then
            zombies=$((zombies + 1))
          else
            dupes=$((dupes + 1))
          fi
        fi
        printf '  %-6s %s#%s — %s @ %s%s\n' "$kind" "$slug" "$run_id" "$wf" "$branch" "$suffix"
        sleep 0.2 # stay friendly to the secondary rate limit
      else
        kept=$((kept + 1))
      fi
      i=$((i + 1))
    done <<<"$group"
  done <<<"$keys"
}

BOLD=$'\033[1m'
YELLOW=$'\033[0;33m'
DIM=$'\033[2m'
RESET=$'\033[0m'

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

printf '\n%s%d zombie(s) + %d duplicate(s)%s cancelled, %d active run(s) kept' \
  "$BOLD" "$zombies" "$dupes" "$RESET" "$kept"
[ "$warnings" -gt 0 ] && printf ' (%d warning(s))' "$warnings"
printf '\n'
