#!/bin/bash
# set-power.sh —— 应用本仓库验证过的睡眠 / 休眠参数（需要 sudo 运行）
# 用法：sudo bash scripts/set-power.sh
# 效果：
#   - 只做普通内存睡眠 hibernatemode 0，关闭 standby / autopoweroff / powernap / 网络唤醒类功能
#   - 电池：10 分钟睡眠 / 5 分钟关屏；电源：20 分钟睡眠 / 10 分钟关屏；硬盘 10 分钟
# 备注：本机 2026-12-22 实测睡眠+唤醒正常；如需恢复默认，执行 sudo pmset restoredefaults
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "需要 root 权限，请用：sudo bash scripts/set-power.sh"
  exit 1
fi

echo "== 写入全局电源参数"
pmset -a hibernatemode 0 standby 0 autopoweroff 0 powernap 0 \
      proximitywake 0 womp 0 tcpkeepalive 0 acwake 0

echo "== 电池与电源分别设置"
pmset -b sleep 10 displaysleep 5
pmset -c sleep 20 displaysleep 10
pmset -a disksleep 10

echo "== 当前设置（摘要）"
pmset -g custom | grep -E "^(Battery|AC) Power| hibernatemode| standby | powernap| autopoweroff| proximitywake| womp| sleep | displaysleep| disksleep" || true
echo "完成。建议合盖/手动睡眠一次并唤醒验证。"