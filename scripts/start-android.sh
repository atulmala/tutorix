#!/bin/bash

# Script to start Android app with Metro bundler
# This ensures Metro bundler is running before launching the Android app

set -e

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "🚀 Starting Android development environment..."
echo ""

bash "$REPO_ROOT/scripts/mobile-link-hoisted-native-deps.sh"

# Use a normal Gradle home (not a stale sandbox cache) for native prefab paths.
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$HOME/.gradle}"
echo ""

# Check if Metro is already running
if lsof -Pi :8081 -sTCP:LISTEN -t >/dev/null ; then
    echo "✅ Metro bundler is already running on port 8081"
else
    echo "📦 Starting Metro bundler in its own terminal window..."

    if [[ "$OSTYPE" == "darwin"* ]] && [ -t 1 ]; then
        # Open Metro in a separate, persistent Terminal.app window so its
        # logs (JS errors, LogBox output, etc.) stay visible and don't get
        # swallowed by backgrounding it inside this script's shell.
        osascript -e "tell application \"Terminal\" to do script \"cd '$REPO_ROOT' && npx nx start mobile\"" >/dev/null
        osascript -e 'tell application "Terminal" to activate' >/dev/null
    else
        # Non-macOS or non-interactive fallback: background it in this shell.
        npx nx start mobile &
    fi

    echo "⏳ Waiting for Metro bundler to be ready..."
    # Wait for Metro to be ready (check if port 8081 is listening)
    for i in {1..30}; do
        if lsof -Pi :8081 -sTCP:LISTEN -t >/dev/null ; then
            echo "✅ Metro bundler is ready!"
            break
        fi
        sleep 1
    done

    if ! lsof -Pi :8081 -sTCP:LISTEN -t >/dev/null ; then
        echo "❌ Metro bundler failed to start. Please start it manually with: npm run mobile:start"
        exit 1
    fi
fi

echo ""
echo "📱 Starting Android app..."
echo ""

# USB phones cannot reach the Mac's LAN address. Forward Metro and the API
# over the cable. The app calls 127.0.0.1, which only works while these
# tunnels are up. `localhost` is not used: Android tries IPv6 first and stalls.
if ! bash "$REPO_ROOT/scripts/mobile-android-usb-tunnel.sh"; then
    echo ""
    echo "⚠️  Continuing without USB tunnels — GraphQL login will show \"Network request failed\"."
    echo "    After reboot: unlock phone, accept USB debugging, then run: npm run mobile:android:tunnel"
    echo ""
fi

# Gradle requires JAVA_HOME/bin/java. Older shells still export Android Studio's
# removed jre path; prefer an installed JDK 17 when the current value is unusable.
if [[ -z "${JAVA_HOME:-}" || ! -x "${JAVA_HOME}/bin/java" ]]; then
    if resolved_java_home="$(/usr/libexec/java_home -v 17 2>/dev/null)" && [[ -x "${resolved_java_home}/bin/java" ]]; then
        export JAVA_HOME="$resolved_java_home"
    elif [[ -x "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java" ]]; then
        export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
    fi
fi

# Run Android app (this will connect to the running Metro bundler)
npx nx run-android mobile

echo ""
echo "✅ Android app launched!"
echo ""
echo "💡 Tips:"
echo "   - Metro bundler is running in its own Terminal window (or backgrounded if one couldn't be opened)"
echo "   - To stop Metro, run: lsof -ti:8081 | xargs kill"
echo "   - To restart Metro, run: npm run mobile:start"
echo "   - JS-only changes: shake device → Reload (no need to re-run this script)"
if adb devices 2>/dev/null | grep -q '_adb-tls-connect._tcp'; then
    echo "   - Wireless ADB is slow for large debug APKs; use a USB cable for faster :app:installDebug"
fi
