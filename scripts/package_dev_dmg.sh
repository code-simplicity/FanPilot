#!/bin/sh
set -eu

. "$(dirname "$0")/package_common.sh"

if [ ! -d "${APP_ARCHIVE_PATH}" ]; then
  "$(dirname "$0")/archive_dev_app.sh"
fi

ensure_dist_dir
rm -rf "${STAGING_DIR}" "${DMG_PATH}"
mkdir -p "${STAGING_DIR}"

echo "==> Staging app bundle"
ditto "${APP_ARCHIVE_PATH}" "${STAGING_DIR}/FanPilot.app"
ln -s /Applications "${STAGING_DIR}/Applications"

echo "==> Creating DMG ${DMG_PATH}"
hdiutil create \
  -volname "FanPilot" \
  -srcfolder "${STAGING_DIR}" \
  -ov \
  -format UDZO \
  "${DMG_PATH}"

hdiutil verify "${DMG_PATH}"
write_metadata
echo "DMG ready: ${DMG_PATH}"
