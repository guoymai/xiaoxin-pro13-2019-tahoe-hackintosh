#!/bin/bash
# mount-efi.sh —— 挂载 / 卸载内置磁盘的 EFI 分区（ESP，通常为 disk0s1）
# 用法：
#   sudo bash scripts/mount-efi.sh mount      # 挂载到 /Volumes/EFI
#   sudo bash scripts/mount-efi.sh unmount    # 卸载
#   bash scripts/mount-efi.sh status          # 查看状态（无需 sudo）
#
# 说明：
#  - 必须用真正的 root 执行（脚本已用 sudo 调用）。不要用 osascript "with administrator privileges" 反复提权，
#    同一会话短时间第二次调用会静默以普通用户身份执行，导致 diskutil mount 报 "skipping EFI partition owned by uid 0"。
#  - 修改 EFI 前请先备份整个 /Volumes/EFI/EFI。

set -u

ACTION="${1:-status}"
MOUNT_POINT="/Volumes/EFI"

find_esp() {
  # 取第一块内置物理盘上的 EFI 分区，例如 disk0s1
  diskutil list internal 2>/dev/null \
    | awk '/EFI[[:space:]]+EFI/ {print $NF; exit}'
}

ESP="$(find_esp)"

if [ -z "$ESP" ]; then
  echo "未找到内置盘的 EFI 分区（diskutil list internal 里没有 EFI 行）。"
  echo "请手动运行 diskutil list 确认后用：sudo diskutil mount <diskXs1>"
  exit 1
fi

case "$ACTION" in
  status)
    echo "内置盘 EFI 分区：/dev/$ESP"
    if [ -d "$MOUNT_POINT/EFI" ]; then
      echo "已挂载：$MOUNT_POINT"
      diskutil info "$ESP" 2>/dev/null | grep -E "Mount Point|File System|Volume Name"
    else
      echo "未挂载。挂载请运行：sudo bash scripts/mount-efi.sh mount"
    fi
    ;;
  mount)
    if [ "$(id -u)" -ne 0 ]; then
      echo "需要 root 权限，请用：sudo bash scripts/mount-efi.sh mount"
      exit 1
    fi
    # 若已挂载则直接报告
    if [ -d "$MOUNT_POINT/EFI" ]; then
      echo "已经挂载在 $MOUNT_POINT"
      exit 0
    fi
    diskutil mount "$ESP" || diskutil mount -mountPoint "$MOUNT_POINT" "$ESP"
    if [ -d "$MOUNT_POINT/EFI" ]; then
      echo "已挂载 /dev/$ESP -> $MOUNT_POINT"
      echo "提示：修改前先备份，例如："
      echo "  ditto -c -k --sequesterRsrc --keepParent $MOUNT_POINT/EFI ~/Desktop/EFI_backup_\$(date +%Y%m%d_%H%M).zip"
    else
      echo "挂载失败。可尝试：diskutil mount -mountPoint $MOUNT_POINT /dev/$ESP"
      echo "注意：不要通过 osascript with administrator privileges 反复提权（会静默降权）。"
      exit 1
    fi
    ;;
  unmount)
    if [ "$(id -u)" -ne 0 ]; then
      echo "需要 root 权限，请用：sudo bash scripts/mount-efi.sh unmount"
      exit 1
    fi
    sync
    diskutil unmount "$ESP" 2>/dev/null || diskutil unmount "$MOUNT_POINT" 2>/dev/null || diskutil unmount force "$ESP"
    sleep 1
    if mount | grep -q "on $MOUNT_POINT "; then
      echo "卸载失败，可手动：sudo diskutil unmount force /dev/$ESP"
      exit 1
    fi
    echo "已卸载 /dev/$ESP"
    ;;
  *)
    echo "用法：$0 {mount|unmount|status}"; exit 2 ;;
esac