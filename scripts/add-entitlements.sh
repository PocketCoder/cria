#!/usr/bin/env bash
# Signs the unsigned iOS app ad hoc, only to put the entitlements into it. Usage: add-entitlements.sh <path to Cria.app>
#
# Xcode leaves them out of a build made with CODE_SIGNING_ALLOWED=NO. SideStore re-signs the app with the user's Apple ID,
# but only asks Apple for what it finds here: without the App Group the widget and the share extension get an empty folder
# of their own instead of the app's database.
set -euo pipefail

app="$1"
source="$(cd "$(dirname "$0")/../ios-native/CriaApp" && pwd)"

sign() { # <bundle> <entitlements>
  codesign --force --sign - --entitlements "$2" "$1"
  local signed
  signed="$(codesign -d --entitlements - --xml "$1" 2>/dev/null)"
  grep -q "group.io.cria.app" <<< "$signed" || { echo "No App Group in $1 after signing" >&2; exit 1; }
}

# Extensions first: signing the app seals what is inside it. A new extension without entitlements here fails the build.
for extension in "$app"/PlugIns/*.appex; do
  name="$(basename "$extension" .appex)"
  sign "$extension" "$source/$name/$name.entitlements"
done
sign "$app" "$source/CriaApp/CriaApp.entitlements"
codesign --verify --deep --strict "$app"
