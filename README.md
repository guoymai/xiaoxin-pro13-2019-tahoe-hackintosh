# 联想小新 Pro 13 2019 (IML) · macOS 26 Tahoe 黑苹果

> 一套**已实机验证可用**的 OpenCore 1.0.8 EFI、从零安装教程、逐项驱动修复记录与维护脚本。
> 验证日期：2026-12-22 · 系统版本：macOS 26.7.4 (25G429) · 机型：`MacBookPro16,2`

## 适用配置（必须与下表一致或高度接近）

| 部件 | 本机配置 | 说明 |
|---|---|---|
| 机型 | 联想小新 Pro 13 2019（IML） | 14 寸 IML 系列基本通用 |
| CPU | Intel Core i5-10210U | Comet Lake-U，4 核 8 线程 |
| 核显 | Intel UHD 620 | 需把 **DVMT Pre-Allocated 改为 64MB** |
| 独显 | MX250 | 已用 `SSDT-NDGP_OFF-AOAC` 屏蔽 |
| 内存 | 16 GB 板载 | — |
| 屏幕 | 13.3" 2560×1600 | — |
| 硬盘 | 忆联 UMIS RPITJ512PED2OWX 512G | NVMe，纯 APFS 单系统 |
| 无线/蓝牙 | Intel AX201 | Wi‑Fi 用 AirportItlwm-Tahoe，蓝牙用 IntelBluetoothFirmware |
| 声卡 | Realtek ALC257 + Intel cAVS/SST (PDM DMIC) | 扬声器/耳机与内置麦克风分别需要两个扩展 |
| BIOS | Insyde UEFI | Secure Boot 关、USB Boot 开、Fast Boot 关 |

> **不适合**：2020 款（i5-10210U 以外的 CPU 型号、带雷电 3 的版本可能略有差异）、MacBook 外的其他机型。CPU 或声卡不同时请先对比硬件再使用。

## 当前功能状态（全部实机确认）

| 部件 | 状态 | 依赖 |
|---|---|---|
| 核显 / 亮度 / 2.5K 屏 | ✅ | WhateverGreen + `SSDT-PNLF-CFL` + `igfxrpsc=1 -igfxblr` |
| Wi‑Fi（AX201） | ✅ | AirportItlwm-Tahoe 2.4.0 + 系统自带界面 |
| 蓝牙（AX201） | ✅ | IntelBluetoothFirmware 2.5.4 + BlueToolFixup + NVRAM 修复 + `-btlfxallowanyaddr` |
| 扬声器 / 耳机 | ✅ | SimpleHDA 1.0.4 + AppleALC 1.9.8 + `alcid=11` |
| 内置麦克风 | ✅ | IntelSSTDMIC 1.0.8 + `-sstdmiclayout=5` |
| 触控板（轻点、三指拖移） | ✅ | VoodooI2C 2.9.1 + VoodooInput + 系统偏好设置 |
| 键盘 / 背光 / 快捷键 | ✅ | VoodooPS2Controller 2.3.7 + BrightnessKeys |
| 电池电量 / 自适应亮度 | ✅ | SMCBatteryManager + SMCLightSensor + ECEnabler |
| 睡眠 / 唤醒 | ✅ | 一组 `pmset` 参数 + daliansky ACPI 补丁 |
| 合盖 / 声卡/USB 唤醒 | ⚠️ 基本可用 | 唤醒后 Wi‑Fi 约 15 秒自动重连（见文档 03） |
| 读卡器 / 指纹 | ❌ 无解 | 硬件无 macOS 驱动 |
| AirDrop / 接力 / 通用控制 | ❌ 不可用 | itlwm 不支持 AWDL |
| MX250 独显 | ❌ 已屏蔽 | 无 macOS 驱动，屏蔽后更省电稳定 |
| 系统更新 | ⚠️ 可手动小版本更新 | 已关闭自动更新检查，升级前务必备份 EFI（见文档 05） |

## 仓库结构

