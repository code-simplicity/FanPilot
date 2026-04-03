#!/bin/sh
set -eu

. "$(dirname "$0")/package_common.sh"

if [ ! -f "${DMG_PATH}" ]; then
  /bin/sh "$(dirname "$0")/package_dev_dmg.sh"
fi

ensure_dist_dir
rm -f "${VERIFY_LOG_PATH}"

{
  echo "==> Verifying archive contents"
  test -d "${APP_ARCHIVE_PATH}"
  test -x "${APP_ARCHIVE_PATH}/Contents/MacOS/FanPilot"
  test -x "${APP_ARCHIVE_PATH}/Contents/MacOS/FanPilotDaemon"
  test -f "${APP_ARCHIVE_PATH}/Contents/Library/LaunchDaemons/com.combat.FanPilot.daemon.plist"
  test -f "${APP_ARCHIVE_PATH}/Contents/Resources/Localizations.json"

  echo "==> Verifying codesign"
  codesign --verify --deep --strict "${APP_ARCHIVE_PATH}"
  codesign -dv --verbose=4 "${APP_ARCHIVE_PATH}" 2>&1 | tee /dev/stderr | grep "Authority=${IDENTITY}" >/dev/null
  codesign -dv --verbose=4 "${APP_ARCHIVE_PATH}" 2>&1 | tee /dev/stderr | grep "TeamIdentifier=${TEAM}" >/dev/null
  codesign --verify --strict "${APP_ARCHIVE_PATH}/Contents/MacOS/FanPilotDaemon"
  codesign -dv --verbose=4 "${APP_ARCHIVE_PATH}/Contents/MacOS/FanPilotDaemon" 2>&1 | tee /dev/stderr | grep "TeamIdentifier=${TEAM}" >/dev/null

  if spctl --assess --type execute --verbose=4 "${APP_ARCHIVE_PATH}"; then
    echo "spctl assessment: passed"
  else
    echo "spctl assessment: warning (development-signed builds may still be rejected outside local verification)"
  fi

  echo "==> Verifying DMG contents"
  MOUNT_DIR="$(mktemp -d /tmp/fanpilot-dmg.XXXXXX)"
  DEVICE="$(hdiutil attach "${DMG_PATH}" -readonly -nobrowse -mountpoint "${MOUNT_DIR}" | awk '/Apple_APFS|Apple_HFS/ { print $1; exit }')"
  test -d "${MOUNT_DIR}/FanPilot.app"
  test -L "${MOUNT_DIR}/Applications"
  hdiutil detach "${DEVICE}" >/dev/null
  rmdir "${MOUNT_DIR}" >/dev/null 2>&1 || true
} > "${VERIFY_LOG_PATH}" 2>&1

cat "${VERIFY_LOG_PATH}"
echo "Verification log: ${VERIFY_LOG_PATH}"
