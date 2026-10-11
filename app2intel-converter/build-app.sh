#!/usr/bin/env bash
#
# build-app.sh -- Compiles app2intel-converter and packages it as a native macOS .app bundle.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "==> Building app2intel-converter release binary (x86_64)..."
swift build -c release --product app2intel-converter

BIN_PATH="$SCRIPT_DIR/.build/release/app2intel-converter"
APP_NAME="app2intel-converter.app"
OUT_APP="$SCRIPT_DIR/$APP_NAME"

echo "==> Creating macOS Application Bundle: $APP_NAME..."
rm -rf "$OUT_APP"
mkdir -p "$OUT_APP/Contents/MacOS"
mkdir -p "$OUT_APP/Contents/Resources"

cp "$BIN_PATH" "$OUT_APP/Contents/MacOS/app2intel-converter"
chmod +x "$OUT_APP/Contents/MacOS/app2intel-converter"

echo "APPL????" > "$OUT_APP/Contents/PkgInfo"

cat << 'EOF' > "$OUT_APP/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>app2intel-converter</string>
    <key>CFBundleIdentifier</key>
    <string>com.ruvnet.app2intel-converter</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>app2intel-converter</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "==> Signing app bundle ad-hoc..."
codesign --force --deep --sign - "$OUT_APP"

echo "==> Verifying signature & architecture..."
codesign -v "$OUT_APP"
file "$OUT_APP/Contents/MacOS/app2intel-converter"

ZIP_NAME="app2intel-converter-macos-x86_64.zip"
echo "==> Packaging into $ZIP_NAME..."
ditto -c -k --sequesterRsrc "$OUT_APP" "$SCRIPT_DIR/$ZIP_NAME"

echo "==> Build complete: $OUT_APP and $ZIP_NAME"
