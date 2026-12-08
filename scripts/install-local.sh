#!/bin/bash
# Build this checkout and install it as a normal macOS application.
set -euo pipefail

install_app=true
case "${1:-}" in
  "") ;;
  --build-only) install_app=false ;;
  *) printf 'Usage: %s [--build-only]\n' "$0" >&2; exit 2 ;;
esac
if [ "$#" -gt 1 ]; then
  printf 'Usage: %s [--build-only]\n' "$0" >&2
  exit 2
fi
if [ "$(uname -s)" != Darwin ]; then
  printf 'This application requires macOS and Swift 6 or later.\n' >&2
  exit 1
fi

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
package_dir="$repo_root/native/VibeKit"
app_name='Open VibeKey.app'
output_app="$repo_root/dist/$app_name"
install_path="/Applications/$app_name"
app_running() { /usr/bin/pgrep -f '(^|/)VibeKitApp([[:space:]]|$)' >/dev/null; }
if "$install_app"; then
  if app_running; then
    printf 'Quit Open VibeKey from its menu bar icon, then run this command again.\n' >&2
    exit 1
  fi
  if [ ! -w /Applications ]; then
    printf 'Installation requires write access to /Applications. Use an administrator account.\n' >&2
    exit 1
  fi
fi

app_version="$(git -C "$repo_root" describe --tags --abbrev=0 2>/dev/null || printf '0.1.6')"
app_version="${app_version#v}"
if [[ ! "$app_version" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then app_version=0.1.6; fi
build_number="$(git -C "$repo_root" rev-list --count HEAD)"

# Isolate this build from Xcode's explicit-module cache. This also avoids the
# SDK dependency-scanning failure observed with the Swift 6.4 build engine.
swift_build=(swift build --package-path "$package_dir" --build-system native
  --scratch-path "$package_dir/.build/local-install" -c release)
"${swift_build[@]}" --product VibeKitApp
product_dir="$("${swift_build[@]}" --show-bin-path)"
mkdir -p "$repo_root/dist"
stage="$(mktemp -d "$repo_root/dist/.package.XXXXXX")"
install_stage=''
backup_app=''
cleanup() {
  if [ -n "$backup_app" ] && [ ! -e "$install_path" ] && [ ! -L "$install_path" ]; then
    mv "$backup_app" "$install_path"
  fi
  if [ -n "$install_stage" ]; then rm -rf "$install_stage"; fi
  rm -rf "$stage"
}
trap cleanup EXIT
staged_app="$stage/$app_name"
resources="$staged_app/Contents/Resources"
mkdir -p "$staged_app/Contents/MacOS" "$resources"
cp "$product_dir/VibeKitApp" "$staged_app/Contents/MacOS/VibeKitApp"
for bundle_name in VibeKit_VibeKitCore.bundle VibeKit_VibeKitApp.bundle; do
  /usr/bin/ditto "$product_dir/$bundle_name" "$resources/$bundle_name"
done
# SwiftPM versions use both flat and Contents/Resources bundle layouts.
cp "$package_dir/Sources/VibeKitApp/Resources/device.png" \
  "$resources/VibeKit_VibeKitApp.bundle/device.png"
/usr/bin/ditto "$repo_root/scripts/app-localizations" "$resources"

iconset="$stage/AppIcon.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
  /usr/bin/sips -z "$size" "$size" "$repo_root/assets/AppIcon.png" \
    --out "$iconset/icon_${size}x${size}.png" >/dev/null
  retina_size=$((size * 2))
  /usr/bin/sips -z "$retina_size" "$retina_size" "$repo_root/assets/AppIcon.png" \
    --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$iconset" -o "$resources/AppIcon.icns"

cat > "$staged_app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.openvibekey.app</string>
  <key>CFBundleExecutable</key><string>VibeKitApp</string>
  <key>CFBundleName</key><string>Open VibeKey</string>
  <key>CFBundleDisplayName</key><string>Open VibeKey</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleShortVersionString</key><string>$app_version</string>
  <key>CFBundleVersion</key><string>$build_number</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSMicrophoneUsageDescription</key><string>Microphone access is used to display live input levels for your VibeKey microphone.</string>
</dict></plist>
PLIST
/usr/bin/plutil -lint "$staged_app/Contents/Info.plist"
/usr/bin/codesign --force --sign "${CODE_SIGN_IDENTITY:--}" --timestamp=none \
  --entitlements "$repo_root/scripts/OpenVibeKey.entitlements" "$staged_app"
/usr/bin/codesign --verify --deep --strict "$staged_app"
if [ -e "$output_app" ] || [ -L "$output_app" ]; then mv "$output_app" "$stage/previous-build.app"; fi
mv "$staged_app" "$output_app"
printf 'Built: %s\n' "$output_app"

if "$install_app"; then
  if app_running; then
    printf 'Quit Open VibeKey from its menu bar icon, then run this command again.\n' >&2
    exit 1
  fi
  install_stage="$(mktemp -d /Applications/.openvibekey.XXXXXX)"
  /usr/bin/ditto "$output_app" "$install_stage/$app_name"
  /usr/bin/codesign --verify --deep --strict "$install_stage/$app_name"
  if [ -e "$install_path" ] || [ -L "$install_path" ]; then
    mkdir -p "$repo_root/dist/backups"
    backup_dir="$(mktemp -d "$repo_root/dist/backups/previous.XXXXXX")"
    backup_app="$backup_dir/$app_name"
    mv "$install_path" "$backup_app"
    printf 'Previous app saved: %s\n' "$backup_app"
  fi
  mv "$install_stage/$app_name" "$install_path"
  printf 'Installed: %s\n' "$install_path"
  /usr/bin/open "$install_path"
fi
