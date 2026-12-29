#!/usr/bin/env bash
# Succeeds once CI has passed for a commit; waits while it is running. Used before a nightly or a release is built.
# Usage: ci-passed.sh <full commit sha>   (needs gh with GH_TOKEN, and GITHUB_REPOSITORY)
#
# A green push run counts even if it skipped its tests: ci.yml compares each push with the last green one, so green means
# everything up to that commit has been tested. A run started by hand counts only if its test job ran and passed (a
# nightly started by hand has none).
set -euo pipefail

sha="$1"
poll="${CI_POLL_SECONDS:-60}"
hint="Start the CI workflow by hand at this commit, then re-run this."

# Prints one word: passed, waiting, none or failed.
state() {
  local runs id event status conclusion tested waiting=false
  runs="$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ci.yml/runs?head_sha=$sha&per_page=50" --jq '
    .workflow_runs[]
    | select((.event == "push" and (.head_branch == "dev" or .head_branch == "main")) or .event == "workflow_dispatch")
    | "\(.id) \(.event) \(.status) \(.conclusion)"')" || { echo waiting; return; }
  while read -r id event status conclusion; do
    if [ -z "$id" ] || [ "$id" = "${GITHUB_RUN_ID:-}" ]; then continue; fi
    if [ "$status" != completed ]; then waiting=true; continue; fi
    [ "$conclusion" = success ] || continue
    if [ "$event" = push ]; then echo passed; return; fi
    # The name of the test job in ci.yml.
    tested="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$id/jobs?per_page=100" --jq '[.jobs[]
      | select(.name == "Lint, tests and builds" and .conclusion == "success")] | length')" || { echo waiting; return; }
    if [ "$tested" -gt 0 ]; then echo passed; return; fi
  done <<< "$runs"
  if [ "$waiting" = true ]; then echo waiting; elif [ -n "$runs" ]; then echo failed; else echo none; fi
}

bad=0
for _ in $(seq 1 110); do
  now="$(state)"
  echo "CI for ${sha::7}: $now"
  case "$now" in
    passed) exit 0 ;;
    waiting) bad=0 ;;
    # A run takes a moment to appear after a push, and ci-retry.sh starts a run again a few minutes after GitHub had no
    # runner for it, so neither is final at once.
    *) bad=$((bad + 1)); [ "$bad" -lt 10 ] || break ;;
  esac
  sleep "$poll"
done
echo "::error::CI has not passed for ${sha::7}. $hint"
exit 1
