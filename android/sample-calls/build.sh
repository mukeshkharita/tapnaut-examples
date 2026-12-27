#!/usr/bin/env bash
# Builds Sample Calls with the Android SDK's command-line tools (no Gradle): build.sh OUT.apk
set -euo pipefail
case "${1:-}" in /*) OUT="$1" ;; "") echo "Usage: $0 OUT.apk" >&2; exit 2 ;; *) OUT="$PWD/$1" ;; esac
HERE="$(cd "$(dirname "$0")" && pwd)"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$SDK" ] || { echo "Set ANDROID_HOME to your Android SDK" >&2; exit 1; }
newest() { python3 -c 'import re,sys; print(max(sys.argv[1:], key=lambda p: [int(n) for n in re.findall(r"\d+", p.rsplit("/", 1)[-1])] or [0]))' "$@"; }
BT="$(newest "$SDK"/build-tools/*)"
PLATFORM="$(newest "$SDK"/platforms/android-*)/android.jar"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/classes" "$WORK/dex" "$(dirname "$OUT")"
javac -source 8 -target 8 -nowarn -Xlint:-options -encoding UTF-8 -bootclasspath "$PLATFORM" \
  -d "$WORK/classes" $(find "$HERE/src" -name '*.java')
"$BT/d8" --release --min-api 26 --lib "$PLATFORM" --output "$WORK/dex" $(find "$WORK/classes" -name '*.class')
"$BT/aapt2" link --manifest "$HERE/AndroidManifest.xml" -I "$PLATFORM" -o "$WORK/unsigned.apk"
(cd "$WORK/dex" && zip -q -X "$WORK/unsigned.apk" classes.dex)
"$BT/zipalign" -f -p 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
keytool -genkeypair -keystore "$WORK/key.jks" -storepass sample -keypass sample -alias sample \
  -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=Sample Calls" >/dev/null 2>&1
"$BT/apksigner" sign --ks "$WORK/key.jks" --ks-pass pass:sample --key-pass pass:sample --out "$OUT" "$WORK/aligned.apk"
echo "Built $OUT"
