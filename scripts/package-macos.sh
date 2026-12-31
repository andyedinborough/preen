#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
bin=${1:-"$root/preen"}
out=${2:-"$root/dist"}

if [ ! -x "$bin" ]; then
  echo "missing Preen binary: $bin" >&2
  exit 1
fi

app="$out/Preen.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Preen"
chmod +x "$app/Contents/MacOS/Preen"
cp "$root/assets/Preen.icns" "$app/Contents/Resources/Preen.icns"

version=$(sed -n 's/^ *"\([0-9][^"]*\)"$/\1/p' "$root/src/app/version.blood" | head -n 1)
if [ -z "$version" ]; then
  echo "missing app version" >&2
  exit 1
fi

cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>Preen</string>
  <key>CFBundleDisplayName</key>
  <string>Preen</string>
  <key>CFBundleIdentifier</key>
  <string>dev.andyedinborough.preen</string>
  <key>CFBundleVersion</key>
  <string>$version</string>
  <key>CFBundleShortVersionString</key>
  <string>$version</string>
  <key>CFBundleExecutable</key>
  <string>Preen</string>
  <key>CFBundleIconFile</key>
  <string>Preen</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

# The Blood binary is linker-signed as a bare executable. Copying it into the
# bundle leaves that signature invalid, and macOS reports a quarantined
# download as damaged. Sign the finished bundle so the resources match.
codesign --force --sign - --identifier dev.andyedinborough.preen "$app"
codesign --verify --deep --strict "$app"

echo "$app"
