#!/bin/bash
# Records responses of your own UniFi console for the simulator (ADR 0012).
#
# Keeps only the fields the plugin reads and replaces all IDs: no addresses, keys, MAC addresses, or names. Skips values
# the console repeats. Check the file before you commit.
#
# In your own network, with a local API key. Asks you to confirm the console's certificate and pins it:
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
local_base=/proxy/network/integration/v1/sites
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
  UNIFI_HOST=${UNIFI_HOST#https://}
  UNIFI_HOST=${UNIFI_HOST%/}
  case $UNIFI_HOST in *:*) endpoint=$UNIFI_HOST ;; *) endpoint=$UNIFI_HOST:443 ;; esac
  if ! certificate=$(openssl s_client -connect "$endpoint" < /dev/null 2> /dev/null | openssl x509 2> /dev/null); then
    echo "No answer from the console. Check the address and that this Mac is in its network." >&2
    exit 1
  fi
  echo "SHA-256 fingerprint of the certificate: $(openssl x509 -noout -fingerprint -sha256 <<< "$certificate" | sed 's/.*=//')"
  read -rp "Is this your console? The API key is sent to it. [y/N] " answer
  [ "$answer" = y ] || exit 1
  # The certificate is self-signed, so the public key is pinned: the API key goes only to the console confirmed above.
  pin=$(openssl x509 -noout -pubkey <<< "$certificate" | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64)
  base="https://$UNIFI_HOST$local_base"
  options=(--insecure --pinnedpubkey "sha256//$pin")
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
  # The connector allows 100 requests per minute.
  delay=1
fi

site=$(get "$base?limit=200" "${options[@]}" |
  jq -r '(.data | map(select(.internalReference == "default")) + .)[0].id // empty')
get "$base/${site:?No site found.}/devices?limit=200" "${options[@]}" | jq -c '.data[] | {id, model, features}' > "$work/devices"
echo "Devices of the console:"
jq -r '"  \(.model): \(.features | join(", "))"' "$work/devices" | sort | uniq -c
# The same order as in UniFiPlugin.
gateway=$(jq -rs 'map(select(.features | index("gateway")))
  + map(select(.model | test("UDM|UDR|UDW|UCG|UXG|USG|EFG|Dream|Gateway|Express"))) | .[0].id // empty' "$work/devices")
jq -c --arg id "$gateway" 'select(.id == $id) | {model, features}' "$work/devices" > "$work/gateway"
statistics="$base/$site/devices/${gateway:?No gateway found.}/statistics/latest"

# One round, kept only if it is complete.
record() {
  get "$statistics" "${options[@]}" |
    jq -ce '{uplink: {rxRateBps: .uplink.rxRateBps, txRateBps: .uplink.txRateBps}}
      | if .uplink | all(type == "number") then . else error("no throughput") end' > "$work/round" &&
    cat "$work/round" >> "$work/statistics"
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
jq -n --arg base "$local_base" --slurpfile statistics "$work/statistics" --slurpfile device "$work/gateway" '
  "11111111-1111-1111-1111-111111111111" as $site | "22222222-2222-2222-2222-222222222222" as $gateway
  | (reduce $statistics[] as $entry ([]; if .[-1] == $entry then . else . + [$entry] end)) as $changes
  | {
      ($base): [{data: [{id: $site, internalReference: "default"}]}],
      "\($base)/\($site)/devices": [{data: [{id: $gateway} + $device[0]]}],
      "\($base)/\($site)/devices/\($gateway)/statistics/latest": $changes
    }' > "$work/recording"
mv "$work/recording" "$output"
echo "Saved $saved rounds to $output. Check it before you commit."
