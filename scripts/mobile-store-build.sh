#!/usr/bin/env bash
# Build a store binary with production GraphQL / legal URLs inlined.
# Usage: bash scripts/mobile-store-build.sh android|ios

set -euo pipefail

PLATFORM="${1:-}"
if [[ "$PLATFORM" != "android" && "$PLATFORM" != "ios" ]]; then
  echo "Usage: bash scripts/mobile-store-build.sh android|ios" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

export TUTORIX_STORE_BUILD=1
unset TUTORIX_QA_BUILD

echo "TUTORIX_STORE_BUILD=1"
echo "GraphQL will be inlined from apps/mobile/.env.store"

if [[ "$PLATFORM" == "android" ]]; then
  bash "$REPO_ROOT/scripts/write-mobile-api-target.sh" store
  cd apps/mobile/android
  rm -rf \
    app/build/generated/assets/createBundleReleaseJsAndAssets \
    app/build/generated/res/createBundleReleaseJsAndAssets \
    app/build/intermediates/assets/release
  ./gradlew bundleRelease
  echo "AAB: apps/mobile/android/app/build/outputs/bundle/release/app-release.aab"
else
  cd apps/mobile
  npx react-native build-ios --mode Release
  echo "For App Store upload, archive in Xcode (Product > Archive). Release bundles always use apps/mobile/.env.store."
fi
