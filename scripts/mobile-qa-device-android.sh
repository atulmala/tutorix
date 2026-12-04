#!/usr/bin/env bash
# Install a QA release build on a USB-connected Android device (same inlined JS as the QA AAB).
# Requires release signing (TUTORIX_UPLOAD_*), same as mobile:store:android / mobile:qa:android.
#
# Usage: bash scripts/mobile-qa-device-android.sh
#
# Before running:
#   - Staging up: bash scripts/tutorix-aws-env.sh staging status  (start if stopped)
#   - Phone: USB debugging on, cable attached, adb devices shows the device
#   - Phone can reach https://dev.tutorix.tech (Wi‑Fi or mobile data)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

export TUTORIX_QA_BUILD=1
unset TUTORIX_STORE_BUILD

echo "TUTORIX_QA_BUILD=1 → apps/mobile/.env.qa (https://dev.tutorix.tech)"
echo ""

if ! command -v adb >/dev/null 2>&1; then
  echo "adb not found. Install Android platform-tools." >&2
  exit 1
fi

devices="$(adb devices | awk 'NR>1 && $2=="device" { print $1 }')"
count="$(echo "$devices" | grep -c . || true)"
if [[ "$count" -eq 0 ]]; then
  echo "No Android device in 'device' state. Check USB debugging and run: adb devices" >&2
  exit 1
fi

if [[ -n "${ANDROID_SERIAL:-}" ]]; then
  if ! echo "$devices" | grep -qx "$ANDROID_SERIAL"; then
    echo "ANDROID_SERIAL=$ANDROID_SERIAL is not connected (adb devices)." >&2
    exit 1
  fi
  serial="$ANDROID_SERIAL"
else
  usb_serials="$(echo "$devices" | awk '!/^emulator-/')"
  usb_count="$(echo "$usb_serials" | grep -c . || true)"
  if [[ "$usb_count" -eq 0 ]]; then
    echo "No USB phone/tablet — only emulator(s) listed. Use: npm run mobile:qa:android:emulator" >&2
    exit 1
  fi
  if [[ "$usb_count" -gt 1 ]]; then
    echo "Multiple USB devices. Set ANDROID_SERIAL to one of:" >&2
    echo "$usb_serials" | sed 's/^/  /' >&2
    exit 1
  fi
  serial="$(echo "$usb_serials" | head -1)"
fi

if echo "$devices" | grep -q '^emulator-'; then
  echo "Emulator also connected — installing only on USB device (not emulator)."
  echo "  Gradle fails the whole install if the emulator still has a debug-signed APK."
fi

export ANDROID_SERIAL="$serial"
echo "Target device: $ANDROID_SERIAL"
echo ""

# Debug (Metro) and release (upload keystore) use different signatures — uninstall first.
if adb -s "$ANDROID_SERIAL" uninstall com.tutorix.tech >/dev/null 2>&1; then
  echo "Removed previous com.tutorix.tech on $ANDROID_SERIAL."
else
  echo "No existing com.tutorix.tech on $ANDROID_SERIAL (fresh install is fine)."
fi
echo ""

bash "$REPO_ROOT/scripts/write-mobile-api-target.sh" qa

cd apps/mobile/android
# Drop only the release JS bundle (avoid :app:clean — it can fail on debug CMake/ndk cache).
rm -rf \
  app/build/generated/assets/createBundleReleaseJsAndAssets \
  app/build/generated/res/createBundleReleaseJsAndAssets \
  app/build/intermediates/assets/release
./gradlew createBundleReleaseJsAndAssets installRelease -PtutorixQaBuild

BUNDLE="app/build/generated/assets/createBundleReleaseJsAndAssets/index.android.bundle"
bash "$REPO_ROOT/scripts/verify-qa-android-bundle.sh" "$BUNDLE"

echo ""
echo "Installed QA release on device. Open Tutorix — traffic goes to staging (sandbox payments on server)."
echo "To produce the Play AAB after smoke test: npm run mobile:qa:android"