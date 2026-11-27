#!/bin/bash
# Builds SmokeScreen.app from src/ and assets/.
#   ./build.sh                 -> installs to ~/Applications/SmokeScreen.app
#   ./build.sh --icon          -> also re-renders the icon from assets/make-icon.swift
#   APP_DIR=dist ./build.sh    -> builds into another folder instead
set -euo pipefail
cd "$(dirname "$0")"

APP_DIR="${APP_DIR:-$HOME/Applications}"
APP="$APP_DIR/SmokeScreen.app"

if [ "${1:-}" = "--icon" ]; then
  echo "Rendering icon…"
  swift assets/make-icon.swift assets/icon.png
  rm -rf build/SmokeScreen.iconset; mkdir -p build/SmokeScreen.iconset
  for s in 16 32 128 256 512; do
    sips -z $s $s assets/icon.png --out build/SmokeScreen.iconset/icon_${s}x${s}.png >/dev/null
    sips -z $((s*2)) $((s*2)) assets/icon.png --out build/SmokeScreen.iconset/icon_${s}x${s}@2x.png >/dev/null
  done
  iconutil -c icns build/SmokeScreen.iconset -o assets/SmokeScreen.icns
fi

echo "Building $APP…"
mkdir -p "$APP_DIR"
rm -rf "$APP"
osacompile -o "$APP" src/SmokeScreen.applescript
cp src/smokescreen.sh "$APP/Contents/Resources/smokescreen.sh"
chmod +x "$APP/Contents/Resources/smokescreen.sh"
cp assets/SmokeScreen.icns "$APP/Contents/Resources/applet.icns"
rm -f "$APP/Contents/Resources/Assets.car"

PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.smokescreen" "$PLIST" 2>/dev/null \
  || /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string local.smokescreen" "$PLIST"
/usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSLocalNetworkUsageDescription string 'SmokeScreen connects to your Android phone over Wi-Fi.'" "$PLIST"

codesign --force --deep -s - "$APP" >/dev/null 2>&1
touch "$APP"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
echo "Done: $APP"
