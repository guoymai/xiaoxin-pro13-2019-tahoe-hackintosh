#!/bin/bash
# disable-auto-update.sh —— 关闭 macOS 自动更新检查/自动安装（需要 root）
# 用法：sudo bash scripts/disable-auto-update.sh
# 说明：
#  - 直接写 /Library/Preferences/com.apple.SoftwareUpdate.plist 的键：
#      AutomaticDownload / AutomaticallyInstallMacOSUpdates / CriticalUpdateInstall / ConfigDataInstall = false
#      以及旧版键 AutomaticCheckEnabled = false（Tahoe 26 已不再写这个键，写了无害）
#  - 禁止使用 softwareupdate --schedule off：实测它会让 softwareupdated 把自动检查又写回开启状态。
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "需要 root 权限，请用：sudo bash scripts/disable-auto-update.sh"
  exit 1
fi

DOMAIN="/Library/Preferences/com.apple.SoftwareUpdate"
for k in AutomaticCheckEnabled AutomaticDownload AutomaticallyInstallMacOSUpdates CriticalUpdateInstall ConfigDataInstall; do
  defaults write "$DOMAIN" "$k" -bool false
done

echo "== 已写入，当前值："
for k in AutomaticCheckEnabled AutomaticDownload AutomaticallyInstallMacOSUpdates CriticalUpdateInstall ConfigDataInstall; do
  printf '  %-32s = %s\n' "$k" "$(defaults read "$DOMAIN" "$k" 2>/dev/null || echo '(未设置)')"
done
echo "完成。系统设置里可能仍显示 Safari / Command Line Tools 等未装提示，属于正常。"