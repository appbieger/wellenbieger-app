#!/bin/bash
# Records responses of your own UniFi console for the simulator (ADR 0012).
#
# Keeps only the fields the plugin reads: no addresses, keys, MAC addresses, or names. Check the file before you commit.
# The console's certificate isn't checked, so run this only in your own network.
#
# Usage: UNIFI_HOST=<address> scripts/record-unifi-fixtures.sh [seconds]
# Asks for the API key unless UNIFI_API_KEY is set.
set -euo pipefail
cd "$(dirname "$0")/.."
host=${UNIFI_HOST:?Set UNIFI_HOST to the address of your console.}
seconds=${1:-60}
if [ -z "${UNIFI_API_KEY:-}" ]; then
  read -rsp "API key: " UNIFI_API_KEY
  echo
fi
base=/proxy/network/api/s/default/stat
output=WellenBieger/Plugins/UniFi/unifi-recording.json
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The key goes through standard input, so it isn't visible in the process list.
get() {
  printf 'header = "X-API-Key: %s"\n' "$UNIFI_API_KEY" |
    curl --config - --silent --show-error --fail --insecure --max-time 5 "https://$host$base/$1"
}

for ((i = 1; i <= seconds; i++)); do
  get health | jq -c '{data: [.data[] | select(.subsystem == "www" or .subsystem == "wan")
    | {subsystem, "rx_bytes-r", "tx_bytes-r"} | with_entries(select(.value != null))]}' >> "$work/health"
  get device | jq -c '{data: [.data[] | select(.type | IN("udm", "ugw", "uxg"))
    | {type, uplink: {rx_bytes: .uplink.rx_bytes, tx_bytes: .uplink.tx_bytes}}]}' >> "$work/device"
  printf '\r%d/%d' "$i" "$seconds"
  sleep 1
done
echo
jq -n --arg base "$base" --slurpfile health "$work/health" --slurpfile device "$work/device" \
  '{"\($base)/health": $health, "\($base)/device": $device}' > "$work/recording"
mv "$work/recording" "$output"
echo "Saved $output. Check it before you commit."
