#!/bin/bash
# Builds the Mac sender. Needs only Xcode or the Command Line Tools (xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-build/screenlink-sender}"
mkdir -p "$(dirname "$out")"
xcrun --sdk macosx clang -fobjc-arc -fblocks -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=13.0 -IApp \
  mac/ScreenLinkSender.m -o "$out" \
  -framework Foundation -framework AppKit -framework CoreGraphics -framework ApplicationServices \
  -framework ScreenCaptureKit -framework VideoToolbox -framework CoreMedia -framework CoreVideo -framework Network
echo "Built $out"
