#!/usr/bin/env bash
# Builds the Sample Shop iOS app (ios/sample-shop) for the simulator, then tests it with Tapnaut:
# the scripted tests in tests/ios-sample, and an exploration with the crawler (no AI).
# Usage: ci/run-ios-sample.sh   (results in runs/)
set -uo pipefail
mkdir -p runs
source ci/ios-common.sh

log "Xcode"; select_xcode; end
log "Simulator"; boot_simulator; end

log "Build Sample Shop"
# Without these, Homebrew first updates itself: 26 minutes on an Intel runner.
command -v xcodegen >/dev/null || HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 \
  HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1 brew install xcodegen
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
log "Scripted tests"
tapnaut run tests/ios-sample --platform ios --device "$UDID" --app-file "$APP" --video always \
  --out runs --junit runs/junit.xml || code=1
end

log "Explore with the crawler (no AI)"
tapnaut explore dev.tapnaut.sampleshop --platform ios --device "$UDID" --explorer crawl --max-steps 40 \
  --minutes 10 --save-tests runs/found-tests --fail-on none --out runs || code=1
end

cp ~/.tapnaut/wda/*.log runs/ 2>/dev/null || true
exit $code
