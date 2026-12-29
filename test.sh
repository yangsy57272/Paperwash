#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
test_dir=$(mktemp -d "${TMPDIR:-/tmp}/paperwash-tests.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
clang -fobjc-arc -O2 -Wall -Wextra -Wno-unused-parameter -framework Cocoa -framework QuartzCore -framework Carbon -framework LocalAuthentication -framework ApplicationServices Tests/StudioTests.m Sources/WorkspaceData.m Sources/BrowserBridge.m Sources/FocusShield.m -o "$test_dir/studio-tests"
"$test_dir/studio-tests"
node Tests/browser.test.js
