#!/bin/sh
# Builds Pizza.app (release) next to this script. Run: ./build-app.sh && open Pizza.app
set -e
cd "$(dirname "$0")"
swift build -c release
APP=Pizza.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Pizza "$APP/Contents/MacOS/Pizza"
[ -f Resources/Pizza.icns ] || swift scripts/make-icon.swift # the logo: a pizza whose slices are terminal tabs
cp Resources/Pizza.icns "$APP/Contents/Resources/Pizza.icns"
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Pizza</string>
  <key>CFBundleDisplayName</key><string>Pizza</string>
  <key>CFBundleIdentifier</key><string>local.pizza.terminal</string>
  <key>CFBundleExecutable</key><string>Pizza</string>
  <key>CFBundleIconFile</key><string>Pizza</string>
  <key>NSHumanReadableCopyright</key><string>A pizza is full of slices: every terminal tab is one.</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
codesign --force --sign - "$APP"
echo "built $(pwd)/$APP"
