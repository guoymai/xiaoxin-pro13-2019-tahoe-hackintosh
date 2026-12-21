#!/bin/bash
# set-trackpad.sh —— 应用本仓库验证过的触控板设置（不需要 sudo，当前用户运行）
# 用法：bash scripts/set-trackpad.sh
# 效果：
#   1. 轻点来点按（Clicking=true）：手指轻触不按下即点击
#   2. 三指拖移（TrackpadThreeFingerDrag=true）：三指轻滑并保持不动即可拖动窗口/选中文本
#   3. 关闭三指上下/左右轻扫手势，避免与三指拖移冲突；关闭"按一下拖移"与拖移锁定
# 说明：VoodooI2C + VoodooInput 将触控板虚拟为 Magic Trackpad 2，设置写入系统偏好。
#      也可在 系统设置 → 触控板 / 辅助功能 → 指针控制 → 触控板选项 里手动改。
set -u

AP=com.apple.AppleMultitouchTrackpad
BT=com.apple.driver.AppleBluetoothMultitouch.trackpad

echo "== 写入触控板偏好"
# 轻点来点按
defaults write "$AP" Clicking -bool true
defaults -currentHost write "$AP" Clicking -bool true
defaults write "$BT" Clicking -bool true

# 三指拖移
defaults write "$AP" TrackpadThreeFingerDrag -bool true
defaults -currentHost write "$AP" TrackpadThreeFingerDrag -bool true
defaults write "$BT" TrackpadThreeFingerDrag -bool true

# 关闭冲突的手势与拖移方式
for D in "$AP" "$BT"; do
  defaults write "$D" TrackpadThreeFingerHorizSwipeGesture -int 0
  defaults write "$D" TrackpadThreeFingerVertSwipeGesture -int 0
  defaults write "$D" Dragging -int 0
  defaults write "$D" DragLock -int 0
done

echo "== 重启触控板守护进程使设置生效"
killall multitouchd 2>/dev/null || true
killall cfprefsd 2>/dev/null || true

echo "== 当前值"
for D in "$AP" "$BT"; do
  echo "[$D]"
  echo "  Clicking                     = $(defaults read "$D" Clicking 2>/dev/null || echo '(未设置)')"
  echo "  TrackpadThreeFingerDrag      = $(defaults read "$D" TrackpadThreeFingerDrag 2>/dev/null || echo '(未设置)')"
  echo "  TrackpadThreeFingerHorizSwipeGesture = $(defaults read "$D" TrackpadThreeFingerHorizSwipeGesture 2>/dev/null || echo '(未设置)')"
  echo "  TrackpadThreeFingerVertSwipeGesture  = $(defaults read "$D" TrackpadThreeFingerVertSwipeGesture 2>/dev/null || echo '(未设置)')"
done
echo "完成。现在三指轻滑触碰板并保持不动即可拖动窗口；单指轻点即点击。"