#!/bin/bash
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
derived_data="$repo/.build/scale-listener-derived"
app="$derived_data/Build/Products/Release/Fit Happens Scale Listener.app"
installed_app="/Applications/Fit Happens Scale Listener.app"
legacy_agent="$HOME/Library/LaunchAgents/com.jonphillips.fithappens.scalelistener.agent.plist"
service="gui/$(id -u)/com.jonphillips.fithappens.scalelistener.agent"

cd "$repo"
xcodegen generate --quiet

"$HOME/code/jon-platform/scripts/quiet-run" xcodebuild \
  -project "$repo/FitHappens.xcodeproj" \
  -scheme FitHappensScaleListener \
  -configuration Release \
  -derivedDataPath "$derived_data" \
  build

if [[ -e "$legacy_agent" ]]; then
  if ! bootout_output="$(launchctl bootout "$service" 2>&1)"; then
    if [[ "$bootout_output" != *"Could not find service"* && "$bootout_output" != *"No such process"* ]]; then
      printf '%s\n' "$bootout_output" >&2
      exit 1
    fi
  fi
  rm "$legacy_agent"
  echo "Retired the hand-made scale listener agent."
fi

sudo ditto "$app" "$installed_app"

if ! registration_output="$("$installed_app/Contents/MacOS/Fit Happens Scale Listener" 2>&1)"; then
  printf '%s\n' "$registration_output" >&2
  exit 1
fi
printf '%s\n' "$registration_output"
if [[ "$registration_output" == *"requiresApproval"* ]]; then
  echo 'Allow "Fit Happens Scale Listener" in System Settings → General → Login Items, then run this script again.' >&2
  exit 1
fi

launchctl kickstart -k "$service"
service_status="$(launchctl print "$service")"
printf '%s\n' "$service_status"
if [[ "$service_status" != *"state = running"* ]]; then
  echo "Scale listener agent is not running: $service" >&2
  exit 1
fi

cat <<'INSTRUCTIONS'
If prompted, grant Bluetooth access to Fit Happens Scale Listener. Uninstall the agent by running:
  "/Applications/Fit Happens Scale Listener.app/Contents/MacOS/Fit Happens Scale Listener" --unregister

The optional profile is at ~/Library/Application Support/FitHappensScaleListener/profile.json, for example:
  {"heightCentimeters": 180.3, "birthDate": "1970-05-01", "sex": "male"}
INSTRUCTIONS
