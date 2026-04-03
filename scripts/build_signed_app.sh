#!/bin/sh
set -eu

. "$(dirname "$0")/package_common.sh"

ensure_team
ensure_identity

echo "==> Building unsigned Release app"
xcodebuild \
  -project "${PROJECT_DIR}/FanPilot.xcodeproj" \
  -scheme FanPilotApp \
  -configuration Release \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=YES \
  build

if [ ! -d "${BUILD_RELEASE_APP_PATH}" ]; then
  echo "Release 构建未生成 FanPilot.app: ${BUILD_RELEASE_APP_PATH}" >&2
  exit 1
fi

echo "==> Signing Release app"
sign_bundle "${BUILD_RELEASE_APP_PATH}/Contents/MacOS/FanPilotDaemon"
/usr/bin/codesign --force --deep --sign "${IDENTITY}" --timestamp=none "${BUILD_RELEASE_APP_PATH}"

echo "Signed app ready: ${BUILD_RELEASE_APP_PATH}"
print_signing_context
