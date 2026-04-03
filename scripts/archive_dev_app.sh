#!/bin/sh
set -eu

. "$(dirname "$0")/package_common.sh"

ensure_team
ensure_identity
ensure_dist_dir

rm -rf "${ARCHIVE_PATH}" "${SIGNED_APP_PATH}"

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

echo "==> Staging signed app"
ditto "${BUILD_RELEASE_APP_PATH}" "${SIGNED_APP_PATH}"
sign_bundle "${SIGNED_APP_PATH}/Contents/MacOS/FanPilotDaemon"
/usr/bin/codesign --force --deep --sign "${IDENTITY}" --timestamp=none "${SIGNED_APP_PATH}"

echo "==> Creating xcarchive layout"
mkdir -p "${ARCHIVE_PATH}/Products/Applications"
ditto "${SIGNED_APP_PATH}" "${APP_ARCHIVE_PATH}"

if [ -d "${BUILD_RELEASE_DSYM_PATH}" ]; then
  mkdir -p "${ARCHIVE_PATH}/dSYMs"
  ditto "${BUILD_RELEASE_DSYM_PATH}" "${ARCHIVE_PATH}/dSYMs/FanPilot.app.dSYM"
fi

cat > "${ARCHIVE_PATH}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>ApplicationProperties</key>
  <dict>
    <key>ApplicationPath</key>
    <string>Applications/FanPilot.app</string>
    <key>CFBundleIdentifier</key>
    <string>com.combat.FanPilot</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${APP_BUILD}</string>
    <key>SigningIdentity</key>
    <string>${IDENTITY}</string>
  </dict>
  <key>ArchiveVersion</key>
  <integer>2</integer>
  <key>CreationDate</key>
  <date>$(date -u +"%Y-%m-%dT%H:%M:%SZ")</date>
  <key>Name</key>
  <string>FanPilot</string>
  <key>SchemeName</key>
  <string>FanPilotApp</string>
</dict>
</plist>
EOF

write_metadata
echo "Archive ready: ${ARCHIVE_PATH}"
