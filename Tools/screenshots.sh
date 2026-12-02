#!/bin/bash
# Captures App Store screenshots from a real Apple TV running the app in demo mode.
# Usage: Tools/screenshots.sh <device-udid>   (the TV must be awake)
set -euo pipefail
D="${1:?device udid}"
cd "$(dirname "$0")/.."
OUT=docs/screenshots
RAW="$(mktemp -d)"
mkdir -p "$OUT"
xcodebuild -project TVGuard.xcodeproj -scheme TVGuard -destination "id=$D" -allowProvisioningUpdates build -quiet
SETTINGS="$(xcodebuild -project TVGuard.xcodeproj -scheme TVGuard -destination "id=$D" -showBuildSettings 2>/dev/null)"
APP_ID="$(awk '/ PRODUCT_BUNDLE_IDENTIFIER /{print $3; exit}' <<<"$SETTINGS")"
xcrun devicectl device install app --device "$D" \
  "$(awk '/ BUILT_PRODUCTS_DIR /{print $3; exit}' <<<"$SETTINGS")/TVGuard.app" -q
shot() { # name, extra-arg, language
  xcrun devicectl device process launch --terminate-existing --device "$D" "$APP_ID" \
    -- -TVGuardDemo ${2:+"$2"} -AppleLanguages "($3)" -q
  sleep 4
  xcrun devicectl device capture screenshot --device "$D" --destination "$RAW/$1.png" -q
  # The TV captures 16-bit PNGs (~25 MB); store 8-bit JPEGs for App Store Connect.
  sips -s format jpeg -s formatOptions 92 "$RAW/$1.png" --out "$OUT/$1.jpg" >/dev/null
}
for lang in en fr; do
  shot "$lang-1-profiles" "" "$lang"
  shot "$lang-2-import" -TVGuardDemoImport "$lang"
done
xcrun devicectl device process launch --terminate-existing --device "$D" "$APP_ID" -q
ls -la "$OUT"
