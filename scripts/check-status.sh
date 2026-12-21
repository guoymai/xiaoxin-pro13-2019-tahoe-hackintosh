#!/bin/bash
# check-status.sh —— 黑苹果一键体检（只读，不修改任何设置）
# 用法：bash scripts/check-status.sh
# 输出现场快照：系统版本 / 引导参数 / 加载的 kext / 显卡 / 声卡 / 麦克风 / 蓝牙 / Wi‑Fi / 电池 / 睡眠设置 / 触控板
set -u
line() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
no()   { printf '  \033[31m✗\033[0m %s\n' "$1"; }
info() { printf '  · %s\n' "$1"; }

line "系统"
info "$(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion))  $(uname -m)  $(uname -r)"
info "启动磁盘: $(diskutil info / | awk -F': *' '/Volume Name/{print $2}')"
if [ "$(sysctl -n kern.boottime 2>/dev/null | wc -l)" -gt 0 ]; then
  info "启动时间: $(uptime | sed 's/.*up //; s/,.*//') 前"
fi

line "引导参数 / NVRAM（当前生效值）"
info "boot-args: $(nvram boot-args 2>/dev/null | sed 's/.*boot-args[[:space:]]*//' || echo '(无)')"
for k in bluetoothExternalDongleFailed bluetoothInternalControllerInfo; do
  v=$(nvram "$k" 2>/dev/null)
  [ -n "$v" ] && info "$k 已写入" || info "$k 未在 NVRAM 中（OC 每次开机应会自动写入）"
done
if [ -d /Volumes/EFI/EFI ]; then
  ok "内置盘 EFI 已挂载于 /Volumes/EFI"
  [ -f /Volumes/EFI/EFI/OC/config.plist ] && ok "  发现 OC/config.plist" || no "  挂载点下没有 OC/config.plist"
else
  info "内置盘 EFI 未挂载（正常状态；要修改请 sudo bash scripts/mount-efi.sh mount）"
fi

line "已加载的关键 kext"
LOADED="$( (kmutil showloaded --list-only 2>/dev/null || kextstat -l 2>/dev/null) )"
for k in as.vit9696.Lilu cn.laobamac.SimpleHDA com.labrouss.IntelSSTDMIC as.vit9696.VirtualSMC as.vit9696.WhateverGreen \
         as.vit9696.AppleALC com.1revenger1.ECEnabler as.acidanthera.BlueToolFixup \
         com.zxystd.AirportItlwm; do
  if echo "$LOADED" | grep -qi "$k"; then ok "$k"; else info "$k 未匹配到（bundle id 可能不同，以系统信息为准）"; fi
done

line "显卡 / 显示器"
gpu="$(system_profiler SPDisplaysDataType 2>/dev/null)"
echo "$gpu" | grep -E "Chipset Model|VRAM|Resolution|Metal" | sed 's/^ */  · /'

line "声卡（输出/输入设备）"
system_profiler SPAudioDataType 2>/dev/null | grep -E "^\s{4,}[^ ].*:$|Default Output Device|Default Input Device|Output Channels|Input Channels" | head -30 | sed 's/^ */  /'

line "麦克风 DSP 状态（IntelSSTDMIC）"
mic="$(ioreg -l 2>/dev/null | grep -E "EngineClass|DspAlive|LastError" | head -6)"
if echo "$mic" | grep -qE "\"DspAlive\" = (Yes|1)"; then ok "Intel SST DSP 已加载"; else info "未读到 DspAlive（如果麦克风可用可忽略）"; fi
echo "$mic" | sed 's/^ */  · /'

line "蓝牙"
bt="$(system_profiler SPBluetoothDataType 2>/dev/null)"
echo "$bt" | grep -E "Bluetooth Controller|Address:|State:|Chipset:|Firmware Version:|Discoverable:|Transport:" | head -12 | sed 's/^ */  · /'

line "Wi‑Fi"
wifi="$(system_profiler SPAirPortDataType 2>/dev/null)"
echo "$wifi" | grep -E "Current Network|Status:|PHY Mode|Channel|Signal|Noise|MCS|Transmit Rate" | head -14 | sed 's/^ */  · /'

line "电池 / 电源"
pmset -g batt 2>/dev/null | tail -2 | sed 's/^ */  · /'

line "睡眠相关设置"
pmset -g custom 2>/dev/null | grep -E "^(Battery|AC) Power| hibernatemode| standby | powernap| autopoweroff| proximitywake| womp| sleep | displaysleep| disksleep" | sed 's/^ */  /'

line "触控板"
AP=com.apple.AppleMultitouchTrackpad
info "轻点来点按 Clicking        = $(defaults read $AP Clicking 2>/dev/null || echo 未设置)"
info "三指拖移 TrackpadThreeFingerDrag = $(defaults read $AP TrackpadThreeFingerDrag 2>/dev/null || echo 未设置)"
info "三指横向轻扫手势           = $(defaults read $AP TrackpadThreeFingerHorizSwipeGesture 2>/dev/null || echo 未设置)"
info "三指纵向轻扫手势           = $(defaults read $AP TrackpadThreeFingerVertSwipeGesture 2>/dev/null || echo 未设置)"

line "自动更新检查（/Library/Preferences/com.apple.SoftwareUpdate）"
defaults read /Library/Preferences/com.apple.SoftwareUpdate 2>/dev/null | grep -E "AutomaticCheckEnabled|AutomaticDownload|AutomaticallyInstallMacOSUpdates|CriticalUpdateInstall|ConfigDataInstall" | sed 's/^ */  · /' || info "未读到（可能权限或键不存在）"

echo