#!/bin/bash
# Tests the FRITZ!Box plugin against your own box and measures how often its values change (ADR 0012).
# Reads only, without a sign-in. Never runs in GitHub Actions. Keeps no build or test results, because they could hold
# the address.
#
# Usage: FRITZBOX_HOST=fritz.box scripts/test-fritzbox-device.sh [seconds to measure] [name of a single test]
# Asks for the address unless FRITZBOX_HOST is set.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -n "${FRITZBOX_HOST:-}" ] || read -rp "Address of the FRITZ!Box: " FRITZBOX_HOST
case $FRITZBOX_HOST in *:*) endpoint=$FRITZBOX_HOST ;; *) endpoint=$FRITZBOX_HOST:49443 ;; esac
if ! certificate=$(openssl s_client -connect "$endpoint" < /dev/null 2> /dev/null | openssl x509 2> /dev/null); then
  echo "No answer from the FRITZ!Box. Check the address and that this Mac is in its network." >&2
  exit 1
fi
fingerprint=$(openssl x509 -noout -fingerprint -sha256 <<< "$certificate" | sed 's/.*=//')
echo "SHA-256 fingerprint of the certificate: $fingerprint"
read -rp "Is this your FRITZ!Box? [y/N] " answer
[ "$answer" = y ] || exit 1

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export TEST_RUNNER_FRITZBOX_HOST=$FRITZBOX_HOST TEST_RUNNER_FRITZBOX_FINGERPRINT=$fingerprint
export TEST_RUNNER_FRITZBOX_SECONDS=${1:-60}
only=(-only-testing:WellenBiegerDeviceTests/FritzBoxDeviceTests)
if [ -n "${2:-}" ]; then only=("-only-testing:WellenBiegerDeviceTests/FritzBoxDeviceTests/$2()"); fi
echo "Building and testing …"
status=0
xcodebuild test -project WellenBieger.xcodeproj -scheme WellenBiegerDeviceTests -destination platform=macOS,arch=arm64 \
  -derivedDataPath "$work/build" -resultBundlePath "$work/result.xcresult" "${only[@]}" -skipPackageUpdates \
  -onlyUsePackageVersionsFromResolvedFile > "$work/log" 2>&1 || status=$?
grep -E '^MEASURE|[✔✘] Test [a-zA-Z]+\(\)|➜ Test|\*\* TEST|error: ' "$work/log" |
  grep -vE 'linkd' | sed -e "s/$FRITZBOX_HOST/<address>/g" -e "s/$fingerprint/<fingerprint>/g" || true
exit $status
