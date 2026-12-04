#!/bin/bash
# Measures whether the UniFi plugin works through the cloud connector of Site Manager (see IDEAS.md).
# Reads only. Never runs in GitHub Actions. Keeps no build or test results, because they could hold the key.
#
# Usage: scripts/test-unifi-cloud.sh [seconds to measure]
# Asks for a Site Manager API key (unifi.ui.com > API) unless UNIFI_CLOUD_KEY is set.
# With several consoles in the account, set UNIFI_CLOUD_CONSOLE to the ID of one.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${UNIFI_CLOUD_KEY:-}" ]; then
  read -rsp "Site Manager API key: " UNIFI_CLOUD_KEY
  echo
fi

# Finds out about a wrong key before the tests send more requests.
status=$(printf 'header = "X-API-Key: %s"\n' "$UNIFI_CLOUD_KEY" |
  curl --config - --silent --max-time 10 --output /dev/null --write-out '%{http_code}' https://api.ui.com/v1/hosts || true)
echo "API key: ${#UNIFI_CLOUD_KEY} characters, Site Manager answers $status"
if [ "$status" != 200 ]; then
  echo "The test needs the answer 200, so it doesn't run." >&2
  exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export TEST_RUNNER_UNIFI_CLOUD_KEY=$UNIFI_CLOUD_KEY TEST_RUNNER_UNIFI_CLOUD_SECONDS=${1:-60}
if [ -n "${UNIFI_CLOUD_CONSOLE:-}" ]; then export TEST_RUNNER_UNIFI_CLOUD_CONSOLE=$UNIFI_CLOUD_CONSOLE; fi
echo "Building and testing …"
status=0
xcodebuild test -project WellenBieger.xcodeproj -scheme WellenBiegerDeviceTests -destination platform=macOS,arch=arm64 \
  -derivedDataPath "$work/build" -resultBundlePath "$work/result.xcresult" \
  -only-testing:WellenBiegerDeviceTests/UniFiCloudDeviceTests -skipPackageUpdates \
  -onlyUsePackageVersionsFromResolvedFile > "$work/log" 2>&1 || status=$?
grep -E '^MEASURE|[✔✘] Test [a-zA-Z]+\(\)|➜ Test|\*\* TEST|error: ' "$work/log" |
  grep -vE 'linkd' | sed -E 's#consoles/[^/ "]+#consoles/<console>#g' || true
exit $status
