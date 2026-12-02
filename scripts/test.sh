#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Uses a standalone checker so full Xcode/XCTest is not required for Mac checks.
swift run CameraChecks
