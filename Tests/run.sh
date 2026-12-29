#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -module-cache-path "$PWD/build/modules" Engine.swift GameAudio.swift Games.swift Tests/Smoke.swift -o build/smoke
build/smoke
swiftc -module-cache-path "$PWD/build/modules" Games.swift Tests/GameTests.swift -o build/gameTests
build/gameTests
