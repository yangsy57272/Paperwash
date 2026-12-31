#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
test_dir=$(mktemp -d "${TMPDIR:-/tmp}/paperwash-tests.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
clang -fobjc-arc -O2 -Wall -Wextra -Wno-unused-parameter -framework Cocoa -framework QuartzCore -framework Carbon -framework LocalAuthentication -framework ApplicationServices -framework IOKit -framework PDFKit -framework WebKit -framework Security -framework UserNotifications Tests/StudioTests.m Sources/WorkspaceData.m Sources/BrowserBridge.m Sources/FocusShield.m Sources/DisplayExtras.m Sources/DeskTools.m Sources/RuleProtection.m Sources/PaperTheme.m -o "$test_dir/studio-tests"
"$test_dir/studio-tests"
node Tests/browser.test.js
