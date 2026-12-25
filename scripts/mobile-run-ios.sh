#!/usr/bin/env bash
# Local iOS run helper for Xcode 27 when xcode-select still points at Command Line Tools.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

wants_simulator=false
for arg in "$@"; do
  if [[ "$arg" == "--simulator" ]]; then
    wants_simulator=true
    break
  fi
done

# RN CLI prefers a booted physical device. When DDI is unavailable (locked phone, wireless-only, etc.)
# xcodebuild hangs ~60s and exits 70 — showdestinations often omits the error until then.
check_booted_physical_not_ready() {
  if [[ "$wants_simulator" == true ]]; then
    return 1
  fi
  local json_file
  json_file="$(mktemp "${TMPDIR:-/tmp}/tutorix-devicectl.XXXXXX")"
  if ! xcrun devicectl list devices --json-output "$json_file" >/dev/null 2>&1; then
    rm -f "$json_file"
    return 1
  fi
  python3 - "$json_file" <<'PY'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
devices = data.get("result", {}).get("devices", [])
blocked = []
for dev in devices:
    props = dev.get("deviceProperties") or {}
    hw = dev.get("hardwareProperties") or {}
    conn = dev.get("connectionProperties") or {}
    device_type = (hw.get("deviceType") or hw.get("productFamily") or "").lower()
    name = props.get("name") or ""
    if props.get("bootState") != "booted":
        continue
    if device_type != "iphone" and "iphone" not in (hw.get("marketingName") or "").lower():
        continue
    if props.get("ddiServicesAvailable") is True:
        continue
    blocked.append({
        "name": name,
        "udid": hw.get("udid") or "",
        "ddiServicesAvailable": props.get("ddiServicesAvailable"),
        "transport": conn.get("transportType"),
        "developerMode": props.get("developerModeStatus"),
    })
if blocked:
    print(json.dumps(blocked[0]))
PY
  rm -f "$json_file"
}

BLOCKED_JSON="$(check_booted_physical_not_ready || true)"
if [[ -n "$BLOCKED_JSON" ]]; then
  BLOCKED_NAME="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("name",""))' "$BLOCKED_JSON")"
  echo ""
  echo "❌ Cannot deploy to booted device「${BLOCKED_NAME}」: Xcode developer services are not ready"
  echo "   (ddiServicesAvailable=false — usually phone locked, needs USB, or still pairing)."
  echo "   CLI builds then fail with xcodebuild exit 70 after ~60s; Xcode may still work once the device is ready."
  echo ""
  echo "   Try:"
  echo "     • Unlock the phone and keep it awake"
  echo "     • Connect with a USB cable (wireless-only often blocks deploy until DDI mounts)"
  echo "     • Re-run: npm run mobile:ios"
  echo "     • Or use a simulator: npm run mobile:ios:simulator"
  echo ""
  exit 1
fi

# RN CLI 18 still opens Simulator.app; Xcode 27 ships DeviceHub.app instead.
python3 - "$REPO_ROOT" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1]) / "node_modules/@react-native-community/cli-platform-apple/build/commands/runCommand/runOnSimulator.js"
if not p.exists():
    raise SystemExit(0)
text = p.read_text()
old = """  _child_process().default.execFileSync('open', [`${activeDeveloperDir}/Applications/Simulator.app`, '--args', '-CurrentDeviceUDID', simulator.udid]);"""
new = """  const simulatorApp = `${activeDeveloperDir}/Applications/Simulator.app`;
  const deviceHubApp = `${activeDeveloperDir}/../Applications/DeviceHub.app`;
  const fs = require('fs');
  if (fs.existsSync(simulatorApp)) {
    _child_process().default.execFileSync('open', [simulatorApp, '--args', '-CurrentDeviceUDID', simulator.udid]);
  } else if (fs.existsSync(deviceHubApp)) {
    _child_process().default.execFileSync('open', [`devices://device/open?id=${simulator.udid}`]);
  }"""
if old in text:
    p.write_text(text.replace(old, new, 1))
PY

cd "$REPO_ROOT/apps/mobile"
exec react-native run-ios --extra-params "-allowProvisioningUpdates" "$@"