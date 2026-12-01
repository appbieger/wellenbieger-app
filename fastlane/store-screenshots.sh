#!/bin/bash
# Captures the app and composes the App Store screenshots into fastlane/store.
#
# Needs a Retina Mac (2x display) and takes over the screen and the mouse for about three minutes.
# Run it with `fastlane/store-screenshots.sh`, look at the images, and commit them.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
TEST_RUNNER_STORE_SCREENSHOTS=1 xcodebuild test -quiet -project WellenBieger.xcodeproj -scheme WellenBieger \
  -destination platform=macOS -only-testing:WellenBiegerUITests/StoreScreenshotUITests \
  -resultBundlePath "$work/result.xcresult"
xcrun xcresulttool export attachments --path "$work/result.xcresult" --output-path "$work/raw" >/dev/null
mkdir "$work/captures"
jq -r '.[].attachments[] | [.exportedFileName, .suggestedHumanReadableName] | @tsv' "$work/raw/manifest.json" |
  while IFS=$'\t' read -r file name; do
    if [[ $name == store-* ]]; then cp "$work/raw/$file" "$work/captures/${name%%_*}.png"; fi
  done
swift fastlane/compose-store-screenshots.swift "$work/captures" fastlane/store
