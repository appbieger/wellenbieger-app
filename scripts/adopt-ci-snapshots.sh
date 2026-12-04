#!/bin/bash
# Replaces the snapshot reference images that failed in a CI run with the images the CI runner took (STANDARDS.md:
# record reference images on the CI runner's macOS version). Look at the changed images before you commit them.
#
# Usage: scripts/adopt-ci-snapshots.sh [run ID]   (default: the latest failed run of the tests workflow)
set -euo pipefail
cd "$(dirname "$0")/.."
run=${1:-$(gh run list --workflow tests.yml --status failure --limit 1 --json databaseId --jq '.[0].databaseId')}
[ -n "$run" ] || { echo "No failed run found." >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
echo "Downloading the test results of run $run …"
gh run download "$run" -n TestResults -D "$work/result.xcresult"
xcrun xcresulttool export attachments --path "$work/result.xcresult" --output-path "$work/attachments" > /dev/null
# swift-snapshot-testing attaches the reference and the failure of each image under one ID. The reference identifies
# the file in the repository by its content, the failure is what the runner took.
python3 -I - "$work/attachments" WellenBiegerSnapshotTests/__Snapshots__ << 'EOF'
import glob, hashlib, json, os, re, shutil, sys

attachments, snapshots = sys.argv[1:]
digest = lambda path: hashlib.sha256(open(path, 'rb').read()).hexdigest()
files = {digest(path): path for path in glob.glob(f'{snapshots}/**/*.png', recursive=True)}
adopted = 0
for test in json.load(open(f'{attachments}/manifest.json')):
    images = {'reference': {}, 'failure': {}}
    for attachment in test['attachments']:
        match = re.match(r'(reference|failure)_\d+_(.+)\.png', attachment['suggestedHumanReadableName'])
        if match:
            images[match[1]][match[2]] = f"{attachments}/{attachment['exportedFileName']}"
    for key, reference in images['reference'].items():
        target = files.get(digest(reference))
        if target and key in images['failure']:
            shutil.copy(images['failure'][key], target)
            print('adopted', os.path.relpath(target, snapshots))
            adopted += 1
print(f'{adopted} images adopted.')
EOF
