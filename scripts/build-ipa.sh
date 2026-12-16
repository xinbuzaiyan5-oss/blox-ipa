#!/usr/bin/env bash
#
# Build Blox on macOS. Two modes:
#
#   ./scripts/build-ipa.sh                 Signed archive + IPA export (needs a team)
#   ./scripts/build-ipa.sh --unsigned      Unsigned .app packed into an IPA for sideloading
#
# Options:
#   --team <TEAMID>   Override DEVELOPMENT_TEAM (or set DEVELOPMENT_TEAM in the env)
#   --method <name>   Export method: development (default), ad-hoc, app-store-connect
#   --clean           Remove build/ before starting
#   --help            Show this help
#
set -euo pipefail

cd "$(dirname "$0")/.."

PROJECT="Blox.xcodeproj"
SCHEME="Blox"
CONFIGURATION="Release"
BUILD_DIR="build"
ARCHIVE_PATH="$BUILD_DIR/Blox.xcarchive"
EXPORT_DIR="$BUILD_DIR/export"
EXPORT_OPTIONS="Config/ExportOptions.plist"

TEAM="${DEVELOPMENT_TEAM:-}"
METHOD="development"
UNSIGNED=0
CLEAN=0

usage() {
  cat <<'EOF'
Build Blox on macOS.

  ./scripts/build-ipa.sh                 Signed archive + IPA export
  ./scripts/build-ipa.sh --unsigned      Unsigned IPA for sideloading

Options:
  --team <TEAMID>   Set DEVELOPMENT_TEAM (or export DEVELOPMENT_TEAM)
  --method <name>   Export method: development (default), ad-hoc, app-store-connect
  --clean           Remove build/ before starting
  --help            Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --unsigned) UNSIGNED=1; shift ;;
    --team) TEAM="${2:?--team needs a value}"; shift 2 ;;
    --method) METHOD="${2:?--method needs a value}"; shift 2 ;;
    --clean) CLEAN=1; shift ;;
    --help|-h) usage ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild not found. Run this script on macOS with Xcode installed." >&2
  exit 1
fi

if [[ ! -d "$PROJECT" ]]; then
  echo "Missing $PROJECT. Run 'python3 scripts/generate-xcodeproj.py' first." >&2
  exit 1
fi

if [[ ! -f "Blox/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" ]]; then
  echo "App icon missing. Run 'python3 scripts/generate-assets.py' (needs Pillow)." >&2
  exit 1
fi

if [[ "$CLEAN" -eq 1 ]]; then
  echo "==> Cleaning $BUILD_DIR"
  rm -rf "$BUILD_DIR"
fi
mkdir -p "$BUILD_DIR"

echo "==> Xcode: $(xcodebuild -version | head -n 1)"

if [[ "$UNSIGNED" -eq 1 ]]; then
  echo "==> Building unsigned Release app"
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -sdk iphoneos \
    -derivedDataPath "$BUILD_DIR/DerivedData" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    build

  APP_PATH="$BUILD_DIR/DerivedData/Build/Products/$CONFIGURATION-iphoneos/Blox.app"
  if [[ ! -d "$APP_PATH" ]]; then
    echo "Build succeeded but $APP_PATH was not produced." >&2
    exit 1
  fi

  IPA_PATH="$BUILD_DIR/roblox-larp.ipa"
  rm -rf "$BUILD_DIR/Payload" "$IPA_PATH"
  mkdir -p "$BUILD_DIR/Payload"
  cp -R "$APP_PATH" "$BUILD_DIR/Payload/Blox.app"
  (cd "$BUILD_DIR" && zip -qry "$(basename "$IPA_PATH")" Payload)
  rm -rf "$BUILD_DIR/Payload"

  echo
  echo "Unsigned IPA: $IPA_PATH  (roblox-larp.ipa)"
  echo "It is not installable as-is. Sign it with Sideloadly, AltStore, or TrollStore,"
  echo "or use a signed build for a normal device install."
  exit 0
fi

SIGN_ARGS=()
if [[ -n "$TEAM" ]]; then
  SIGN_ARGS+=(DEVELOPMENT_TEAM="$TEAM")
else
  echo "==> No team supplied; relying on the Xcode account selected in the project."
  echo "    Pass --team <TEAMID> if archive signing fails."
fi

echo "==> Archiving"
rm -rf "$ARCHIVE_PATH"
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE_PATH" \
  "${SIGN_ARGS[@]}" \
  -allowProvisioningUpdates \
  archive

if [[ ! -f "$EXPORT_OPTIONS" ]]; then
  echo "Missing $EXPORT_OPTIONS." >&2
  exit 1
fi

# Use the requested export method without having to hand-edit the plist.
TEMP_OPTIONS="$BUILD_DIR/ExportOptions.plist"
mkdir -p "$BUILD_DIR"
cp "$EXPORT_OPTIONS" "$TEMP_OPTIONS"
/usr/libexec/PlistBuddy -c "Set :method $METHOD" "$TEMP_OPTIONS"
if [[ -n "$TEAM" ]]; then
  /usr/libexec/PlistBuddy -c "Add :teamID string $TEAM" "$TEMP_OPTIONS" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Set :teamID $TEAM" "$TEMP_OPTIONS"
fi

echo "==> Exporting IPA ($METHOD)"
rm -rf "$EXPORT_DIR"
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportOptionsPlist "$TEMP_OPTIONS" \
  -exportPath "$EXPORT_DIR" \
  -allowProvisioningUpdates

IPA=$(find "$EXPORT_DIR" -maxdepth 1 -name '*.ipa' | head -n 1)
if [[ -z "$IPA" ]]; then
  echo "Export finished but no .ipa was found in $EXPORT_DIR." >&2
  exit 1
fi

echo
echo "IPA: $IPA"
echo "Install with Xcode (Window > Devices and Simulators) or Apple Configurator."
