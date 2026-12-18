#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="${1:-build/Replay.app}"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
cp Replay.icns "$app/Contents/Resources/"
cp -R en.lproj ru.lproj "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
swiftc -O -module-cache-path "$PWD/build/modules" -target arm64-apple-macos14.0 Engine.swift Games.swift main.swift -o "$app/Contents/MacOS/Replay"
codesign --force --sign - --entitlements sandbox.plist "$app"
codesign --verify --strict "$app"
