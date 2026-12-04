#!/usr/bin/env bash
# Play internal / closed testing AAB — release binary, API https://dev.tutorix.tech
# Usage: npm run mobile:qa:android   (or mobile:play:internal)
# USB smoke test first: npm run mobile:qa:android:device

set -euo pipefail

PLATFORM="${1:-}"
if [[ "$PLATFORM" != "android" && "$PLATFORM" != "ios" ]]; then
  echo "Usage: bash scripts/mobile-qa-build.sh android|ios" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

export TUTORIX_QA_BUILD=1
unset TUTORIX_STORE_BUILD

echo "Staging release → https://dev.tutorix.tech (apps/mobile/.env.qa)"
echo ""

if [[ "$PLATFORM" == "android" ]]; then
  bash "$REPO_ROOT/scripts/write-mobile-api-target.sh" qa
  cd apps/mobile/android
  rm -rf \
    app/build/generated/assets/createBundleReleaseJsAndAssets \
    app/build/generated/res/createBundleReleaseJsAndAssets \
    app/build/intermediates/assets/release
  ./gradlew createBundleReleaseJsAndAssets bundleRelease -PtutorixQaBuild

  BUNDLE="app/build/generated/assets/createBundleReleaseJsAndAssets/index.android.bundle"
  bash "$REPO_ROOT/scripts/verify-qa-android-bundle.sh" "$BUNDLE"

  AAB="app/build/outputs/bundle/release/app-release.aab"
  echo ""
  echo "Upload this file to Play Console (internal / closed testing):"
  echo "  $REPO_ROOT/apps/mobile/android/$AAB"
  echo ""
  echo "API: https://dev.tutorix.tech — not production."
else
  cd apps/mobile
  npx react-native build-ios --mode Release
  echo "For TestFlight / closed testing, archive in Xcode with TUTORIX_QA_BUILD=1 in the Release scheme env,"
  echo "or: export TUTORIX_QA_BUILD=1 && xcodebuild archive ... (see docs/PLAY_CLOSED_TESTING.md)."
fi