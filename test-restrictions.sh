#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${1:-$PWD/build/Paperwash.app}"
app="$(cd "$(dirname "$app")" && pwd)/$(basename "$app")"
if [[ ! -x "$app/Contents/MacOS/Paperwash" ]]; then
  printf 'Build Paperwash first.\n' >&2
  exit 1
fi
probe_dir=$(mktemp -d "${TMPDIR:-/tmp}/paperwash-probe.XXXXXX")
trap 'rm -rf "$probe_dir"' EXIT
probe="$probe_dir/PaperwashBlockProbe.app"
mkdir -p "$probe/Contents/MacOS"
cp Tests/RestrictionProbeInfo.plist "$probe/Contents/Info.plist"
clang -fobjc-arc -framework Cocoa Tests/RestrictionProbe.m -o "$probe/Contents/MacOS/Probe"
codesign --force --sign - "$probe"
"$app/Contents/MacOS/Paperwash" --shield-self-test
"$app/Contents/MacOS/Paperwash" --restriction-self-test "$probe"
