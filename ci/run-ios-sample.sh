#!/usr/bin/env bash
# Builds the Sample Shop iOS app (ios/sample-shop) for the simulator, then tests it with Tapnaut:
# the scripted tests in tests/ios-sample, and an exploration with the crawler (no AI).
# Usage: ci/run-ios-sample.sh   (results in runs/; a failed notification test adds notifications.txt)
# ONLY="photo.yaml blocks-and-checks.yaml" FEATURES="live inspect" runs just those (either may be "none").
set -uo pipefail
mkdir -p runs
source ci/ios-common.sh

log "Xcode"; select_xcode; end
log "Simulator"; boot_simulator; end

log "Build Sample Shop"
install_xcodegen
(cd ios/sample-shop && xcodegen generate --quiet) || exit 2
start=$(date +%s)
xcodebuild build -project ios/sample-shop/SampleShop.xcodeproj -scheme SampleShop -configuration Debug \
  -sdk iphonesimulator -destination "id=$UDID" -derivedDataPath /tmp/ss-build \
  COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGNING_ALLOWED=NO > runs/sample-build.log 2>&1
build=$?
echo "build exit $build after $(( $(date +%s) - start )) s"
grep -E " error: |BUILD (SUCCEEDED|FAILED)" runs/sample-build.log | head -20
APP=$(find /tmp/ss-build/Build/Products -maxdepth 2 -name "SampleShop.app" -type d | head -1)
[ $build -eq 0 ] && [ -n "$APP" ] || { echo "Sample Shop didn't build"; exit 2; }
echo "app: $APP"
end

log "Tapnaut"; install_tapnaut; end

code=0
# For the backend tests. Only on this computer's own address: on all of them, its first answers on a
# runner took over a minute.
python3 ci/sample_backend.py 18765 127.0.0.1 > runs/backend.log 2>&1 &
for _ in $(seq 60); do curl -fsS -m 2 http://127.0.0.1:18765/health 2>/dev/null && break; sleep 1; done; echo
tests=tests/ios-sample
if [ -n "${ONLY:-}" ]; then
  tests=/tmp/only/ios-sample; mkdir -p $tests; ln -sfn "$PWD/tests/media" /tmp/only/media
  for t in $ONLY; do [ "$t" = none ] || cp "tests/ios-sample/$t" $tests/; done
fi
log "Scripted tests"
[ "${ONLY:-}" = none ] || tapnaut run $tests --platform ios --device "$UDID" --app-file "$APP" --video always \
  --out runs --junit runs/junit.xml || code=1
end
# The elements on a failed test's last screen, for the log.
for f in $(grep -l '"status": "failed"' runs/*/report.json 2>/dev/null); do
  n=$(ls "$(dirname "$f")"/step-*.txt | tail -1); log "$n"; head -c 5000 "$n"; end
done

log "The commands test files can't cover"
python3 ci/check_features.py --platform ios --device "$UDID" ${FEATURES:+--only "$FEATURES"} || code=1
end

if [ -n "${ONLY:-}${FEATURES:-}" ]; then exit $code; fi

log "Explore with the crawler (no AI)"
tapnaut explore dev.tapnaut.sampleshop --platform ios --device "$UDID" --explorer crawl --max-steps 40 \
  --minutes 10 --save-tests runs/found-tests --fail-on none --out runs || code=1
end

log "tapnaut demo --platform ios (downloads the released app, no API key)"
# Without a bug the checkout passes; with --bug it must fail on the cart total and say why.
env -u ANTHROPIC_API_KEY tapnaut demo --platform ios --device "$UDID" --out runs/demo || code=1
env -u ANTHROPIC_API_KEY tapnaut demo --platform ios --bug --device "$UDID" --out runs/demo-bug | tee runs/demo-bug.txt
bug_exit=${PIPESTATUS[0]}
if [ "$bug_exit" -eq 1 ] && grep -q "That failure is the planted bug" runs/demo-bug.txt; then
  echo "The demo caught the planted bug, as it should."
else
  echo "::error::tapnaut demo --bug didn't catch the planted bug (exit $bug_exit)"; code=1
fi
end

cp ~/.tapnaut/wda/*.log runs/ 2>/dev/null || true
exit $code
