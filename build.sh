#!/bin/sh
# Build the .plasmoid file to upload to the KDE Store or send to others.
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/.*"Version": "\([^"]*\)".*/\1/p' package/metadata.json)
mkdir -p dist
out="dist/analog-world-clock-$version.plasmoid"
rm -f "$out"
(cd package && zip -qr "../$out" .)
echo "$out"
