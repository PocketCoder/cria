#!/usr/bin/env bash
# Bumps the version in VERSION, the one place the iOS and Mac builds read it from.
# Usage: scripts/bump.sh <patch|minor|major|X.Y.Z>
set -euo pipefail
cd "$(dirname "$0")/.."

CUR=$(tr -d '[:space:]' < VERSION)
IFS=. read -r MAJ MIN PAT <<< "$CUR"

case "${1:-}" in
  patch) NEW="$MAJ.$MIN.$((PAT + 1))" ;;
  minor) NEW="$MAJ.$((MIN + 1)).0" ;;
  major) NEW="$((MAJ + 1)).0.0" ;;
  [0-9]*.[0-9]*.[0-9]*) NEW=$1 ;;
  *) echo "Usage: $0 <patch|minor|major|X.Y.Z>" >&2; exit 1 ;;
esac

if [ "$CUR" = "$NEW" ]; then echo "Already at $CUR"; exit 0; fi
echo "$NEW" > VERSION
echo "Bumped $CUR -> $NEW"
