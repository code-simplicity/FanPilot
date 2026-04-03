#!/bin/sh
set -eu

PROJECT_DIR="/Users/dpy/Project/private/FanPilot"
DERIVED_DATA="${PROJECT_DIR}/.derived-data"
DIST_ROOT="${PROJECT_DIR}/dist/dev"
TEAM="${FANPILOT_DEVELOPMENT_TEAM:-${DEVELOPMENT_TEAM:-}}"
IDENTITY="${FANPILOT_CODE_SIGN_IDENTITY:-${CODE_SIGN_IDENTITY:-Apple Development}}"
APP_PLIST="${PROJECT_DIR}/apps/FanPilotApp/Resources/Info.plist"

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1"
}

APP_VERSION="$(plist_value "${APP_PLIST}" CFBundleShortVersionString)"
APP_BUILD="$(plist_value "${APP_PLIST}" CFBundleVersion)"
VERSION_TAG="${APP_VERSION}+${APP_BUILD}"
DIST_DIR="${DIST_ROOT}/${VERSION_TAG}"
ARCHIVE_PATH="${DIST_DIR}/FanPilot.xcarchive"
APP_ARCHIVE_PATH="${ARCHIVE_PATH}/Products/Applications/FanPilot.app"
DMG_PATH="${DIST_DIR}/FanPilot-${VERSION_TAG}-dev.dmg"
STAGING_DIR="${DIST_DIR}/dmg-staging"
METADATA_PATH="${DIST_DIR}/package-metadata.txt"
VERIFY_LOG_PATH="${DIST_DIR}/verify-dev-package.log"
BUILD_RELEASE_APP_PATH="${DERIVED_DATA}/Build/Products/Release/FanPilot.app"
BUILD_RELEASE_DSYM_PATH="${DERIVED_DATA}/Build/Products/Release/FanPilot.app.dSYM"
SIGNED_APP_PATH="${DIST_DIR}/FanPilot.app"

discover_default_identity() {
  security find-identity -v -p codesigning | awk -F '"' '/Apple Development/ { print $2; exit }'
}

discover_team_identifier() {
  SECURITY_IDENTITY="$1"
  if [ -z "${SECURITY_IDENTITY}" ]; then
    return 1
  fi

  security find-certificate -c "${SECURITY_IDENTITY}" -p 2>/dev/null \
    | openssl x509 -noout -subject 2>/dev/null \
    | sed -n 's#.*OU=\([^/ ,][^/,]*\).*#\1#p' \
    | head -n 1
}

DISCOVERED_IDENTITY="$(discover_default_identity || true)"
DISCOVERED_TEAM="$(discover_team_identifier "${DISCOVERED_IDENTITY}" || true)"

if [ -z "${DISCOVERED_IDENTITY}" ]; then
  DISCOVERED_IDENTITY=""
fi

if [ -z "${DISCOVERED_TEAM}" ]; then
  DISCOVERED_TEAM=""
fi

if [ -n "${TEAM}" ] && [ -n "${DISCOVERED_TEAM}" ] && [ "${TEAM}" != "${DISCOVERED_TEAM}" ]; then
  echo "传入的 DEVELOPMENT_TEAM=${TEAM} 与证书真实 TeamIdentifier=${DISCOVERED_TEAM} 不一致。" >&2
  echo "请改用 DEVELOPMENT_TEAM=${DISCOVERED_TEAM}" >&2
  exit 1
fi

if [ -z "${TEAM}" ]; then
  TEAM="${DISCOVERED_TEAM}"
fi

if [ -n "${DISCOVERED_IDENTITY}" ]; then
  IDENTITY="${DISCOVERED_IDENTITY}"
fi

ensure_team() {
  if [ -z "${TEAM}" ]; then
    echo "无法解析可用的 Apple Development TeamIdentifier。" >&2
    echo "请先执行 make signing-team 检查当前证书与 Team 信息。" >&2
    exit 1
  fi
}

ensure_identity() {
  if [ -z "${IDENTITY}" ] || ! security find-identity -v -p codesigning | grep -Fq "${IDENTITY}"; then
    echo "没有找到可用的签名身份: ${IDENTITY}" >&2
    exit 1
  fi

  if [ -z "${DISCOVERED_TEAM}" ]; then
    echo "无法从证书解析真实 TeamIdentifier，请检查钥匙串中的 Apple Development 证书。" >&2
    exit 1
  fi
}

ensure_dist_dir() {
  mkdir -p "${DIST_DIR}"
}

write_metadata() {
  ensure_dist_dir
  cat > "${METADATA_PATH}" <<EOF
version=${APP_VERSION}
build=${APP_BUILD}
version_tag=${VERSION_TAG}
team=${TEAM}
detected_team=${DISCOVERED_TEAM}
identity=${IDENTITY}
archive=${ARCHIVE_PATH}
dmg=${DMG_PATH}
generated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF
}

sign_bundle() {
  TARGET_PATH="$1"
  /usr/bin/codesign --force --sign "${IDENTITY}" --timestamp=none "${TARGET_PATH}"
}

print_signing_context() {
  printf 'identity=%s\n' "${IDENTITY}"
  printf 'team=%s\n' "${TEAM}"
  printf 'detected_team=%s\n' "${DISCOVERED_TEAM}"
}
