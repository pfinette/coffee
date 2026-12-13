#!/usr/bin/env bash

# Builds Dial.app and the dial command, installs the app to /Applications/Werkzeuge
# and the command to ~/.local/bin. --build-only stops after the bundle.

set -euo pipefail
cd "$(dirname "$0")"

echo "==> Building"
swift build -c release
BIN="$(swift build -c release --show-bin-path)"

# Assembled in a .noindex folder, so Spotlight and Alfred don't list a second copy.
APP="target/bundle.noindex/Dial.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/DialApp" "$APP/Contents/MacOS/Dial"

# Icon: 1024 px PNG -> .icns. assets/icon.svg is the source.
ICONSET="target/Dial.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z $size $size assets/icon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) assets/icon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Dial.icns"
rm -rf "$ICONSET"

VERSION=0.1
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Dial</string>
  <key>CFBundleDisplayName</key><string>Dial</string>
  <key>CFBundleIdentifier</key><string>com.finette.dial</string>
  <key>CFBundleExecutable</key><string>Dial</string>
  <key>CFBundleIconFile</key><string>Dial</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.lifestyle</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Ad-hoc signature. The app is not notarized.
codesign --force --deep --sign - "$APP"
echo "==> Assembled $APP"

[[ "${1:-}" == "--build-only" ]] && exit 0

pkill -x Dial || true
APPS_DIR="${APPS_DIR:-/Applications/Werkzeuge}"
mkdir -p "$APPS_DIR"
rm -rf "$APPS_DIR/Dial.app"
cp -R "$APP" "$APPS_DIR/"
echo "==> Installed $APPS_DIR/Dial.app"

mkdir -p "$HOME/.local/bin"
cp "$BIN/dial" "$HOME/.local/bin/dial"
echo "==> Installed ~/.local/bin/dial"
