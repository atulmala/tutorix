#!/usr/bin/env bash
# Confirm release JS was built with mobile-api-target.qa (Play internal / staging).
# Store release bundles do not embed https://dev.tutorix.tech/api/graphql.

set -euo pipefail

bundle="${1:-}"
if [[ -z "$bundle" || ! -f "$bundle" ]]; then
  echo "Usage: verify-qa-android-bundle.sh <path-to-index.android.bundle>" >&2
  exit 1
fi

if grep -qa 'https://dev\.tutorix\.tech/api/graphql' "$bundle"; then
  echo "Verified QA/staging bundle (dev.tutorix.tech/api/graphql present)."
  exit 0
fi

echo "ERROR: not a staging bundle — missing dev GraphQL URL (wrong json or store build)." >&2
exit 1