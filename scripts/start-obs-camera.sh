#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/setup-obs.py
mkdir -p .build
if ! pgrep -f '^iproxy .*28765:28765$' >/dev/null; then
  nohup ./scripts/usb-bridge.sh "$@" > .build/usb-bridge.log 2>&1 < /dev/null &
fi
./scripts/run-mac.sh
open -a OBS --args --collection 'iPad USB Camera' --profile 'iPad USB Camera' \
  --scene 'iPad Camera' --startvirtualcam --disable-missing-files-check
