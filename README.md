# 联想小新 Pro 13 2019 (IML) · macOS 26 Tahoe 黑苹果

> 一套**已实机验证可用**的 OpenCore 1.0.8 EFI、从零安装教程、逐项驱动修复记录与维护脚本。
> 验证日期：2026-12-22 · 系统版本：macOS 26.7.4 (25G429) · 机型：`MacBookPro16,2`
>
> [![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](https://github.com/the-shop/mitnc/blob/main/LICENSE) 

> **给 AI Agent**：请先读 [`AGENTS.md`](AGENTS.md) → [`manifest/project.json`](manifest/project.json) → [`RUNBOOK.md`](RUNBOOK.md)。
> **给人类**：想直接照做看 [`RUNBOOK.md`](RUNBOOK.md)；想了解原理看 [`docs/`](docs/)；想一键检查运行 `bash scripts/self-test.sh`。

## 适用配置（必须与下表一致或高度接近）

| 部件 | 本机配置 | 说明 |
|---|---|---|
| 机型 | 联想小新 Pro 13 2019（IML） | 14 寸 IML 系列基本通用 |
| CPU | Intel Core i5-10210U | Comet Lake-U，4 核 8 线程 |
| 核显 | Intel UHD 620 | 需把 **DVMT Pre-Allocated 改为 64MB** |
| 独显 | MX250 | 已用 `SSDT-NDGP_OFF-AOAC` 屏蔽（无 macOS 驱动） |
| 内存 | 16 GB 板载 | — |
| 屏幕 | 13.3" 2560×1600 | — |
| 硬盘 | 忆联 UMIS RPITJ512PED2OWX 512G | NVMe，纯 APFS 单系统 |
| 无线/蓝牙 | Intel AX201 | Wi‑Fi 用 AirportItlwm-Tahoe，蓝牙用 IntelBluetoothFirmware |
| 声卡 | Realtek ALC257 + Intel cAVS/SST (PDM DMIC) | 扬声器/耳机与内置麦克风分别需要两个扩展 |
| BIOS | Insyde UEFI | Secure Boot 关、USB Boot 开、Fast Boot 关 |

> **不适合**：CPU 或声卡不同的其他机型（2020 款带雷电 3 等需先对比硬件）。请先读 `docs/01-硬件与兼容性.md`。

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
| 睡眠唤醒后 Wi‑Fi | ⚠️ 约 15 秒自动重连 | 可把"自动加入热点"改"永不"缓解（见文档 03 §5） |
| 内置 RGB / IR 摄像头 | ✅ RGB 系统直驱；IR 需用户态取流 | IR 为 USB 复合设备第二个 UVC 功能，用 libusb + MS XU 补光，见 [`docs/07`](docs/07-IR红外摄像头使用指南.md) |
| 读卡器 / 指纹 | ❌ 无解 | 硬件无 macOS 驱动 |
| AirDrop / 接力 / 通用控制 | ❌ 不可用 | itlwm 不支持 AWDL |
| MX250 独显 | ❌ 已屏蔽 | 无 macOS 驱动，屏蔽后更省电稳定 |
| 系统更新 | ⚠️ 可手动小版本更新 | 已关闭自动更新检查，升级前务必备份 EFI（见文档 05） |

## 仓库结构

```
.
├── AGENTS.md                   # ★ AI Agent 入口：规则、路线、检查点命令
├── RUNBOOK.md                  # ★ 线性步骤手册 S0–S11（每步含通过标准/失败分支）
├── README.md                   # 本文件（人类入口）
├── CHANGELOG.md                # 2026-12-22 适配全过程时间线
├── manifest/
│   ├── project.json            # 机器可读规格：硬件/版本/kext 顺序与哈希/config 不变量/后置设置/验收快照
│   └── SHA256SUMS              # EFI/ + resources/ 553 个文件的 SHA-256 校验清单
├── EFI/                        # 可直接使用的 OpenCore 1.0.8 EFI（已脱敏三码）
│   ├── BOOT/BOOTx64.efi
│   └── OC/
│       ├── config.plist        # 最终版配置（ShowPicker=false，开机直接进系统）
│       ├── ACPI/               # 16 个 SSDT（EC、PLUG、PNLF、I2C 触控板、USB、电池、睡眠等）
│       ├── Drivers/            # OpenHfsPlus、OpenRuntime、OpenCanopy、ResetNvramEntry、ToggleSipEntry
│       ├── Kexts/              # 20 个 kext bundle（VoodooI2C/VoodooPS2 的 PlugIns 在各自包内）
│       ├── Resources/          # OpenCanopy 主题（Acidanthera/Own 等）
│       └── Tools/OpenShell.efi
├── config-history/             # 每个修复阶段的 config 快照 + README.md（已脱敏，可 diff）
├── docs/
│   ├── 01-硬件与兼容性.md       # 硬件明细、各部件兼容性结论、死路
│   ├── 02-从零安装步骤.md       # BIOS → DVMT → 做 U 盘 → 恢复安装 → EFI 写入内置盘
│   ├── 03-驱动与修复记录.md     # 声音/蓝牙/麦克风/睡眠/Wi‑Fi 重连/触控板/去跑码/直接启动 的具体改法
│   ├── 04-常见问题排查.md       # Q1–Q17：卡码、黑屏、空格键、拔 U 盘报错、无声音、ESP 挂载失败等
│   ├── 05-维护与升级.md         # 更新系统、更新 OC/kext、备份与回滚
│   ├── 06-资源清单与致谢.md     # 所有 kext 版本、下载链接、参考文档
│   └── 07-IR红外摄像头使用指南.md # 自包含：libusb 取 IR 流 + MS XU 补光灯控制 + 参考代码
├── resources/
│   ├── 小新PRO13修改DVMT工具包.zip      # InsydeH2OUVE + DVMT-set.CMD + 图文说明（Windows 下用）
│   ├── SimpleHDA-README.md / SimpleHDA-NOTICE.md
│   ├── IntelSSTDMIC-README.md / IntelSSTDMIC-XIAOXIN-PRO13.md
│   └── daliansky-XiaoXinPro13-README.md
├── scripts/                    # 全部支持 --json 输出（除功能性脚本）
│   ├── self-test.sh            # 仓库自检：脚本语法/manifest/校验和/EFI/敏感信息
│   ├── verify-efi.sh           # 校验仓库 EFI 完整性与 config 不变量、manifest 一致性
│   ├── verify-checksums.sh     # 按 manifest/SHA256SUMS 校验
│   ├── verify-usb.sh           # 校验做好的启动 U 盘（传入挂载点）
│   ├── check-status.sh         # 目标 Mac 一键体检
│   ├── mount-efi.sh            # 挂载/卸载内置盘 EFI 分区（mount|unmount|status）
│   ├── set-power.sh            # 应用睡眠/休眠参数（需 root）
│   ├── disable-auto-update.sh  # 关闭自动更新检查（需 root）
│   ├── set-trackpad.sh         # 轻点来点按 + 三指拖移
│   └── postinstall.sh          # 后置配置一键（普通用户运行，内部 sudo）
└── LICENSE                     # MITNC-1.0（MIT + NO CLAUDE）；EFI 内第三方组件遵循各自原许可
```

## ⚠️ 使用前必读

1. **三码已清空**：仓库里的 `config.plist`（以及 `config-history/*`）已把 `SystemSerialNumber / MLB / SystemUUID / ROM` 替换为占位值。
   用之前请用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) 生成 `MacBookPro16,2` 的三码填入 `PlatformInfo → Generic`，或者直接用你自己的备份覆盖。**不要直接用占位三码登录 Apple 服务。**
2. **必须先改 DVMT**：原厂 DVMT Pre-Allocated = 32MB，安装时一定卡在 `KextLog: ... deferred rematching count 3`。
   Windows 下管理员运行 `resources/小新PRO13修改DVMT工具包.zip` 里的 `InsydeH2OUVE\DVMT-set.CMD`（详见 RUNBOOK S2 / 文档 02）。改完后 BIOS 常规界面看不到 DVMT 选项是正常的。
3. **BIOS 三项设置**：`Secure Boot = Disabled`、`USB Boot = Enabled`、`Fast Boot = Disabled`。
4. **Intel 已是末代**：macOS 27 (Golden Gate) 起仅支持 Apple Silicon，本机最高停在大版本 26 Tahoe。
5. **安装需要约 15GB 下载**：恢复镜像是在线的，强烈建议接 5GHz Wi‑Fi 或 USB 有线网卡；2.4GHz 下会显示 2 小时以上预计时间（实际是网络慢而非驱动慢）。
6. **仓库 config 是 `ShowPicker=false`**：做安装 U 盘时把 U 盘那份 config 的 `ShowPicker` 临时改 `true`（或开机按住 `Esc` 调出选择器）。

## 快速开始

### 场景 A：同配置电脑全新安装

按 [`RUNBOOK.md`](RUNBOOK.md) **S0 → S8** 执行。精简版：
1. `bash scripts/self-test.sh` 确认仓库完整；
2. BIOS 三项 + Windows 下刷 DVMT 64MB（RUNBOOK S1–S2）；
3. 做启动 U 盘（RUNBOOK S3，`bash scripts/verify-usb.sh <挂载点>` 校验）→ U 盘启动安装（S4）；
4. 进桌面后 `bash scripts/check-status.sh` 体检（S5）→ 把 `EFI/` 写入内置盘 ESP 并填三码（S6）；
5. `bash scripts/postinstall.sh` 做后置配置（S7）→ 按验收表逐项确认（S8）。

### 场景 B：已经装好系统，只是换/修 EFI

按 `RUNBOOK.md` **S5 → S8**：`bash scripts/check-status.sh --json` → `sudo bash scripts/mount-efi.sh mount` 备份并替换 EFI → 填三码 → `bash scripts/postinstall.sh` 验收。

### 场景 C：改仓库（文档 / config / 脚本）

```bash
bash scripts/self-test.sh          # 必须通过（含 SHA256 与 EFI 不变量）
bash scripts/verify-efi.sh --json
```

## 已验证可用 / 未验证

- 已验证：macOS 26.7.4 全新安装、睡眠唤醒、声音输出、内置麦克风、蓝牙配对、触控板三指拖移、不插 U 盘直接进系统。
- 未验证（留给后人）：macOS 26.x 后续小版本更新（如 26.8）的兼容性、外接 HDMI/显示器输出、USB 有线网卡、隔空投屏。

## 许可与致谢

本仓库中的原创文档、脚本、配置与 EFI 组装成果以 **MIT + NO CLAUDE License（MITNC-1.0，SPDX：`LicenseRef-MITNC-1.0`）** 发布——对 Anthropic, PBC 及其关联公司、为其行事的员工/承包商，以及 Claude、Claude Code、ClaudeBot 等由其运营的模型/爬虫/训练评估管线**不授予任何权利**；除此之外的任何人（个人、公司、科研机构等）均可依 MIT 式宽松条款自由使用、修改、分发乃至商用。许可证全文见 [`LICENSE`](LICENSE)，上游项目：<https://github.com/the-shop/mitnc>。

> 注意：`EFI/` 内 OpenCore、Lilu、VirtualSMC、WhateverGreen、AppleALC、VoodooI2C、VoodooPS2、AirportItlwm、IntelBluetoothFirmware、SimpleHDA、IntelSSTDMIC、ACPI 表等第三方组件，以及 `resources/` 内原项目文档，是各自作者的作品，**仍遵循其原始许可**（BSD-3-Clause / GPL / MIT 等），本仓库的 MITNC-1.0 不会改变它们的授权条款，详见 `docs/06-资源清单与致谢.md`。