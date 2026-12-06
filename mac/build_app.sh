#!/bin/bash
# Builds "ScreenLink Sender.app" (Apple silicon + Intel) and zips it to build/ScreenLink-Sender-Mac.zip.
set -euo pipefail
cd "$(dirname "$0")/.."
app="build/ScreenLink Sender.app"
rm -rf "$app" build/ScreenLink-Sender-Mac.zip
mkdir -p "$app/Contents/MacOS"
xcrun --sdk macosx clang -arch arm64 -arch x86_64 -fobjc-arc -fblocks -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=13.0 -IApp \
  mac/ScreenLinkSender.m -o "$app/Contents/MacOS/ScreenLinkSender" \
  -framework Foundation -framework AppKit -framework CoreGraphics -framework ApplicationServices \
  -framework ScreenCaptureKit -framework VideoToolbox -framework CoreMedia -framework CoreVideo -framework Network
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.screenlink.sender</string>
  <key>CFBundleName</key><string>ScreenLink Sender</string>
  <key>CFBundleDisplayName</key><string>ScreenLink Sender</string>
  <key>CFBundleExecutable</key><string>ScreenLinkSender</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.10.1</string>
  <key>CFBundleVersion</key><string>13</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSLocalNetworkUsageDescription</key><string>Lets your iPhone find this Mac and show its second screen.</string>
  <key>NSBonjourServices</key><array><string>_screenlinkdsp._tcp</string></array>
</dict></plist>
PLIST
codesign --force --deep --sign - "$app"
(cd build && ditto -c -k --keepParent "ScreenLink Sender.app" ScreenLink-Sender-Mac.zip)
echo "Built build/ScreenLink-Sender-Mac.zip"
