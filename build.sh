#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
app=".build/Plain.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
swiftc -Osize -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/Plain"
swift Tools/Icon.swift
iconutil -c icns .build/Plain.iconset -o "$app/Contents/Resources/Plain.icns"
identity="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"Apple Development:/ && !found {print $2; found=1}')}"
codesign --force --timestamp=none --options runtime --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
