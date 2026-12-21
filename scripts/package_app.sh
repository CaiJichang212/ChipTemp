#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

CONFIGURATION="debug"
SKIP_BUILD=0
CUSTOM_BINARY=""
OUTPUT_BUNDLE="$ROOT_DIR/dist/ChipTemp.app"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --configuration)
            CONFIGURATION="$2"
            shift 2
            ;;
        --skip-build)
            SKIP_BUILD=1
            shift
            ;;
        --binary)
            CUSTOM_BINARY="$2"
            shift 2
            ;;
        --output)
            OUTPUT_BUNDLE="$2"
            shift 2
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 64
            ;;
    esac
done

if [[ "$SKIP_BUILD" -eq 0 ]]; then
    if [[ -n "${MACWATCH_TEST_MOCK_BUILD_OUTPUT:-}" ]]; then
        printf '%s\n' "$MACWATCH_TEST_MOCK_BUILD_OUTPUT" >&2
    elif [[ "$CONFIGURATION" == "release" ]]; then
        swift build -c release >&2
    else
        swift build >&2
    fi
fi

if [[ -n "$CUSTOM_BINARY" ]]; then
    APP_BINARY="$CUSTOM_BINARY"
else
    APP_BINARY="$ROOT_DIR/.build/arm64-apple-macosx/$CONFIGURATION/MacWatchApp"
fi

if [[ ! -x "$APP_BINARY" ]]; then
    echo "Missing executable binary: $APP_BINARY" >&2
    exit 1
fi

RESOURCE_BUNDLE="$(dirname "$APP_BINARY")/MacWatch_MacWatchApp.bundle"
if [[ ! -d "$RESOURCE_BUNDLE" ]]; then
    echo "Missing resource bundle: $RESOURCE_BUNDLE" >&2
    exit 1
fi

CONTENTS_DIR="$OUTPUT_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
mkdir -p "$MACOS_DIR"
rm -rf "$OUTPUT_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$APP_BINARY" "$MACOS_DIR/MacWatchApp"
chmod +x "$MACOS_DIR/MacWatchApp"
cp -R "$RESOURCE_BUNDLE" "$RESOURCES_DIR/MacWatch_MacWatchApp.bundle"

APP_ICON="$ROOT_DIR/docs/brand/kit/macos/AppIcon.icns"
if [[ -f "$APP_ICON" ]]; then
    cp "$APP_ICON" "$RESOURCES_DIR/AppIcon.icns"
fi

mkdir -p "$RESOURCES_DIR/en.lproj" "$RESOURCES_DIR/zh-Hans.lproj"
cat > "$RESOURCES_DIR/en.lproj/InfoPlist.strings" <<'EN_PLIST_STRINGS'
"CFBundleDisplayName" = "ChipTemp";
"CFBundleName" = "ChipTemp";
EN_PLIST_STRINGS

cat > "$RESOURCES_DIR/zh-Hans.lproj/InfoPlist.strings" <<'ZH_PLIST_STRINGS'
"CFBundleDisplayName" = "芯温";
"CFBundleName" = "芯温";
ZH_PLIST_STRINGS

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>ChipTemp</string>
    <key>CFBundleExecutable</key>
    <string>MacWatchApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.chiptemp.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
    </array>
    <key>CFBundleName</key>
    <string>ChipTemp</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSHasLocalizedDisplayName</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSRequiresAquaSystemAppearance</key>
    <false/>
</dict>
</plist>
PLIST

echo "$OUTPUT_BUNDLE"
