#!/bin/sh
# Builds Kadr, puts it into /Applications and starts it.
set -eu

cd "$(dirname "$0")"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT

# macOS ties the screen recording permission to the signature. With a certificate the permission survives a rebuild,
# without one it has to be given again every time.
certificate=$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')

xcodebuild -quiet -project Kadr.xcodeproj -scheme Kadr -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$build" \
  CODE_SIGN_IDENTITY="${certificate:--}" build

# The whole command line has to match, or this would also stop the `Kadr mcp` of every open agent session.
app='/Kadr\.app/Contents/MacOS/Kadr$'
pkill -f "$app" || true
while pgrep -f "$app" >/dev/null; do sleep 0.2; done

rm -rf /Applications/Kadr.app
ditto "$build/Build/Products/Release/Kadr.app" /Applications/Kadr.app
# For a moment after the old copy has quit, macOS refuses to open the new one.
open /Applications/Kadr.app 2>/dev/null || { sleep 1; open /Applications/Kadr.app; }
echo "Kadr is running from /Applications"
