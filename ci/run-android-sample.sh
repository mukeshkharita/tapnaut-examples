#!/usr/bin/env bash
# Runs inside the emulator job: installs Sample Calls and runs the Android device-steps tests.
set -uo pipefail
adb install -r -g sample-calls.apk
adb shell settings put global hide_error_dialogs 1
sleep 20
tapnaut run tests/android-sample --app-file sample-calls.apk --video always --out runs --junit runs/junit.xml
echo "TAPNAUT_EXIT=$?" >> "$GITHUB_ENV"

echo "::group::Diagnostics"
echo "--- the app's log"
adb logcat -d | grep -E "SampleCalls|AndroidRuntime|NotificationService|tapnaut" | tail -60
echo "--- its notifications (dumpsys)"
adb shell dumpsys notification --noredact | grep -E "pkg=dev.tapnaut|android.title|android.text" | head -20
echo "--- notification permission"
adb shell dumpsys package dev.tapnaut.samplecalls | grep -E "POST_NOTIFICATIONS" | head -3
echo "--- notification listeners"
adb shell dumpsys notification | grep -iE "enabled listeners|tapnaut" | head -10
echo "::endgroup::"
