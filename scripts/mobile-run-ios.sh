#!/usr/bin/env bash
# Local iOS run helper for Xcode 27 when xcode-select still points at Command Line Tools.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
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

exec react-native run-ios --extra-params "-allowProvisioningUpdates"
