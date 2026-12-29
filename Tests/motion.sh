#!/bin/bash
# Run on a Mac with Metal. Draw the actual ride at fixed moments into a texture.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -swift-version 5 -O -parse-as-library -module-cache-path .build/modules \
    Tidefall/{Voyage,Channels,Expedition,Ghost,Peril,Legends,Climate,RiderMotion,Spectacle,OceanRenderer,Seascape}.swift Tests/MotionChecks.swift -o .build/motion
.build/motion
