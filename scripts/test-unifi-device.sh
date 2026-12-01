#!/bin/bash
# Tests the UniFi plugin against your own console and measures how often its values change (ADR 0012).
# Reads only. Never runs in GitHub Actions. Keeps no build or test results, because they could hold the address or key.
#
# Usage: UNIFI_HOST=console.example scripts/test-unifi-device.sh [seconds to measure] [name of a single test]
# Asks for the address and the API key unless UNIFI_HOST and UNIFI_API_KEY are set.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -n "${UNIFI_HOST:-}" ] || read -rp "Address of the console: " UNIFI_HOST
if [ -z "${UNIFI_API_KEY:-}" ]; then
  read -rsp "API key: " UNIFI_API_KEY
  echo
fi
UNIFI_HOST=${UNIFI_HOST#https://}
UNIFI_HOST=${UNIFI_HOST%/}
case $UNIFI_HOST in *:*) endpoint=$UNIFI_HOST ;; *) endpoint=$UNIFI_HOST:443 ;; esac

if ! certificate=$(openssl s_client -connect "$endpoint" < /dev/null 2> /dev/null | openssl x509 2> /dev/null); then
  echo "No answer from the console. Check the address and that this Mac is in its network." >&2
  exit 1
fi
fingerprint=$(openssl x509 -noout -fingerprint -sha256 <<< "$certificate" | sed 's/.*=//')
echo "SHA-256 fingerprint of the certificate: $fingerprint"
read -rp "Is this your console? The API key is sent to it. [y/N] " answer
[ "$answer" = y ] || exit 1

# Tells a wrong key from an API that doesn't accept keys, before the tests send more requests.
# The public key is pinned, so the API key goes only to the console confirmed above.
pin=$(openssl x509 -noout -pubkey <<< "$certificate" | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64)
status_of() {
  printf 'header = "X-API-Key: %s"\n' "$UNIFI_API_KEY" |
    curl --config - --silent --insecure --pinnedpubkey "sha256//$pin" --max-time 10 --output /dev/null \
      --write-out '%{http_code}' "https://$UNIFI_HOST$1" || true
}
official=$(status_of /proxy/network/integration/v1/sites)
legacy=$(status_of /proxy/network/api/s/default/stat/health)
echo "API key: ${#UNIFI_API_KEY} characters, official API answers $official, legacy API answers $legacy"
if [ "$legacy" != 200 ]; then
  echo "The plugin needs the legacy API to answer 200, so the tests don't run." >&2
  exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export TEST_RUNNER_UNIFI_HOST=$UNIFI_HOST TEST_RUNNER_UNIFI_API_KEY=$UNIFI_API_KEY
export TEST_RUNNER_UNIFI_FINGERPRINT=$fingerprint TEST_RUNNER_UNIFI_SECONDS=${1:-60}
only=()
if [ -n "${2:-}" ]; then only=("-only-testing:WellenBiegerDeviceTests/UniFiDeviceTests/$2()"); fi
echo "Building and testing …"
status=0
xcodebuild test -project WellenBieger.xcodeproj -scheme WellenBiegerDeviceTests -destination platform=macOS,arch=arm64 \
  -derivedDataPath "$work/build" -resultBundlePath "$work/result.xcresult" ${only[@]+"${only[@]}"} -skipPackageUpdates \
  -onlyUsePackageVersionsFromResolvedFile > "$work/log" 2>&1 || status=$?
grep -E '^MEASURE|[✔✘] Test [a-zA-Z]+\(\)|➜ Test|\*\* TEST|error: ' "$work/log" |
  grep -vE 'linkd' | sed -e "s/$UNIFI_HOST/<address>/g" -e "s/$fingerprint/<fingerprint>/g" || true
exit $status
