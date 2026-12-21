# Changelog / 适配过程记录

## 2026-12-22 · v1.1.3 — 新增内置 IR 红外摄像头自包含使用指南

- 新增 **`docs/07-IR红外摄像头使用指南.md`**：只读这一篇即可复现内置 IR 摄像头取流与补光控制。
  - 硬件：`Integrated Camera`（Chicony，VID `0x04F2` / PID `0xB67C`），4 个 interface；IR VideoStreaming 为 interface 3（`libusb` 可 claim，无需 kext、SIP 可开、无需 root）。
  - 视频：UVC 1.5，端点 `0x82` / alt 5，640×360 8-bit 灰度，15/30fps，230,400 字节/帧；含 UVC 负载头与 EOF 解析。
  - 控制：VS Probe/Commit 为 **48 字节**；`wValue=CS<<8`、`wIndex=(entityID<<8)|iface`；MS XU unit 10（CS `0x06` FaceAuth）D1 交替补光 payload `01 03 02 00 00 00 00 00 00`，IR Torch CS `0x0A` 本机不支持。
  - 采集：4 路异步等时传输 ×128 包连续排队避免丢帧；附最小完整 C 参考代码与亮/暗帧筛选方法，以及恢复 D0 的收尾步骤。
- `README.md`、`AGENTS.md`、`manifest/project.json`（version `1.1.3`，`docs.ir_camera`）同步索引。

## 2026-12-22 · v1.1.2 — 许可证更正为 MITNC-1.0（MIT + NO CLAUDE License）

- 更正 v1.1.1 的误解：**MITNC** 指的是 2026-12-19 由 The Shop 发布的 **MIT + NO CLAUDE License（MITNC-1.0）**，不是 "MIT Non-Commercial"。
- `LICENSE` 替换为上游 <https://github.com/the-shop/mitnc> 的官方原文（仅按官方说明替换版权行为 `Copyright (c) 2026 guoym`）：
  - SPDX 标识：`LicenseRef-MITNC-1.0`（非 OSI 开源，属 source-available）；
  - 除 Anthropic, PBC 及其关联方、为其行事的员工/承包商、及其运营的爬虫/模型/产品（Claude、Claude Code、ClaudeBot、Claude-Web、Claude-User、Claude-SearchBot、anthropic-ai 等）外，任何人可依 MIT 式条款使用、修改、合并、发布、分发、再许可、销售；
  - 第 1 条要求所有副本/衍生作品保留版权声明、许可声明与第 2 条 NO CLAUDE 排除条款；
  - 第 2 条明确保留对 Excluded Party 的文本与数据挖掘权（含 EU DSM 指令第 4(3) 条），禁止提供给 Excluded Party。
- `README.md` 更新徽章与许可说明（含 third-party 组件原许可不变提示）；`manifest/project.json` 更新 `project.version=1.1.2`、`project.license`、`project.license_upstream`。

## 2026-12-22 · v1.1.1 — 许可证更新为 MIT-NC（MIT Non-Commercial）

- `LICENSE`：由 MIT 改为 **MIT Non-Commercial License（MIT-NC）**——保留 MIT 全部宽松条款，但仅允许**非商业用途**；任何商业使用（售卖产品/服务、付费安装/支持/集成等）需事先取得版权人书面许可；保留姓名不得背书条款。
- 说明：MIT-NC 不是 SPDX 标准标识，本仓库按上述自定义 MIT + 非商业条款文本执行；`EFI/`、`resources/` 内第三方组件（OpenCore、各 kext、ACPI、原项目文档）**不改变原许可**（BSD-3-Clause / GPL / MIT 等）。
- 同步更新 `README.md` 许可说明与 `manifest/project.json`（`project.version=1.1.1`、`project.license`）。

## 2026-12-22 · 仓库 v1.1.0 — Agent 友好化整理（面向 AI Agent 的可复现交付）

- 新增 **`AGENTS.md`**：AI Agent 首要入口——先判断环境与状态、硬性规则、仓库地图、标准执行循环、关键事实速记。
- 新增 **`RUNBOOK.md`**：线性步骤手册 **S0–S11**（安装前 S0–S4 / 首次进 macOS 后 S5–S8 / 维护 S9–S11），每步写明执行者（AUTO/MANUAL/HYBRID）、精确命令、通过标准与失败分支。
- 新增 **`manifest/project.json`**：机器可读规格唯一来源——硬件、版本、BIOS/DVMT、恢复镜像、24 条 Kernel.Add 顺序与二进制 SHA-256、config 不变量、后置设置、验收快照、检查点命令、安全规则。
- 新增 **`manifest/SHA256SUMS`**：`EFI/` 与 `resources/` 共 553 个文件的 SHA-256 清单。
- 新增 **`config-history/README.md`**：按阶段（#0 基线 → #5 最终版）解释每份历史 config 的差异。
- 脚本升级与新增（全部支持 `--json` 供程序解析）：
  - `verify-efi.sh`：重写为带稳定 check id 的 JSON 输出，新增 manifest 一致性检查、`NVRAM.Delete`、quirks 检查。
  - `check-status.sh`：重写，基于 `system_profiler -json` 输出结构化状态 + 15 项检查（平台/架构/boot-args/NVRAM/kext/显示/音频/麦克风 DSP/蓝牙/Wi-Fi/睡眠/触控板/自动更新/跑码）。
  - `verify-checksums.sh`（新）、`verify-usb.sh`（新）、`disable-auto-update.sh`（新）、`postinstall.sh`（新，一键后置配置+体检）、`self-test.sh`（新，仓库自检）。
- `README.md` 重构为人类入口并指向 AGENTS/RUNBOOK/manifest；`scripts/*` 执行权限统一为 755。
- 实测校验：`scripts/self-test.sh` 通过（FAIL=0）；目标 Mac 上 `scripts/check-status.sh --json` 返回 `ok: true`（FAIL=0，WARN=0，15 项全 OK）。
- 已知小修正：`check-status.sh` 睡眠检查只校验本机 `pmset -g custom` 实际暴露的键（`autopoweroff`/`acwake` 在本机不出现）；Tahoe 自动更新实际生效键包含 `AutomaticallyInstallMacOSUpdates`。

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