```
.
├── EFI/                        # 可直接使用的 OpenCore 1.0.8 EFI（已脱敏三码）
│   ├── BOOT/BOOTx64.efi
│   └── OC/
│       ├── config.plist        # 最终版配置（ShowPicker=false，开机直接进系统）
│       ├── ACPI/               # 16 个 SSDT（EC、PLUG、PNLF、I2C 触控板、USB、电池、睡眠等）
│       ├── Drivers/            # OpenHfsPlus、OpenRuntime、OpenCanopy、ResetNvramEntry、ToggleSipEntry
│       ├── Kexts/              # 20 个 kext bundle（VoodooI2C/VoodooPS2 的 PlugIns 在各自包内）
│       ├── Resources/          # OpenCanopy 主题（Acidanthera/Own 等）
│       ├── Tools/OpenShell.efi
├── config-history/             # 本次适配每个修复阶段的 config 备份（已脱敏，可对比每次改了什么）
├── docs/
│   ├── 01-硬件与兼容性.md       # 硬件明细与各部件兼容性结论、死路
│   ├── 02-从零安装步骤.md       # BIOS → DVMT → 做 U 盘 → 恢复安装 → EFI 写入内置盘
│   ├── 03-驱动与修复记录.md     # 声音/蓝牙/麦克风/睡眠/Wi-Fi 重连/触控板/去跑码/直接启动 的具体改法
│   ├── 04-常见问题排查.md       # 卡码、黑屏、空格键、拔 U 盘报错、无声音、ESP 挂载失败等
│   ├── 05-维护与升级.md         # 更新系统、更新 OC/kext、备份与回滚
│   └── 06-资源清单与致谢.md     # 所有 kext 版本、下载链接、参考文档
├── resources/
│   ├── 小新PRO13修改DVMT工具包.zip      # InsydeH2OUVE + DVMT-set.CMD + 图文说明（Windows 下用）
│   ├── SimpleHDA-README.md / NOTICE.md
│   ├── IntelSSTDMIC-README.md / IntelSSTDMIC-XIAOXIN-PRO13.md
│   └── daliansky-XiaoXinPro13-README.md
├── scripts/
│   ├── check-status.sh         # 一键体检：kext/显卡/声卡/蓝牙/麦克风/Wi-Fi/电池/睡眠设置
│   ├── verify-efi.sh           # 校验仓库 EFI 完整性与 config 关键项（不用插 U 盘）
│   ├── mount-efi.sh            # 挂载/卸载内置盘 EFI 分区（读写前先备份）
│   ├── set-power.sh            # 应用本仓库的睡眠/休眠参数
│   └── set-trackpad.sh         # 应用轻点来点按 + 三指拖移
├── CHANGELOG.md                # 2026-12-22 适配全过程时间线
└── LICENSE                     # 文档与脚本 MIT；EFI 内第三方组件遵循各自许可
```

## ⚠️ 使用前必读

1. **三码已清空**：仓库里的 `config.plist` 已把 `SystemSerialNumber / MLB / SystemUUID / ROM` 替换为占位值。
   用之前请用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) 生成 `MacBookPro16,2` 的三码填入
   `PlatformInfo → Generic`，或者直接用你自己的备份覆盖。**不要直接用占位三码登录 Apple 服务。**
2. **必须先改 DVMT**：原厂 DVMT Pre-Allocated = 32MB，安装时一定卡在 `KextLog: ... deferred rematching count 3`。
   Windows 下运行 `resources/小新PRO13修改DVMT工具包.zip` 里的 `InsydeH2OUVE\DVMT-set.CMD`（详见文档 02）。
   改完后 BIOS 常规界面看不到 DVMT 选项是正常的（隐藏项）。
3. **BIOS 三项设置**：`Secure Boot = Disabled`、`USB Boot = Enabled`、`Fast Boot = Disabled`。
4. **Intel 已是末代**：macOS 27 (Golden Gate) 起仅支持 Apple Silicon，本机最高停在大版本 26 Tahoe。
5. **安装需要约 15GB 下载**：恢复镜像是在线的，强烈建议接 5GHz Wi‑Fi 或 USB 有线网卡；2.4GHz 下会显示 2 小时以上的预计时间（实际是网络慢而非驱动慢）。

## 快速开始

### 场景 A：同配置电脑全新安装

1. 读完 `docs/02-从零安装步骤.md`，先改 BIOS 三项 + 刷 DVMT 64MB；
2. 准备一个 ≥32GB U 盘：GPT / FAT32，拷入本仓库 `EFI/` 与 `com.apple.recovery.boot/`（恢复镜像用 macrecovery 获取，见文档 02）；
3. U 盘启动 → 磁盘工具抹盘 → 安装 macOS Tahoe → 进桌面；
4. 把 `EFI/` 拷到内置盘 ESP，拔掉 U 盘即可；
5. 运行 `sudo bash scripts/set-power.sh`、`bash scripts/set-trackpad.sh`，再用 `bash scripts/check-status.sh` 体检。

### 场景 B：已经装好系统，只是换/修 EFI

1. `bash scripts/verify-efi.sh` 检查仓库 EFI 完整；
2. `sudo bash scripts/mount-efi.sh mount` 挂载内置盘 EFI，**先备份原有 EFI**；
3. 拷入 `EFI/`，按文档 05 校对 config（三码、boot-args、NVRAM 蓝牙键值）。

## 已验证可用 / 未验证

- 已验证：macOS 26.7.4 全新安装、睡眠唤醒、声音输出、内置麦克风、蓝牙配对、触控板三指拖移、不插 U 盘直接进系统。
- 未验证（留给后人）：macOS 26.x 后续小版本更新（如 26.8）的兼容性、外接 HDMI/显示器输出、USB 有线网卡、隔空投屏。

## 许可与致谢

本仓库中的文档与脚本以 MIT 许可发布；`EFI/` 内 OpenCore、Lilu、VirtualSMC、WhateverGreen、AppleALC、VoodooI2C、VoodooPS2、AirportItlwm、IntelBluetoothFirmware、SimpleHDA、IntelSSTDMIC 等均为各自作者的作品，遵循原项目许可，详见 `docs/06-资源清单与致谢.md`。