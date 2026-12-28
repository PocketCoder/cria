#!/usr/bin/env bash
# Takes the marketing screenshots: builds a Debug app, then launches it once per scene against demo data
# (MarketingCapture.swift) and photographs the simulator or the Mac's screen.
#
# Usage: scripts/screenshots.sh <ios|mac> [output folder]
#   Needs a Mac with Xcode, and the project generated (cd ios-native/CriaApp && xcodegen generate).
#   DEVICE picks the simulator; the default is the 6.9-inch iPhone the App Store asks for.
#   The Mac run adds a virtual Retina screen (virtual-display.m), makes it the main one until it is done, and needs
#   Screen Recording permission for the terminal.
#   screenshots.yml runs this for a vX.N.0 tag, and on dev only when a capture file such as this one changes: a change to
#   a screen alone does not retake its picture.
set -euo pipefail
cd "$(dirname "$0")/.."

PLATFORM="${1:-}"
OUT="${2:-screenshots}/$PLATFORM"
DEVICE="${DEVICE:-iPhone 17 Pro Max}"
WORK="$(mktemp -d)"
APP_PID=""
DISPLAY_PID=""
cleanup() {
  if [ -n "$APP_PID" ]; then kill "$APP_PID" 2>/dev/null || true; fi
  if [ -n "$DISPLAY_PID" ]; then kill "$DISPLAY_PID" 2>/dev/null || true; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

build() { # scheme destination [settings...]
  local scheme="$1" destination="$2"
  shift 2
  xcodebuild build -quiet -project ios-native/CriaApp/CriaApp.xcodeproj -scheme "$scheme" -configuration Debug \
    -destination "$destination" -derivedDataPath "$WORK/dd" CODE_SIGNING_ALLOWED=NO "$@"
}

# The app writes "ready" once the scene is on screen, or "error: ..." when the demo data did not load.
wait_ready() { # file name
  for _ in $(seq 1 120); do
    if [ -s "$1" ]; then
      [ "$(cat "$1")" = ready ] && return 0
      echo "$2: $(cat "$1")" >&2
      return 1
    fi
    sleep 1
  done
  echo "$2: not ready within 2 minutes (it may have crashed)" >&2
  return 1
}

capture_ios() {
  local udid
  udid="$(xcrun simctl list devices available -j | DEVICE="$DEVICE" python3 -c '
import json, os, sys
for runtime, devices in sorted(json.load(sys.stdin)["devices"].items(), reverse=True):
    for device in devices:
        if "iOS" in runtime and device["name"] == os.environ["DEVICE"]:
            print(device["udid"]); sys.exit()
')"
  [ -n "$udid" ] || { echo "No simulator called $DEVICE" >&2; exit 1; }
  build CriaApp "id=$udid"
  xcrun simctl bootstatus "$udid" -b
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4
  # The keyboard's "slide to type" introduction would cover the keys.
  xcrun simctl spawn "$udid" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
  xcrun simctl install "$udid" "$WORK/dd/Build/Products/Debug-iphonesimulator/Cria.app"

  # A system banner ("Ready for Apple Intelligence") can drop over any scene, once, for about 5 seconds. Two pictures 8
  # seconds apart that agree along the top, where banners show, are free of it.
  settled_screenshot() { # file
    local previous="" top
    for _ in 1 2 3 4 5; do
      xcrun simctl io "$udid" screenshot "$1"
      sips -c 420 1320 --cropOffset 1 1 "$1" --out "$WORK/top.png" >/dev/null
      top="$(shasum "$WORK/top.png" | cut -d' ' -f1)"
      [ "$top" = "$previous" ] && return 0
      previous="$top"
      sleep 8
    done
    echo "$1: the top of the screen kept changing" >&2
    return 1
  }

  shoot() { # file scene appearance
    local ready="$WORK/$1.ready"
    xcrun simctl launch --terminate-running-process "$udid" io.cria.app.swift -MarketingCapture "$2" \
      -MarketingReadyFile "$ready" -MarketingAppearance "$3" -AppleLanguages "(en-GB)" -AppleLocale en_GB >/dev/null
    wait_ready "$ready" "$1"
    settled_screenshot "$OUT/$1.png"
  }
  shoot 01-today today light
  shoot 02-quick-add quickadd light
  shoot 03-board board light
  shoot 04-task task light
  shoot 05-upcoming upcoming light
  shoot 06-timeline timeline light
  shoot 07-browse browse light
  shoot 08-today-dark today dark
  xcrun simctl status_bar "$udid" clear
}

capture_mac() {
  # A bundle id of its own keeps its preferences away from an installed Cria, and no Sparkle key means no update window.
  build CriaMac 'generic/platform=macOS' CRIA_BUNDLE_ID=io.cria.app.capture CRIA_SPARKLE_PUBLIC_KEY= ONLY_ACTIVE_ARCH=YES
  clang -fobjc-arc -framework Cocoa scripts/virtual-display.m -o "$WORK/virtual-display"
  "$WORK/virtual-display" >"$WORK/display.ready" &
  DISPLAY_PID=$!
  wait_ready "$WORK/display.ready" "virtual display"

  shoot() { # file scene appearance
    local ready="$WORK/$1.ready"
    "$WORK/dd/Build/Products/Debug/Cria.app/Contents/MacOS/Cria" -MarketingCapture "$2" -MarketingReadyFile "$ready" \
      -MarketingAppearance "$3" -AppleLanguages "(en-GB)" -AppleLocale en_GB -AppleShowScrollBars WhenScrolling \
      >"$WORK/$1.log" 2>&1 &
    APP_PID=$!
    wait_ready "$ready" "$1" || { tail -20 "$WORK/$1.log" >&2; return 1; }
    # The whole virtual screen, 2880 by 1800 pixels.
    screencapture -x -R 0,0,1440,900 "$OUT/$1.png"
    kill "$APP_PID" 2>/dev/null || true
    wait "$APP_PID" 2>/dev/null || true
    APP_PID=""
  }
  shoot 01-today today light
  shoot 02-quick-add quickadd light
  shoot 03-board board light
  shoot 04-task task light
  shoot 05-upcoming upcoming light
  shoot 06-timeline timeline light
  shoot 07-today-dark today dark
}

case "$PLATFORM" in
  ios | mac) mkdir -p "$OUT" ;;
  *) echo "Usage: $0 <ios|mac> [output folder]" >&2; exit 1 ;;
esac
"capture_$PLATFORM"
sips -g pixelWidth -g pixelHeight "$OUT"/*.png
