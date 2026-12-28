#!/bin/bash
# Builds Selene.app with nothing but the Xcode command line tools.
#   ./build.sh [folder]   where to put the app (default: this folder)
set -euo pipefail
DEST="${1:-$(dirname "$0")}"; mkdir -p "$DEST"; DEST="$(cd "$DEST" && pwd)"
cd "$(dirname "$0")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
APP="$T/Selene.app"   # assembled aside, so a failed build never breaks the installed app
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -swift-version 5 -Ounchecked -wmo -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$APP/Contents/MacOS/Selene"
strip -x "$APP/Contents/MacOS/Selene"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Selene</string>
<key>CFBundleIdentifier</key><string>local.selene.wallpaper</string>
<key>CFBundleExecutable</key><string>Selene</string>
<key>CFBundleIconFile</key><string>Selene</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
mkdir "$T/Selene.iconset"
"$APP/Contents/MacOS/Selene" --icon "$T/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$T/icon.png" --out "$T/Selene.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$T/icon.png" --out "$T/Selene.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$T/Selene.iconset" -o "$APP/Contents/Resources/Selene.icns"
codesign --force --sign - "$APP" 2>/dev/null
rm -rf "$DEST/Selene.app"; mv "$APP" "$DEST/Selene.app"
echo "Built $DEST/Selene.app"
