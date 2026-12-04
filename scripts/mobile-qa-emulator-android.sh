#!/usr/bin/env bash
# QA release on an Android emulator (same inlined JS as QA AAB). Use when a USB phone
# is connected so device scripts do not pick the wrong target.
#
# Usage:
#   npm run mobile:qa:android:emulator
#   AVD_NAME=Pixel_10a npm run mobile:qa:android:emulator
#
# After install, in another terminal:
#   adb -e logcat -c && adb -e logcat | grep "GraphQL Endpoint"

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

export TUTORIX_QA_BUILD=1
unset TUTORIX_STORE_BUILD

if ! command -v adb >/dev/null 2>&1; then
  echo "adb not found. Install Android platform-tools." >&2
  exit 1
fi

pick_emulator_serial() {
  adb devices | awk 'NR>1 && $2=="device" && $1 ~ /^emulator-/ { print $1; exit }'
}

serial="$(pick_emulator_serial || true)"

if [[ -z "$serial" ]]; then
  avd="${AVD_NAME:-}"
  if [[ -z "$avd" ]] && command -v emulator >/dev/null 2>&1; then
    avd="$(emulator -list-avds 2>/dev/null | head -1 || true)"
  fi
  if [[ -z "$avd" ]]; then
    echo "No emulator running and no AVD found. Create one in Android Studio or set AVD_NAME." >&2
    exit 1
  fi
  if ! command -v emulator >/dev/null 2>&1; then
    echo "No emulator device. Start an AVD from Android Studio, then re-run." >&2
    exit 1
  fi
  echo "Starting AVD: $avd"
  nohup emulator -avd "$avd" -no-snapshot-load >/tmp/tutorix-emulator.log 2>&1 &
  adb wait-for-device
  boot=""
  for _ in $(seq 1 60); do
    boot="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
    [[ "$boot" == "1" ]] && break
    sleep 2
  done
  if [[ "$boot" != "1" ]]; then
    echo "Emulator did not finish booting. See /tmp/tutorix-emulator.log" >&2
    exit 1
  fi
  serial="$(pick_emulator_serial || true)"
fi

if [[ -z "$serial" ]]; then
  echo "Could not find emulator serial after start." >&2
  exit 1
fi

export ANDROID_SERIAL="$serial"
echo "TUTORIX_QA_BUILD=1 → apps/mobile/.env.qa (https://dev.tutorix.tech)"
echo "Target emulator: $ANDROID_SERIAL"
echo ""

# Debug (Metro) and release (upload keystore) use different signatures — uninstall first.
if adb uninstall com.tutorix.tech >/dev/null 2>&1; then
  echo "Removed previous com.tutorix.tech (e.g. debug install) so release can install."
else
  echo "No previous install to remove (or already uninstalled)."
fi
echo ""

bash "$REPO_ROOT/scripts/write-mobile-api-target.sh" qa

cd apps/mobile/android
rm -rf \
  app/build/generated/assets/createBundleReleaseJsAndAssets \
  app/build/generated/res/createBundleReleaseJsAndAssets \
  app/build/intermediates/assets/release

./gradlew createBundleReleaseJsAndAssets installRelease -PtutorixQaBuild

BUNDLE="app/build/generated/assets/createBundleReleaseJsAndAssets/index.android.bundle"
bash "$REPO_ROOT/scripts/verify-qa-android-bundle.sh" "$BUNDLE"

echo ""
echo "Installed QA release on emulator. Open Tutorix, then:"
echo "  adb -s $ANDROID_SERIAL logcat -c"
echo "  adb -s $ANDROID_SERIAL logcat | grep 'GraphQL Endpoint'"
echo ""
echo "Expect: https://dev.tutorix.tech/api/graphql"