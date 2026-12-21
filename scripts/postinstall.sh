#!/bin/bash
# postinstall.sh —— 系统安装完成后的"一键后置配置"（以普通用户运行，脚本内部自己调用 sudo）
# 用法：bash scripts/postinstall.sh
# 依次执行：
#   1) sudo bash scripts/set-power.sh          睡眠参数
#   2) sudo bash scripts/disable-auto-update.sh 关闭自动更新
#   3) bash scripts/set-trackpad.sh            轻点来点按 + 三指拖移
#   4) bash scripts/check-status.sh            体检并输出结果
# 可重复运行（幂等）。不要用 sudo bash 运行整个脚本，否则触控板偏好会被写到 root。
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$(id -u)" -eq 0 ]; then
  echo "请以普通用户运行：bash scripts/postinstall.sh（不要加 sudo；脚本会在需要时自己提权）"
  exit 1
fi
if [ "$(uname -s)" != "Darwin" ]; then
  echo "此脚本只能在 macOS 上运行"; exit 2
fi

echo "== [1/4] 睡眠参数（需要管理员密码）"
sudo -v || { echo "未获得管理员权限，已中止"; exit 1; }
sudo bash "$DIR/set-power.sh" || exit 1

echo; echo "== [2/4] 关闭自动更新"
sudo bash "$DIR/disable-auto-update.sh" || exit 1

echo; echo "== [3/4] 触控板设置"
bash "$DIR/set-trackpad.sh" || exit 1

echo; echo "== [4/4] 体检"
bash "$DIR/check-status.sh"
rc=$?
echo
echo "postinstall 完成（体检退出码 ${rc}：0=核心功能正常，1=存在 FAIL）。"
echo "建议手动补充：系统设置 → Wi-Fi → 当前网络详细信息 → 自动加入热点 → 永不（缩短睡眠唤醒后 Wi-Fi 重连时间）。"
exit $rc