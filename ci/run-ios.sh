#!/usr/bin/env bash
# Builds the Wikipedia iOS app for the simulator, then tests it with Tapnaut: the scripted
# search test, and an exploration with the crawler (no AI). Runs on a GitHub macOS runner.
# Usage: ci/run-ios.sh   (results in runs/)
set -uo pipefail
WIKIPEDIA_COMMIT=1da893434059b61082398400b060b50c16d2f1c9   # wikimedia/wikipedia-ios releases/2026.10.13
# (newer releases use iOS 27 APIs that need Xcode 27; GitHub runners have Xcode 26 in Dec 2026)
mkdir -p runs
log() { echo "::group::$1"; }
end() { echo "::endgroup::"; }

log "Xcode"
XCODE=$(ls -d /Applications/Xcode_*.app 2>/dev/null | python3 -c 'import re,sys; ps=sys.stdin.read().split(); print(max(ps, key=lambda p: [int(n) for n in re.findall(r"\d+", p)]) if ps else "")')
[ -n "$XCODE" ] && sudo xcode-select -switch "$XCODE"
xcodebuild -version
sudo mdutil -a -i off >/dev/null 2>&1 || true   # Spotlight indexing slows a fresh runner
end

log "Simulator"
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
end

log "Build Wikipedia for the simulator"
# A build from an earlier run (cached by the workflow) is used as is: building takes ~30 minutes.
if [ -d /tmp/wp-app/Wikipedia.app ]; then
  echo "using the cached build of $WIKIPEDIA_COMMIT"
  APP=/tmp/wp-app/Wikipedia.app
else
for attempt in 1 2 3; do   # network hiccups happen on hosted runners
  rm -rf /tmp/wikipedia-ios
  git clone -q --filter=blob:none https://github.com/wikimedia/wikipedia-ios /tmp/wikipedia-ios && break
  echo "clone failed (attempt $attempt)"; sleep $((attempt * 20))
done
git -C /tmp/wikipedia-ios checkout -q "$WIKIPEDIA_COMMIT" || { echo "couldn't download Wikipedia"; exit 2; }
# Writes Configurations/OpenSourceDebug.xcconfig (Wikimedia's own non-interactive CI mode).
(cd /tmp/wikipedia-ios && scripts/setup_bundle_id ci)
start=$(date +%s)
xcodebuild build -project /tmp/wikipedia-ios/Wikipedia.xcodeproj -scheme Wikipedia -configuration Debug \
  -sdk iphonesimulator -destination "id=$UDID" -derivedDataPath /tmp/wp-build \
  -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO > runs/wikipedia-build.log 2>&1
build=$?
echo "build exit $build after $(( $(date +%s) - start )) s"
tail -30 runs/wikipedia-build.log
APP=$(find /tmp/wp-build/Build/Products -maxdepth 2 -name "Wikipedia.app" -type d | head -1)
[ $build -eq 0 ] && [ -n "$APP" ] || { echo "Wikipedia didn't build"; exit 2; }
mkdir -p /tmp/wp-app && cp -R "$APP" /tmp/wp-app/ && APP=/tmp/wp-app/Wikipedia.app
fi
echo "app: $APP"
end

log "Tapnaut"
python3 -m venv /tmp/tn && /tmp/tn/bin/pip install -q ci/tapnaut-*.tar.gz
export PATH="/tmp/tn/bin:$PATH"
tapnaut --version
xcrun simctl bootstatus "$UDID" -b
tapnaut ios setup || exit 2
tapnaut devices
end

code=0
log "Scripted test: Wikipedia search"
tapnaut run tests/ios-wikipedia --platform ios --device "$UDID" --app-file "$APP" --video always \
  --out runs --junit runs/junit.xml || code=1
end

log "Explore with the crawler (no AI)"
tapnaut explore org.wikimedia.wikipedia --platform ios --device "$UDID" --explorer crawl --max-steps 40 \
  --minutes 15 --avoid Donate --save-tests runs/found-tests --fail-on none --out runs || code=1
end

cp ~/.tapnaut/wda/*.log runs/ 2>/dev/null || true
exit $code
