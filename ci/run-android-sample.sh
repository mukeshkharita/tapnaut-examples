#!/usr/bin/env bash
# Runs inside the emulator job: every Android sample test (with the browser phone and the TURN
# relay), the flaky test with --retries, and an independent check of the relay.
set -uo pipefail
mkdir -p runs
python3 ci/sample_backend.py 18765 > runs/backend.log 2>&1 &
export ANDROID_SERIAL=emulator-5554   # the second emulator, started later, is named where it's used
adb install -r -g sample-calls.apk
adb shell settings put global hide_error_dialogs 1
adb shell svc power stayon true                       # the screen stays on through the suite
adb shell settings put system screen_off_timeout 1800000
sleep 20
adb logcat -G 16M; adb logcat -b events -G 16M   # kept for the diagnostics below
code=0

echo "::group::TEMPORARY: the notifications test 12 times"
for i in $(seq 12); do
  tapnaut run tests/android-sample/01-notifications.yaml --app-file sample-calls.apk --out runs/notif-$i > runs/notif-$i.txt 2>&1 || {
    grep -E "✗" runs/notif-$i.txt; cat runs/notif-$i/*/notifications.txt | head -c 4000
    adb logcat -b events -d | grep -E "notification_.*samplecalls|am_.*samplecalls" | tail -60
    adb logcat -d | grep -E "SampleCalls|samplecalls.*(clear|CLEAR|stop)|NotificationService" | tail -40; }
  echo "notifications run $i: $(grep -cE '^PASSED' runs/notif-$i.txt) passed"
done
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

echo "::group::A second, smaller emulator, for --parallel"
sdk="${ANDROID_HOME:-$ANDROID_SDK_ROOT}"
bin="$sdk/cmdline-tools/latest/bin"
echo no | "$bin/avdmanager" create avd --force -n second -k "system-images;android-34;google_apis;x86_64" -d pixel_6
nohup "$sdk/emulator/emulator" -avd second -port 5560 -memory 2560 -cores 2 -no-window -gpu swiftshader_indirect \
  -noaudio -no-boot-anim -no-snapshot > runs/second-emulator.log 2>&1 &
second=""
for _ in $(seq 90); do
  [ "$(adb -s emulator-5560 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { second=emulator-5560; break; }
  sleep 2
done
if [ -n "$second" ]; then
  sleep 20
  adb -s $second install -r -g sample-calls.apk
  adb -s $second shell settings put global hide_error_dialogs 1
else
  echo "::error::the second emulator didn't start"; tail -20 runs/second-emulator.log; code=1
fi
echo "::endgroup::"

python3 ci/check_features.py --platform android --device emulator-5554 ${second:+--second $second} || code=1

[ -n "$second" ] && adb -s $second emu kill || true

echo "TAPNAUT_EXIT=$code" >> "$GITHUB_ENV"

echo "::group::Diagnostics"
echo "--- who cancelled the app's notifications (the reason is the last-but-few number), and what ended the app"
adb logcat -b events -d | grep -E "notification_(enqueue|cancel|canceled|cancel_all).*samplecalls|am_(kill|proc_died|crash).*samplecalls|force_stop" | tail -80
for f in $(grep -l '"status": "failed"' runs/*/report.json 2>/dev/null); do
  n="$(dirname "$f")/notifications.txt"; [ -f "$n" ] && { echo "--- $n"; head -c 6000 "$n"; }
done
echo "--- the app's log"
adb logcat -d | grep -E "SampleCalls|AndroidRuntime|tapnaut" | tail -40
echo "--- granting the notification permission by hand"
adb shell pm grant dev.tapnaut.samplecalls android.permission.POST_NOTIFICATIONS; echo "exit=$?"
adb shell cmd appops get dev.tapnaut.samplecalls POST_NOTIFICATION
echo "--- notification permission"
adb shell dumpsys package dev.tapnaut.samplecalls | grep -E "POST_NOTIFICATIONS" | head -3
echo "::endgroup::"
