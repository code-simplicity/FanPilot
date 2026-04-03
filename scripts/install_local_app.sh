#!/bin/sh
set -eu

. "$(dirname "$0")/package_common.sh"

SOURCE_PACKAGES="${PROJECT_DIR}/.source-packages"
APP_SOURCE="${DERIVED_DATA}/Build/Products/Debug/FanPilot.app"
APP_DESTINATION="${FANPILOT_INSTALL_PATH:-${INSTALL_APP_PATH:-/Applications/FanPilot.app}}"

ensure_team
ensure_identity

echo "==> 构建 Debug FanPilot.app"
xcodebuild \
  -project "${PROJECT_DIR}/FanPilot.xcodeproj" \
  -scheme FanPilotApp \
  -derivedDataPath "${DERIVED_DATA}" \
  -clonedSourcePackagesDirPath "${SOURCE_PACKAGES}" \
  CODE_SIGNING_ALLOWED=NO \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=YES \
  build

if [ ! -d "${APP_SOURCE}" ]; then
  echo "没有找到构建产物: ${APP_SOURCE}" >&2
  exit 1
fi

echo "==> 手动签名 app 与内嵌 daemon"
sign_bundle "${APP_SOURCE}/Contents/MacOS/FanPilotDaemon"
/usr/bin/codesign --force --deep --sign "${IDENTITY}" --timestamp=none "${APP_SOURCE}"

INSTALL_PREFIX=""
if [ ! -w "$(dirname "${APP_DESTINATION}")" ]; then
  INSTALL_PREFIX="sudo"
fi

echo "==> 安装到 ${APP_DESTINATION}"
if [ -e "${APP_DESTINATION}" ]; then
  if [ -n "${INSTALL_PREFIX}" ]; then
    sudo rm -rf "${APP_DESTINATION}"
  else
    rm -rf "${APP_DESTINATION}"
  fi
fi

if [ -n "${INSTALL_PREFIX}" ]; then
  sudo ditto "${APP_SOURCE}" "${APP_DESTINATION}"
  sudo xattr -dr com.apple.quarantine "${APP_DESTINATION}" 2>/dev/null || true
else
  ditto "${APP_SOURCE}" "${APP_DESTINATION}"
  xattr -dr com.apple.quarantine "${APP_DESTINATION}" 2>/dev/null || true
fi

echo
echo "FanPilot 已安装到: ${APP_DESTINATION}"
echo "下一步:"
echo "1. 打开已安装的 FanPilot.app"
echo "2. 在主控制界面中接入正常运行环境"
echo "3. 如系统要求批准，到 登录项 完成批准后再回到 FanPilot"
echo "4. 仅在开发调试 root helper 时，再执行: make install-dev-daemon"
echo "5. 如需确认签名上下文，执行: make signing-team"
