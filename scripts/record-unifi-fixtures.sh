#!/bin/bash
# Records responses of your own UniFi console for the simulator (ADR 0012).
#
# Keeps only the fields the plugin reads: no addresses, keys, MAC addresses, or names. Check the file before you commit.
#
# In your own network, with a local API key. The console's certificate isn't checked:
#   UNIFI_HOST=console.example scripts/record-unifi-fixtures.sh [count]
# From anywhere, with an API key from unifi.ui.com > Settings > API Keys. Needs console firmware 5.0.3 or later:
#   scripts/record-unifi-fixtures.sh [count]
#
# Asks for the API key unless UNIFI_API_KEY is set.
set -euo pipefail
cd "$(dirname "$0")/.."
cloud=https://api.ui.com/v1
count=${1:-60}
if [ -z "${UNIFI_API_KEY:-}" ]; then
  read -rsp "API key: " UNIFI_API_KEY
  echo
fi
local_base=/proxy/network/api/s/default/stat
output=WellenBieger/Plugins/UniFi/unifi-recording.json
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The key goes through standard input, so it isn't visible in the process list.
get() {
  local url=$1
  shift
  printf 'header = "X-API-Key: %s"\n' "$UNIFI_API_KEY" |
    curl --config - --silent --show-error --fail --max-time 30 "$@" "$url"
}

if [ -n "${UNIFI_HOST:-}" ]; then
  base="https://$UNIFI_HOST$local_base"
  options=(--insecure)
  delay=1
else
  get "$cloud/hosts" | jq -r '.data[] | [.id, .reportedState.hostname // .reportedState.name // "Console"] | @tsv' > "$work/hosts"
  if [ ! -s "$work/hosts" ]; then
    echo "The API key has no consoles." >&2
    exit 1
  fi
  line=1
  if [ "$(wc -l < "$work/hosts")" -gt 1 ]; then
    cut -f 2 "$work/hosts" | cat -n
    read -rp "Number of the console: " line
  fi
  id=$(sed -n "$((line))p" "$work/hosts" | cut -f 1)
  base="$cloud/connector/consoles/${id:?No such console.}$local_base"
  options=(--proto =https)
  # Two requests per round, and the connector allows 100 requests per minute.
  delay=2
fi

# One round: both responses, kept only if both are complete.
record() {
  get "$base/health" "${options[@]}" | jq -c '{data: [.data[] | select(.subsystem == "www" or .subsystem == "wan")
    | {subsystem, "rx_bytes-r", "tx_bytes-r"} | with_entries(select(.value != null))]}' > "$work/round-health" &&
    get "$base/device" "${options[@]}" | jq -c '{data: [.data[] | select(.type | IN("udm", "ugw", "uxg"))
    | {type, uplink: {rx_bytes: .uplink.rx_bytes, tx_bytes: .uplink.tx_bytes}}]}' > "$work/round-device" &&
    cat "$work/round-health" >> "$work/health" &&
    cat "$work/round-device" >> "$work/device"
}

failures=0
saved=0
for ((i = 1; i <= count; i++)); do
  if record; then
    failures=0
    saved=$((saved + 1))
  else
    failures=$((failures + 1))
    echo "Round $i failed, skipping it." >&2
    if [ "$failures" -eq 3 ]; then
      echo "Three rounds in a row failed, stopping." >&2
      break
    fi
  fi
  printf '\r%d/%d' "$i" "$count"
  sleep "$delay"
done
echo
if [ "$saved" -eq 0 ]; then
  echo "Nothing recorded." >&2
  exit 1
fi
# The counters start at a neutral value, so they don't show the total traffic. Their differences stay the same.
jq -n --arg base "$local_base" --slurpfile health "$work/health" --slurpfile device "$work/device" '
  def shift(key): (first($device[].data[].uplink[key] | numbers) // 0) as $first
    | map(.data[].uplink[key] |= if type == "number" then . - $first + 1000000000 else . end);
  {"\($base)/health": $health, "\($base)/device": ($device | shift("rx_bytes") | shift("tx_bytes"))}' \
  > "$work/recording"
mv "$work/recording" "$output"
echo "Saved $saved rounds to $output. Check it before you commit."
