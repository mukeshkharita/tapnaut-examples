#!/usr/bin/env bash
# Runs inside the emulator job: installs Sample Calls and runs the Android device-steps tests.
set -uo pipefail
adb install -r -g sample-calls.apk
adb shell settings put global hide_error_dialogs 1
sleep 20
tapnaut run tests/android-sample --app-file sample-calls.apk --video always --out runs --junit runs/junit.xml
echo "TAPNAUT_EXIT=$?" >> "$GITHUB_ENV"
