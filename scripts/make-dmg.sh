#!/bin/bash
# Packs build/HoldEdge.app into a disk image with a shortcut to Applications beside it, so
# installing is: open the image, drag HoldEdge onto Applications.
#
#   scripts/make-dmg.sh        writes build/HoldEdge.dmg
#
# The file name has no version in it on purpose. The website links to
# releases/latest/download/HoldEdge.dmg, which only works while every release uses the same name.

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/build/HoldEdge.app"
dmg="$root/build/HoldEdge.dmg"

codesign --verify --strict "$app"

staging="$(mktemp -d)"
trap 'rm -r "$staging"' EXIT
ditto "$app" "$staging/HoldEdge.app"
ln -s /Applications "$staging/Applications"

hdiutil create -volname "HoldEdge" -srcfolder "$staging" -format UDZO -ov -quiet "$dmg"

echo "Made $dmg"
