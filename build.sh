#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="${1:-build/Replay.app}"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
cp Replay.icns "$app/Contents/Resources/"
cp -R en.lproj ru.lproj "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
swiftc -O -module-cache-path "$PWD/build/modules" -target arm64-apple-macos14.0 Engine.swift GameAudio.swift Games.swift main.swift -o "$app/Contents/MacOS/Replay"
if [[ -f .local-signing-identity && "${REPLAY_ADHOC:-0}" != 1 ]]; then
    identity=$(cat .local-signing-identity)
    [[ "$identity" =~ ^[A-Fa-f0-9]{40}$ ]] || exit 1
    requirement="designated => identifier \"org.replaylocal.Replay\" and certificate leaf = H\"$identity\""
    codesign --force --sign "$identity" --timestamp=none -r="$requirement" --entitlements sandbox.plist "$app"
else
    codesign --force --sign - --entitlements sandbox.plist "$app"
fi
codesign --verify --strict "$app"
