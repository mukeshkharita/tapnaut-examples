# Shared steps for the iOS runs (sourced by run-ios.sh and run-ios-sample.sh).

# Each stage prints how long it took, to see where a run's time goes.
log() { STAGE="$1"; STAGE_START=$(date +%s); echo "::group::$1"; }
end() { echo "::endgroup::"; echo "⏱ $STAGE: $(( $(date +%s) - STAGE_START )) s"; }

# The newest Xcode on the runner.
select_xcode() {
  local xcode
  xcode=$(ls -d /Applications/Xcode_*.app 2>/dev/null | python3 -c 'import re,sys; ps=sys.stdin.read().split(); print(max(ps, key=lambda p: [int(n) for n in re.findall(r"\d+", p)]) if ps else "")')
  [ -n "$xcode" ] && sudo xcode-select -switch "$xcode"
  xcodebuild -version
  sudo mdutil -a -i off >/dev/null 2>&1 || true   # Spotlight indexing slows a fresh runner
}

# Boots an iPhone simulator on the newest iOS runtime; sets UDID.
boot_simulator() {
  UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
d = json.load(sys.stdin)["devices"]
best = None
for runtime, devs in d.items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not m: continue
    v = (int(m[1]), int(m[2]))
    for x in devs:
        if x["name"].startswith("iPhone") and "Pro" not in x["name"] and (best is None or v > best[0]):
            best = (v, x["udid"], x["name"])
print(best[1] if best else "")
')
  [ -n "$UDID" ] || { echo "no iPhone simulator available"; exit 2; }
  xcrun simctl list devices | grep "$UDID"
  xcrun simctl boot "$UDID" || true
}

# Installs Tapnaut from ci/ and builds its simulator helper (skipped when already built).
install_tapnaut() {
  python3 -m venv /tmp/tn && /tmp/tn/bin/pip install -q --cache-dir "$HOME/.cache/pip-tapnaut" ci/tapnaut-*.tar.gz
  export PATH="/tmp/tn/bin:$PATH"
  tapnaut --version
  xcrun simctl bootstatus "$UDID" -b
  tapnaut ios setup || exit 2
  tapnaut devices
}
