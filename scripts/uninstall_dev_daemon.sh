#!/bin/sh
set -eu

SYSTEM_DAEMON="/Library/PrivilegedHelperTools/FanPilotDaemon"
SYSTEM_PLIST="/Library/LaunchDaemons/com.combat.FanPilot.daemon.plist"
admin_command="set -e; /bin/launchctl bootout system/com.combat.FanPilot.daemon >/dev/null 2>&1 || true; /bin/rm -f ${SYSTEM_DAEMON} ${SYSTEM_PLIST}"

echo "==> 移除开发态 root daemon"
/usr/bin/osascript -e "do shell script \"${admin_command}\" with administrator privileges"

echo
echo "开发态 daemon 已移除。"
