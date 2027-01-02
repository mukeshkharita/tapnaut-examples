#!/usr/bin/env bash
# Runs inside the emulator job: every Android sample test (with the browser phone and the TURN
# relay), the flaky test with --retries, and an independent check of the relay.
set -uo pipefail
mkdir -p runs
python3 ci/sample_backend.py 18765 > runs/backend.log 2>&1 &
adb install -r -g sample-calls.apk
adb shell settings put global hide_error_dialogs 1
adb shell svc power stayon true                       # the screen stays on through the suite
adb shell settings put system screen_off_timeout 1800000
sleep 20
code=0

echo "::group::TEMPORARY: the lock-screen test 15 times (#78)"
for i in $(seq 15); do
  tapnaut run tests/android-sample/02-lock-screen.yaml --app-file sample-calls.apk --out runs/lock-$i > runs/lock-$i.txt 2>&1; echo "lock run $i exit $?"; grep -E "✗|PASSED|FAILED" runs/lock-$i.txt
done
adb logcat -d -s SampleCalls | grep -E "screen (off|still on)|full-screen call shown" || true
echo "::endgroup::"

echo "::group::Every feature (tests/android-sample), with --relay"
tapnaut run tests/android-sample --app-file sample-calls.apk --relay --video always --out runs \
  --junit runs/junit.xml || code=1
python3 - <<'PY' || code=1
import json, pathlib
reports = [json.loads(p.read_text()) for p in pathlib.Path("runs").glob("*/report.json")]
relay = [r["relay"] for r in reports if r.get("relay")]
print("relay in the reports:", relay[:1])
assert relay, "no relay line in the reports"
PY
echo "::endgroup::"

echo "::group::Retries: a test that fails once is reported as flaky"
tapnaut run tests/android-flaky --retries 1 --out runs/flaky | tee runs/flaky.txt
grep -q "0 passed, 1 flaky, 0 failed" runs/flaky.txt && echo "flaky: as expected" || { echo "flaky: NOT reported"; code=1; }
echo "::endgroup::"

echo "::group::TURN relay with an independent client"
python3 ci/relay_check.py || code=1
echo "::endgroup::"

echo "TAPNAUT_EXIT=$code" >> "$GITHUB_ENV"

echo "::group::Diagnostics"
echo "--- the app's log"
adb logcat -d | grep -E "SampleCalls|AndroidRuntime|tapnaut" | tail -40
echo "--- granting the notification permission by hand"
adb shell pm grant dev.tapnaut.samplecalls android.permission.POST_NOTIFICATIONS; echo "exit=$?"
adb shell cmd appops get dev.tapnaut.samplecalls POST_NOTIFICATION
echo "--- notification permission"
adb shell dumpsys package dev.tapnaut.samplecalls | grep -E "POST_NOTIFICATIONS" | head -3
echo "::endgroup::"
