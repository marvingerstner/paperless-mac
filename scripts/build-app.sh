#!/bin/bash
# Builds build/Paperless.app as a universal binary (Apple silicon + Intel).
#   --install   additionally copies the app to /Applications
#   --zip       additionally packs build/Paperless-<version>.zip for a GitHub release
set -euo pipefail
cd "$(dirname "$0")/.."

ARCHS=(--arch arm64 --arch x86_64)
swift build -c release "${ARCHS[@]}"
BIN="$(swift build -c release "${ARCHS[@]}" --show-bin-path)/Paperless"

APP="build/Paperless.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Paperless"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
codesign --force --sign - "$APP" >/dev/null
echo "Built: $APP"

for arg in "$@"; do
  case "$arg" in
    --install)
      rm -rf "/Applications/Paperless.app"
      cp -R "$APP" /Applications/
      echo "Installed: /Applications/Paperless.app"
      ;;
    --zip)
      VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
      ZIP="build/Paperless-$VERSION.zip"
      rm -f "$ZIP"
      ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
      echo "Packed: $ZIP"
      ;;
  esac
done
