#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/frames
swiftc -swift-version 5 -parse-as-library -module-cache-path .build/modules \
    Tidefall/{Voyage,Instrument,Keyboard,Session,Interface,Seascape}.swift Tests/Capture.swift -o .build/capture
.build/capture .build/frames
