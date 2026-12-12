#!/bin/bash
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
derived_data="$repo/.build/scale-listener-derived"
app="$derived_data/Build/Products/Release/Fit Happens Scale Listener.app"

cd "$repo"
xcodegen generate --quiet

"$HOME/code/jon-platform/scripts/quiet-run" xcodebuild \
  -project "$repo/FitHappens.xcodeproj" \
  -scheme FitHappensScaleListener \
  -configuration Release \
  -derivedDataPath "$derived_data" \
  build

sudo ditto "$app" "/Applications/Fit Happens Scale Listener.app"
cat <<'INSTRUCTIONS'
Register the embedded LaunchAgent for the current user:
  launchctl bootstrap "gui/$(id -u)" "/Applications/Fit Happens Scale Listener.app/Contents/Library/LaunchAgents/FitHappensScaleListener.plist"

To unregister it:
  launchctl bootout "gui/$(id -u)/com.jonphillips.fithappens.scalelistener.agent"

On first launch, grant Bluetooth access to Fit Happens Scale Listener in System Settings. The app reads
the optional profile from ~/Library/Application Support/FitHappensScaleListener/profile.json, for example:
  {"heightCentimeters": 180.3, "birthDate": "1970-05-01", "sex": "male"}
INSTRUCTIONS
