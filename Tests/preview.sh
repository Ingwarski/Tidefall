#!/bin/bash
# Build a temporary native preview from the same Swift files as the iOS app.
set -euo pipefail
cd "$(dirname "$0")/.."
app="Tidefall Preview.app"
mkdir -p .build
stage=$(mktemp -d .build/preview.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
contents="$stage/$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
swiftc -module-cache-path .build/modules -parse-as-library -swift-version 5 -Osize \
    Tidefall/*.swift -o "$contents/MacOS/Tidefall"
for source in Tidefall/Resources/Art/* Tidefall/Water.metal; do
    cp -c "$source" "$contents/Resources/" || cp "$source" "$contents/Resources/"
done
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.ingwarski.tidefall.preview</string>
<key>CFBundleName</key><string>Tidefall Preview</string>
<key>CFBundleExecutable</key><string>Tidefall</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$contents/Info.plist"
codesign --force --sign - "$stage/$app"
codesign --verify --strict "$stage/$app"
if [[ -e "$app" ]]; then
    echo "Move the existing preview aside before rebuilding." >&2
    exit 1
fi
mv "$stage/$app" .
echo "Ready to open $app"
