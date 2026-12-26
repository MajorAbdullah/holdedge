#!/bin/bash
# Builds HoldEdge.app from the Swift package, without needing Xcode.
#
#   scripts/build-app.sh            release build into build/HoldEdge.app
#   scripts/build-app.sh debug      debug build
#
# HOLDEDGE_SIGN_IDENTITY signs with that identity instead of ad hoc.
# SCRATCH builds in that directory instead of .build.

set -euo pipefail

configuration="${1:-release}"
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/build/HoldEdge.app"

flags=(--configuration "$configuration")
# Release builds run on both Apple Silicon and Intel Macs; debug builds only on this one.
if [[ "$configuration" == "release" ]]; then
    flags+=(--arch arm64 --arch x86_64)
fi
if [[ -n "${SCRATCH:-}" ]]; then
    flags+=(--scratch-path "$SCRATCH")
fi

cd "$root"
swift build "${flags[@]}" --product HoldEdge
binary="$(swift build "${flags[@]}" --show-bin-path)/HoldEdge"

# The icon is generated from code; rebuild it only when the drawing changes.
icon="$root/build/AppIcon.icns"
if [[ ! -f "$icon" || "$root/scripts/make-icon.swift" -nt "$icon" ]]; then
    iconset="$root/build/AppIcon.iconset"
    rm -rf "$iconset"
    mkdir -p "$root/build"
    swift "$root/scripts/make-icon.swift" "$iconset"
    iconutil --convert icns "$iconset" --output "$icon"
fi

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/HoldEdge"
cp "$root/Resources/Info.plist" "$app/Contents/Info.plist"
cp "$icon" "$app/Contents/Resources/AppIcon.icns"

# macOS ties Accessibility access to the signature. An ad-hoc one changes with every build, so
# a real identity is worth setting for anyone who rebuilds often.
codesign --force --sign "${HOLDEDGE_SIGN_IDENTITY:--}" --identifier com.personal.holdedge "$app"

echo "Built $app"
