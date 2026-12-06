#!/bin/bash
# Double-click in Finder, or run: bash mac/run_sender.command [--text small|medium|large] [--bitrate 12] [--fps 60]
# Builds (first time or after changes) and starts the ScreenLink second-screen sender. Ctrl-C to stop.
set -euo pipefail
cd "$(dirname "$0")/.."
bin=build/screenlink-sender
if [[ ! -x "$bin" || mac/ScreenLinkSender.m -nt "$bin" || App/SLDisplayProtocol.h -nt "$bin" ]]; then
  bash mac/build_sender.sh "$bin"
fi
exec "$bin" "$@"
