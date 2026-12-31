#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${1:-$PWD/build/Paperwash.app}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
clang -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -fobjc-arc -O2 -Wall -Wextra -Wno-unused-parameter -framework Cocoa -framework QuartzCore -framework Carbon -framework LocalAuthentication -framework ApplicationServices -framework IOKit -framework PDFKit -framework WebKit -framework Security -framework UserNotifications Sources/main.m Sources/WorkspaceData.m Sources/BrowserBridge.m Sources/FocusShield.m Sources/DisplayExtras.m Sources/DeskTools.m Sources/RuleProtection.m -o "$app/Contents/MacOS/Paperwash"
clang -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -fobjc-arc -O2 -Wall -framework Cocoa Sources/BrowserHost.m -o "$app/Contents/MacOS/PaperwashBrowserHost"
mkdir -p "$app/Contents/Resources/BrowserExtension"
cp BrowserExtension/* "$app/Contents/Resources/BrowserExtension/"
codesign --force --sign - "$app/Contents/MacOS/PaperwashBrowserHost"
codesign --force --sign - "$app"
printf 'Built %s\n' "$app"
