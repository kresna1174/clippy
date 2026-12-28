#!/bin/bash
set -e

PROJ="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Clippy"
APP_DEST="/Applications/${APP_NAME}.app"
PLIST_LABEL="com.clippy.app"
LAUNCH_AGENT="$HOME/Library/LaunchAgents/${PLIST_LABEL}.plist"

echo "Building release..."
cd "$PROJ"
swift build -c release

BINARY=".build/release/${APP_NAME}"

# Remove the legacy login mechanism when upgrading.
launchctl bootout "gui/$(id -u)/${PLIST_LABEL}" 2>/dev/null || true
launchctl unload "$LAUNCH_AGENT" 2>/dev/null || true
rm -f "$LAUNCH_AGENT"

pkill -x "$APP_NAME" 2>/dev/null || true

echo "Creating .app bundle..."
rm -rf "$APP_DEST"
mkdir -p "$APP_DEST/Contents/MacOS"
mkdir -p "$APP_DEST/Contents/Resources"

cp "$BINARY" "$APP_DEST/Contents/MacOS/${APP_NAME}"
cp "Sources/App/Info.plist" "$APP_DEST/Contents/Info.plist"
cp "Sources/App/AppIcon.icns" "$APP_DEST/Contents/Resources/AppIcon.icns"

open "$APP_DEST"

echo "Installed Clippy in /Applications."
echo "Enable Launch at login in Clippy Settings if desired."
echo "To uninstall: bash uninstall.sh"
