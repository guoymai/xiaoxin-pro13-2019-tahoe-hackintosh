# Changelog / 适配过程记录

## 2026-12-22 · macOS 26.7.4 (25G429) · 联想小新 Pro 13 2019 (IML)

按时间顺序记录从一台被抹空的机器到全部功能可用的完整过程。

### 1. 安装阶段

- 确定系统：macOS 26 Tahoe（Intel 最后一代大版本；27 仅支持 Apple Silicon），SMBIOS `MacBookPro16,2`。
- OpenCore 1.0.8 + daliansky ACPI + 各 kext 组装 U 盘（金士顿 28.8GB，GPT/FAT32）。
- BIOS 改三项：Secure Boot=Disabled、USB Boot=Enabled、Fast Boot=Disabled。
- 卡 `KextLog: ... deferred rematching count 3` → 用 `小新PRO13修改DVMT工具包`（InsydeH2OUVE，`SaSetup 0x107` `01→02`）把 DVMT 改为 64MB → 进入恢复系统。
- 恢复镜像：产品 `140-93589`、`BaseSystem.dmg` 960,530,321 字节；oscdn 国内节点断流 → DoH 换节点 + `curl --resolve` + `AssetToken` Cookie 分段下载。
- 恢复系统磁盘工具整盘抹除（Windows 一并消失）→ 在线安装 macOS Tahoe → 首次进入桌面。
- 把 EFI 写入内置盘 ESP `disk0s1`（`LauncherOption=Full`），不插 U 盘可启动。

### 2. 逐项修复

| 顺序 | 改动 | 对应 config 备份（`config-history/`） |
|---|---|---|
| 1 | **声音**：Tahoe 无 AppleHDA → 加 `SimpleHDA.kext` 1.0.4（Kernel→Add 索引 1，MinKernel 25.0.0），AppleALC 1.9.8 + `alcid=11` | `config.plist_加SimpleHDA前_备份.plist` → `config.plist_含SimpleHDA_备份.plist` |
| 2 | **蓝牙**：`NVRAM→Add/Delete` 加 `bluetoothExternalDongleFailed=00`、`bluetoothInternalControllerInfo=14×00`；boot-args 加 `-btlfxallowanyaddr`；冷启动 | `config.plist_加蓝牙NVRAM前_备份.plist` → `config.plist_含SimpleHDA和蓝牙NVRAM_备份.plist` |
| 3 | **麦克风**：加 `IntelSSTDMIC.kext` 1.0.8（Kernel→Add 索引 2）；boot-args 加 `-sstdmiclayout=5`；冷启动 | `config.plist_加IntelSSTDMIC前_备份.plist` → `config.plist_含SimpleHDA蓝牙NVRAM和IntelSSTDMIC_备份.plist` |
| 4 | **睡眠/唤醒**：`pmset` 一组参数（见文档 03 §4），复用 daliansky 睡眠 ACPI | —（系统设置，不改 config） |
| 5 | **触控板**：`defaults` 打开轻点来点按（`Clicking`）、三指拖移（`TrackpadThreeFingerDrag`），关三指轻扫手势 | —（系统设置） |
| 6 | **去跑码**：boot-args 去掉 `debug=0x100 -v` | `config.plist_去跑码前_备份.plist` → `config.plist_最终版.plist` |
| 7 | **直接启动**：`Misc→Boot→ShowPicker=false`（Timeout 0、HideAuxiliary true、PickerMode External、Variant `Acidanthera\Own`）；需要选择器时按住 Esc/Option/0 | `config.plist_改直接启动前_备份.plist` → `config.plist_最终版.plist`（与 `_最终版_备份.plist` 相同） |
| 8 | **关闭自动更新检查**：`/Library/Preferences/com.apple.SoftwareUpdate` 写 `AutomaticDownload` / `AutomaticallyInstallMacOSUpdates` / `CriticalUpdateInstall` / `ConfigDataInstall` 为 false（不能用 `softwareupdate --schedule off`） | —（系统设置） |
| 9 | **Wi‑Fi 唤醒重连**：确认 15s 自动重连正常；建议「自动加入热点 → 永不」 | —（系统设置） |

### 3. 仓库整理（2026-12-22 凌晨）

- 导出最终 EFI（64.8MB zip）→ 解压入仓，新 config 覆盖，`config.plist` 与 `config-history/*` 全部**清空三码**（`SystemSerialNumber/MLB/SystemUUID/ROM` 换占位值）。
- 收录 DVMT 工具包、SimpleHDA/IntelSSTDMIC/daliansky 说明文档。
- 新增 5 个维护脚本（check-status / verify-efi / mount-efi / set-power / set-trackpad）、本 CHANGELOG、6 篇 docs。

### 已知问题 / 未解决

- 唤醒后 Wi‑Fi 约 15 秒才自动重连（可改"自动加入热点=永不"缓解）。
- SimpleHDA 1.0.4 为 alpha 版，系统小版本更新后可能需跟随更新。
- 读卡器、指纹无解；AirDrop/接力不可用；MX250 已屏蔽。
- 尚未实测 macOS 26.x 后续小版本升级。Apple 未在比 26.7.4 更新的版本上验证。