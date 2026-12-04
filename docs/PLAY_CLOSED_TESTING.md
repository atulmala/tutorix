# Play internal testing AAB (staging API)

One goal: a **signed release AAB** whose app calls **`https://dev.tutorix.tech`**, for Play **internal** or **closed** testing.

## Build the AAB

From repo root (release signing must be configured — same as production AAB: `TUTORIX_UPLOAD_*` or `android/local.properties`):

```bash
npm run mobile:play:internal
```

Same as `npm run mobile:qa:android`. Output:

`apps/mobile/android/app/build/outputs/bundle/release/app-release.aab`

The script writes `libs/shared-graphql/src/generated/mobile-api-target.json` (staging URLs baked into JS — not `process.env`), rebuilds the release bundle, verifies it contains `target: qa`, then runs `bundleRelease`.

**Do not** use `npm run mobile:store:android` for this track — that AAB points at **production** (`www.tutorix.tech`).

## Upload

Play Console → your app → **Testing** → **Internal testing** (or Closed) → create release → upload `app-release.aab`.

Bump `versionCode` in `apps/mobile/android/app/build.gradle` before each upload if Play rejects a duplicate.

## Optional: confirm on a phone before upload

```bash
npm run mobile:qa:android:device
adb logcat -c && adb logcat | grep "GraphQL Endpoint"
```

Expect `https://dev.tutorix.tech/api/graphql`. Uninstall any debug build first if install fails with signature mismatch.

**Version + API in logcat (Play or USB release):**

```bash
adb logcat -c && adb logcat | grep -E "Tutorix Build|GraphQL Endpoint"
```

`[Tutorix Build]` includes `versionName`, `versionCode`, `bundleTarget`, `configuredGraphql`, and `resolvedGraphql`.  
If you see `bundleTarget: qa` but `resolvedGraphql` is `www.tutorix.tech`, rebuild with the latest `mobile:play:internal` (circular-import fix in `bundle-api-target.ts`).

## Server

Staging EC2 up (`bash scripts/tutorix-aws-env.sh staging start`), sandbox payment keys on that server, testers use **staging** accounts.

## iOS (TestFlight staging)

```bash
npm run mobile:qa:ios
```

Archive in Xcode with `TUTORIX_QA_BUILD=1` for the same staging URLs (see `apps/mobile/ios` bundle phase).