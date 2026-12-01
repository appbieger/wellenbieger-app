#!/bin/bash
# Records responses of your own FRITZ!Box for the simulator (ADR 0012).
#
# Reads only, without a sign-in. Keeps only the fields the plugin reads: no addresses, names, or MAC addresses. Skips
# values the box repeats. Check the file before you commit. The counters hold how much the line transferred so far, so
# they are replaced by values that start at a fixed number.
#
# Usage: FRITZBOX_HOST=fritz.box scripts/record-fritzbox-fixtures.sh [seconds]
# Asks for the address unless FRITZBOX_HOST is set. Asks you to confirm the box's certificate and pins it.
set -euo pipefail
cd "$(dirname "$0")/.."
seconds=${1:-90}
output=WellenBieger/Plugins/FritzBox/fritzbox-recording.json
[ -n "${FRITZBOX_HOST:-}" ] || read -rp "Address of the FRITZ!Box: " FRITZBOX_HOST
case $FRITZBOX_HOST in *:*) endpoint=$FRITZBOX_HOST ;; *) endpoint=$FRITZBOX_HOST:49443 ;; esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if ! certificate=$(openssl s_client -connect "$endpoint" < /dev/null 2> /dev/null | openssl x509 2> /dev/null); then
  echo "No answer from the FRITZ!Box. Check the address and that this Mac is in its network." >&2
  exit 1
fi
echo "SHA-256 fingerprint of the certificate: $(openssl x509 -noout -fingerprint -sha256 <<< "$certificate" | sed 's/.*=//')"
read -rp "Is this your FRITZ!Box? [y/N] " answer
[ "$answer" = y ] || exit 1
pin=$(openssl x509 -noout -pubkey <<< "$certificate" | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64)
path=/igdupnp/control/WANCommonIFC1
type=urn:schemas-upnp-org:service:WANCommonInterfaceConfig:1

call() {
  curl --silent --show-error --fail --max-time 5 --insecure --pinnedpubkey "sha256//$pin" \
    --header 'Content-Type: text/xml; charset="utf-8"' --header "SOAPAction: $type#$1" --data-binary \
    "<?xml version=\"1.0\"?><s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body><u:$1 xmlns:u=\"$type\"></u:$1></s:Body></s:Envelope>" \
    "https://$endpoint$path"
}
field() { sed -n "s:.*<$1>\([0-9][0-9]*\)</$1>.*:\1:p" "$work/answer" | head -1; }

call GetCommonLinkProperties > "$work/answer"
down=$(field NewLayer1DownstreamMaxBitRate)
up=$(field NewLayer1UpstreamMaxBitRate)
end=$((SECONDS + seconds))
: > "$work/counters"
failures=0
while [ "$SECONDS" -lt "$end" ]; do
  if call GetAddonInfos > "$work/answer"; then
    failures=0
    line="$(field NewX_AVM_DE_TotalBytesReceived64) $(field NewX_AVM_DE_TotalBytesSent64)"
    [ "$line" = "$(tail -1 "$work/counters")" ] || echo "$line" >> "$work/counters"
  else
    failures=$((failures + 1))
    [ "$failures" -lt 3 ] || { echo "Three requests in a row failed, stopping." >&2; break; }
  fi
  sleep 0.25
done
[ "$(wc -l < "$work/counters")" -gt 1 ] || { echo "Nothing recorded." >&2; exit 1; }

# One response per value the box reported, all relative to the first one.
jq -R -s --arg path "$path" --arg down "$down" --arg up "$up" '
  def body(action; fields): "<s:Envelope><s:Body><u:\(action)Response>\(fields)</u:\(action)Response></s:Body></s:Envelope>";
  [split("\n")[] | select(length > 0) | split(" ") | map(tonumber)] as $rows
  | $rows[0] as $first
  | {
      "\($path)#GetCommonLinkProperties": [body("GetCommonLinkProperties";
        "<NewLayer1DownstreamMaxBitRate>\($down)</NewLayer1DownstreamMaxBitRate><NewLayer1UpstreamMaxBitRate>\($up)</NewLayer1UpstreamMaxBitRate>")],
      "\($path)#GetAddonInfos": [$rows[] | body("GetAddonInfos";
        "<NewX_AVM_DE_TotalBytesReceived64>\(1000000000 + .[0] - $first[0])</NewX_AVM_DE_TotalBytesReceived64><NewX_AVM_DE_TotalBytesSent64>\(1000000000 + .[1] - $first[1])</NewX_AVM_DE_TotalBytesSent64>")]
    }' "$work/counters" > "$work/recording"
mv "$work/recording" "$output"
echo "Saved $(wc -l < "$work/counters" | tr -d ' ') values to $output. Check it before you commit."
