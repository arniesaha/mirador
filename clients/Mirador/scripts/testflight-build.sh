#!/bin/bash
# Local archive/export only. This script never uploads to Apple.
set -euo pipefail
CLIENT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MODE="${1:-}"
if [[ "$MODE" != unsigned && "$MODE" != archive && "$MODE" != export && "$MODE" != public-export ]]; then
  echo "Usage: $0 unsigned|archive|export|public-export" >&2
  exit 2
fi
BUILD_ROOT="${BUILD_ROOT:-$CLIENT_DIR/build/testflight}"
ARCHIVE_PATH="$BUILD_ROOT/Mirador.xcarchive"
mkdir -p "$BUILD_ROOT"

if [[ "$MODE" == export || "$MODE" == public-export ]]; then
  : "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to the confirmed Apple Developer team ID}"
  [[ -d "$ARCHIVE_PATH" ]] || { echo "Signed archive missing: $ARCHIVE_PATH" >&2; exit 1; }
  # Refuse a compile-only archive: an unsigned product cannot be distributed.
  codesign --verify "$ARCHIVE_PATH/Products/Applications/Mirador.app"
  /usr/libexec/PlistBuddy -c "Print :ApplicationProperties:SigningIdentity" "$ARCHIVE_PATH/Info.plist" >/dev/null
  EXPORT_OPTIONS="$BUILD_ROOT/ExportOptions.plist"
  MODE="$MODE" DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" EXPORT_OPTIONS="$EXPORT_OPTIONS" python3 - <<'PY'
import os, plistlib
options = {
    "method": "app-store-connect",
    "destination": "export",
    "teamID": os.environ["DEVELOPMENT_TEAM"],
    "signingStyle": "automatic",
    "uploadSymbols": True,
    "manageAppVersionAndBuildNumber": False,
}
# Keep the established `export` behavior internal-only. Public App Store preparation
# must be intentional and uses a separate command after the owner verifies inventory.
if os.environ["MODE"] == "export":
    options["testFlightInternalTestingOnly"] = True
with open(os.environ["EXPORT_OPTIONS"], "wb") as stream:
    plistlib.dump(options, stream)
PY
  xcodebuild -exportArchive -archivePath "$ARCHIVE_PATH" \
    -exportPath "$BUILD_ROOT/export" -exportOptionsPlist "$EXPORT_OPTIONS"
  exit
fi

command -v xcodegen >/dev/null || { echo "Install XcodeGen first (brew install xcodegen)." >&2; exit 1; }
(cd "$CLIENT_DIR" && xcodegen generate)
ARGS=(-project "$CLIENT_DIR/Mirador.xcodeproj" -scheme Mirador
  -configuration Release -destination "generic/platform=iOS"
  -derivedDataPath "$BUILD_ROOT/DerivedData" -archivePath "$ARCHIVE_PATH")
if [[ "$MODE" == unsigned ]]; then
  ARGS+=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO)
else
  : "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to the confirmed Apple Developer team ID}"
  ARGS+=("DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM")
fi
# Optional overrides must come from the App Store Connect build inventory.
[[ -z "${MARKETING_VERSION:-}" ]] || ARGS+=("MARKETING_VERSION=$MARKETING_VERSION")
[[ -z "${BUILD_NUMBER:-}" ]] || ARGS+=("CURRENT_PROJECT_VERSION=$BUILD_NUMBER")
xcodebuild "${ARGS[@]}" archive
