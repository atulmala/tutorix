#!/usr/bin/env bash
# Fast loop: Metro debug on emulator with QA staging URLs (not identical to AAB, same host).
#
# Usage: npm run mobile:qa:android:emulator:debug
#
# Logs (another terminal after app opens):
#   adb -e logcat -c && adb -e logcat *:S ReactNativeJS:V | grep "GraphQL Endpoint"

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

export TUTORIX_QA_BUILD=1
unset TUTORIX_STORE_BUILD

bash "$REPO_ROOT/scripts/mobile-link-hoisted-native-deps.sh"

pick_emulator_serial() {
  adb devices 2>/dev/null | awk 'NR>1 && $2=="device" && $1 ~ /^emulator-/ { print $1; exit }'
}

serial="$(pick_emulator_serial || true)"
if [[ -z "$serial" ]]; then
  avd="${AVD_NAME:-}"
  if [[ -z "$avd" ]] && command -v emulator >/dev/null 2>&1; then
    avd="$(emulator -list-avds 2>/dev/null | head -1 || true)"
  fi
  if [[ -z "$avd" ]] || ! command -v emulator >/dev/null 2>&1; then
    echo "Start an Android emulator in Android Studio, then re-run." >&2
    exit 1
  fi
  echo "Starting AVD: $avd"
  nohup emulator -avd "$avd" -no-snapshot-load >/tmp/tutorix-emulator.log 2>&1 &
  adb wait-for-device
  for _ in $(seq 1 60); do
    boot="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
    [[ "$boot" == "1" ]] && break
    sleep 2
  done
  serial="$(pick_emulator_serial || true)"
fi

if [[ -z "$serial" ]]; then
  echo "No emulator in 'device' state." >&2
  exit 1
fi

export ANDROID_SERIAL="$serial"

echo "TUTORIX_QA_BUILD=1 — Metro must use the same env (restart Metro if it was started without it)."
echo "Emulator: $ANDROID_SERIAL"
echo ""

if lsof -Pi :8081 -sTCP:LISTEN -t >/dev/null 2>&1; then
  echo "⚠️  Metro already on :8081. If it was not started with TUTORIX_QA_BUILD=1, stop it:"
  echo "    lsof -ti:8081 | xargs kill"
  echo "    TUTORIX_QA_BUILD=1 npm run mobile:start"
  echo ""
else
  if [[ "$OSTYPE" == "darwin"* ]]; then
    osascript -e "tell application \"Terminal\" to do script \"cd '$REPO_ROOT' && export TUTORIX_QA_BUILD=1 && npx nx start mobile\"" >/dev/null
  else
  (cd "$REPO_ROOT" && export TUTORIX_QA_BUILD=1 && npx nx start mobile &)
  fi
  for i in $(seq 1 45); do
    lsof -Pi :8081 -sTCP:LISTEN -t >/dev/null 2>&1 && break
    sleep 1
  done
fi

cd "$REPO_ROOT"
npx nx run-android mobile --deviceId="$serial"

echo ""
echo "Logcat:"
echo "  adb -s $serial logcat -c"
echo "  adb -s $serial logcat *:S ReactNativeJS:V | grep 'GraphQL Endpoint'"