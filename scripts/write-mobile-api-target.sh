#!/usr/bin/env bash
# Copy release API target JSON into the JS bundle + stamp Android versionName/versionCode.
# Usage: write-mobile-api-target.sh qa|store

set -euo pipefail

mode="${1:-}"
if [[ "$mode" != "qa" && "$mode" != "store" ]]; then
  echo "Usage: write-mobile-api-target.sh qa|store" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dest="$REPO_ROOT/libs/shared-graphql/src/generated/mobile-api-target.json"
src="$REPO_ROOT/libs/shared-graphql/src/generated/mobile-api-target.$mode.json"
gradle_file="$REPO_ROOT/apps/mobile/android/app/build.gradle"

node -e "
const fs = require('fs');
const base = JSON.parse(fs.readFileSync('$src', 'utf8'));
const gradle = fs.readFileSync('$gradle_file', 'utf8');
const versionCode = Number(gradle.match(/versionCode\\s+(\\d+)/)?.[1] ?? 0);
const versionName = gradle.match(/versionName\\s+\"([^\"]+)\"/)?.[1] ?? 'unknown';
fs.writeFileSync(
  '$dest',
  JSON.stringify({ ...base, versionCode, versionName }, null, 2) + '\\n',
);
console.log('mobile-api-target.json → $mode', versionName, '(versionCode', versionCode + ')');
"