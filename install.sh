#!/usr/bin/env bash

# Builds Coffee.app and the coffee command, installs the app to /Applications/Werkzeuge
# and the command to ~/.local/bin. --build-only stops after the bundle.

set -euo pipefail
cd "$(dirname "$0")"

echo "==> Building"
swift build -c release
BIN="$(swift build -c release --show-bin-path)"

# Assembled in a .noindex folder, so Spotlight and Alfred don't list a second copy.
APP="target/bundle.noindex/Coffee.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/CoffeeApp" "$APP/Contents/MacOS/Coffee"

# Icon: 1024 px PNG -> .icns. assets/icon.svg is the source.
ICONSET="target/Coffee.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z $size $size assets/icon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) assets/icon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Coffee.icns"
rm -rf "$ICONSET"

VERSION=2026.12.24.1
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Coffee</string>
  <key>CFBundleDisplayName</key><string>Coffee</string>
  <key>CFBundleIdentifier</key><string>com.finette.coffee</string>
  <key>CFBundleExecutable</key><string>Coffee</string>
  <key>CFBundleIconFile</key><string>Coffee</string>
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

pkill -x Coffee || true
APPS_DIR="${APPS_DIR:-/Applications/Werkzeuge}"
mkdir -p "$APPS_DIR"
rm -rf "$APPS_DIR/Coffee.app"
cp -R "$APP" "$APPS_DIR/"
echo "==> Installed $APPS_DIR/Coffee.app"

mkdir -p "$HOME/.local/bin"
cp "$BIN/coffee" "$HOME/.local/bin/coffee"
echo "==> Installed ~/.local/bin/coffee"
