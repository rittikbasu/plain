#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swiftc Sources/{Clipboard,Links}.swift Tests/LinkTests.swift Tests/main.swift -o .build/tests
.build/tests
swiftc Sources/Shortcut.swift Tests/Hotkey.swift -o .build/hotkey
.build/hotkey
if [[ "${1:-}" == --integration ]]; then
    swiftc Sources/{Clipboard,Links,Paste}.swift Tests/Integration/main.swift -o .build/integration
    .build/integration
fi
