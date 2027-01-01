#!/usr/bin/env bash
# Picks what a pull request has to test. Usage: ci-select.sh <base> <head>
# Prints kit=, kit_filter= (empty means every CriaKit test), ios= and mac=, as step outputs.
# Anything it does not recognise, packages, config and data files included, runs everything.
set -euo pipefail

base="$1" head="$2"
kit=false ios=false mac=false kit_all=false classes=""

everything() { kit=true ios=true mac=true kit_all=true; }

# --no-renames so that a moved file counts at both its old and new path.
if ! files="$(git diff --name-only --no-renames "$base" "$head")"; then files=""; everything; fi

while IFS= read -r file; do
  case "$file" in
    "") ;;
    *.md | docs/* | screenshots/* | LICENSE) ;;
    ios-native/CriaKit/Tests/*Tests.swift)
      kit=true
      # A deleted file, or one with no test class (shared support), could affect any test.
      found="$(git show "$head:$file" 2>/dev/null \
        | sed -nE 's/^(.* )?class ([A-Za-z0-9_]+) *: *XCTestCase.*/\2/p' | paste -sd '|' -)"
      if [ -n "$found" ]; then classes="${classes:+$classes|}$found"; else kit_all=true; fi ;;
    ios-native/CriaKit/Tests/*.swift) kit=true kit_all=true ;;
    ios-native/CriaKit/Sources/*.swift) kit=true kit_all=true ios=true mac=true ;;
    ios-native/CriaApp/CriaAppTests/*.swift | ios-native/CriaApp/CriaShare/*.swift) ios=true ;;
    ios-native/CriaApp/CriaMac/*.swift) mac=true ;;
    ios-native/CriaApp/CriaApp/*.swift | ios-native/CriaApp/CriaWidgets/*.swift) ios=true mac=true ;;
    *) everything ;;
  esac
done <<< "$files"

filter=""
if [ "$kit" = true ] && [ "$kit_all" = false ]; then filter="CriaKitTests\\.($classes)/"; fi
printf 'kit=%s\nkit_filter=%s\nios=%s\nmac=%s\n' "$kit" "$filter" "$ios" "$mac"
