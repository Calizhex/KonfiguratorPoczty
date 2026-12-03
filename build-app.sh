#!/bin/bash
# Buduje "Konfigurator Poczty.app" (i opcjonalnie DMG) do folderu ./build
#
# Użycie:
#   ./build-app.sh              – aplikacja dla architektury tego Maca
#   ./build-app.sh --universal  – aplikacja Universal (Apple Silicon + Intel)
#   ./build-app.sh --dmg        – dodatkowo tworzy build/KonfiguratorPoczty.dmg
#   VERSION=1.2.0 ./build-app.sh --universal --dmg
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Konfigurator Poczty"
EXECUTABLE="KonfiguratorPoczty"
BUNDLE_ID="pl.local.konfiguratorpoczty"
VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

UNIVERSAL=0
MAKE_DMG=0
for arg in "$@"; do
    case "$arg" in
        --universal) UNIVERSAL=1 ;;
        --dmg) MAKE_DMG=1 ;;
        *) echo "Nieznana opcja: $arg"; exit 1 ;;
    esac
done

SWIFT_FLAGS=(-c release)
if [ "$UNIVERSAL" = "1" ]; then
    SWIFT_FLAGS+=(--arch arm64 --arch x86_64)
fi

echo "→ Kompilacja (release)…"
swift build "${SWIFT_FLAGS[@]}"
BIN_DIR="$(swift build "${SWIFT_FLAGS[@]}" --show-bin-path)"

APP="build/${APP_NAME}.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$EXECUTABLE" "$APP/Contents/MacOS/$EXECUTABLE"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>     <string>pl</string>
    <key>CFBundleExecutable</key>            <string>${EXECUTABLE}</string>
    <key>CFBundleIdentifier</key>            <string>${BUNDLE_ID}</string>
    <key>CFBundleName</key>                  <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>           <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>           <string>APPL</string>
    <key>CFBundleShortVersionString</key>    <string>${VERSION}</string>
    <key>CFBundleVersion</key>               <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>        <string>14.0</string>
    <key>LSApplicationCategoryType</key>     <string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key>       <true/>
</dict>
</plist>
PLIST

echo "→ Podpis ad-hoc…"
codesign --force --deep --sign - "$APP"
echo "✓ Aplikacja: $APP"

if [ "$MAKE_DMG" = "1" ]; then
    echo "→ Tworzenie DMG…"
    STAGING="build/dmg-staging"
    DMG="build/KonfiguratorPoczty.dmg"
    rm -rf "$STAGING" "$DMG"
    mkdir -p "$STAGING"
    cp -R "$APP" "$STAGING/"
    ln -s /Applications "$STAGING/Applications"
    hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING" -ov -format UDZO "$DMG"
    rm -rf "$STAGING"
    echo "✓ DMG: $DMG"
fi
