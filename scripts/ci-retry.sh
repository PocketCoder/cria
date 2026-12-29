#!/usr/bin/env bash
# Runs a workflow run's jobs again when GitHub had no runner for them ("The job was not acquired by Runner..."), and waits
# for the result, up to 10 attempts in all. A run where something really failed is left alone.
# Usage: ci-retry.sh <run id>   (needs gh with GH_TOKEN, and GITHUB_REPOSITORY)
set -euo pipefail

run="$1"
repo="repos/$GITHUB_REPOSITORY"
max=10

while true; do
  read -r status attempt event workflow number branch < <(gh api "$repo/actions/runs/$run" \
    --jq '"\(.status) \(.run_attempt) \(.event) \(.workflow_id) \(.run_number) \(.head_branch | @uri)"')
  if [ "$status" != completed ]; then sleep 60; continue; fi

  jobs="$(gh api "$repo/actions/runs/$run/jobs?per_page=100" --jq '.jobs[] | "\(.id) \(.conclusion)"')"
  if grep -qE ' (failure|timed_out)$' <<< "$jobs"; then echo "A job really failed: leaving it."; exit 0; fi
  dropped=0
  for job in $(awk '$2 == "cancelled" { print $1 }' <<< "$jobs"); do
    if gh api "$repo/check-runs/$job/annotations" --jq '.[].message' | grep -q 'not acquired by Runner'; then
      dropped=$((dropped + 1))
    fi
  done
  if [ "$dropped" = 0 ]; then echo "No job was dropped: nothing to do."; exit 0; fi
  if [ "$attempt" -ge "$max" ]; then echo "::error::Still no runner after $attempt attempts."; exit 1; fi

  echo "Attempt $attempt: $dropped job(s) got no runner."
  if [ -n "${DRY_RUN:-}" ]; then echo "Would retry."; exit 0; fi
  sleep 300
  # Starting an old run again would cancel a newer one of the same branch (see the concurrency group in ci.yml).
  if [ "$event" = push ] || [ "$event" = pull_request ]; then
    newest="$(gh api "$repo/actions/workflows/$workflow/runs?branch=$branch&event=$event&per_page=1" \
      --jq '.workflow_runs[0].run_number // 0')"
    if [ "$newest" -gt "$number" ]; then echo "A newer run has replaced this one."; exit 0; fi
  fi
  gh api -X POST "$repo/actions/runs/$run/rerun-failed-jobs" >/dev/null
  sleep 60
done
