#!/bin/bash
set -euo pipefail
if ! command -v iproxy >/dev/null 2>&1; then
  echo 'Missing iproxy. Install with: brew install libusbmuxd' >&2
  exit 1
fi
args=(-l -s 127.0.0.1)
if [[ $# -gt 0 ]]; then args+=(-u "$1"); fi
echo 'USB bridge listening on 127.0.0.1:28765. Leave this running; Ctrl-C stops it.'
echo 'Unlock your iPad, trust this Mac if prompted, then start the iPad camera app.'
exec iproxy "${args[@]}" 28765:28765
