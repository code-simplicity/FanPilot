#!/bin/sh
set -eu

APP_PATH="${APP_PATH:-/Applications/FanPilot.app}"
APP_DAEMON="${APP_PATH}/Contents/MacOS/FanPilotDaemon"
SYSTEM_DAEMON="/Library/PrivilegedHelperTools/FanPilotDaemon"
SYSTEM_PLIST="/Library/LaunchDaemons/com.combat.FanPilot.daemon.plist"
TMP_PLIST="$(mktemp /tmp/com.combat.FanPilot.daemon.XXXXXX.plist)"

cleanup() {
  rm -f "${TMP_PLIST}"
}

trap cleanup EXIT

if [ ! -x "${APP_DAEMON}" ]; then
  echo "没有找到已安装 app 内的 daemon 可执行文件: ${APP_DAEMON}" >&2
  echo "请先执行 DEVELOPMENT_TEAM=<TEAM_ID> make install-local" >&2
  exit 1
fi

cat > "${TMP_PLIST}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.combat.FanPilot.daemon</string>
    <key>ProgramArguments</key>
    <array>
        <string>${SYSTEM_DAEMON}</string>
    </array>
    <key>MachServices</key>
    <dict>
        <key>com.combat.FanPilot.daemon</key>
        <true/>
    </dict>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
</dict>
</plist>
EOF

plutil -lint "${TMP_PLIST}" >/dev/null

quoted_app_daemon="$(printf '%q' "${APP_DAEMON}")"
quoted_system_daemon="$(printf '%q' "${SYSTEM_DAEMON}")"
quoted_tmp_plist="$(printf '%q' "${TMP_PLIST}")"
quoted_system_plist="$(printf '%q' "${SYSTEM_PLIST}")"

admin_command="set -e; /bin/mkdir -p /Library/PrivilegedHelperTools /Library/LaunchDaemons; /bin/launchctl bootout system/com.combat.FanPilot.daemon >/dev/null 2>&1 || true; /bin/cp ${quoted_app_daemon} ${quoted_system_daemon}; /usr/sbin/chown root:wheel ${quoted_system_daemon}; /bin/chmod 755 ${quoted_system_daemon}; /bin/cp ${quoted_tmp_plist} ${quoted_system_plist}; /usr/sbin/chown root:wheel ${quoted_system_plist}; /bin/chmod 644 ${quoted_system_plist}; /bin/launchctl bootstrap system ${quoted_system_plist}; /bin/launchctl enable system/com.combat.FanPilot.daemon; /bin/launchctl kickstart -k system/com.combat.FanPilot.daemon"

echo "==> 安装开发态 root daemon"
/usr/bin/osascript -e "do shell script \"${admin_command}\" with administrator privileges"

echo
echo "开发态 daemon 已安装到:"
echo "  ${SYSTEM_DAEMON}"
echo "  ${SYSTEM_PLIST}"
echo
echo "可用检查:"
echo "  make daemon-dev-status"
