# AGENTS.md · 给 AI Agent 的项目入口

你是接手 **联想小新 Pro 13 2019（IML）安装 macOS 26 Tahoe 黑苹果** 项目的 AI Agent。
本仓库是 2026-12-22 在一台真机上从零装通、逐项修好全部驱动后整理出的可复用交付物。
你的目标是：**照着手册一步一步精准执行，每一步用脚本验证，不猜、不跳步、不虚构结果。**

## 1. 先读什么（按顺序）

| 顺序 | 文件 | 作用 |
|---|---|---|
| 1 | `AGENTS.md`（本文件） | 规则与导航，先读完 |
| 2 | `manifest/project.json` | **唯一机器可读规格**：硬件、版本、kext 顺序与哈希、config 不变量、后置设置、验收快照、检查点命令 |
| 3 | `RUNBOOK.md` | **线性步骤 S0–S11**：每步的目标 / 命令 / 通过标准 / 失败分支 |
| 4 | `docs/04-常见问题排查.md` | 任何 FAIL 时先查这里（Q1–Q17） |
| 5 | 按需 | `docs/01` 硬件与兼容性、`docs/02` 从零安装细节、`docs/03` 驱动修复原理与改法、`docs/05` 维护升级、`docs/06` 资源链接、`docs/07` 内置 IR 红外摄像头调用（自包含，仅读它即可实现取流/补光）、`config-history/README.md` 历史 config 演进 |

**不要凭记忆或猜测操作**：任何参数（boot-args、NVRAM 键、kext 顺序、pmset 值、defaults 键）以 `manifest/project.json` 和 `EFI/OC/config.plist` 为准；两者不一致时以 `bash scripts/verify-efi.sh --json` 的 `manifest:consistency` 结果为准并提醒用户。

## 2. 第一步永远先判断"现在在哪"

在动手前，先用只读命令确认环境与状态：

```bash
# 在仓库所在机器：
cd <仓库根目录>
bash scripts/self-test.sh --json        # 仓库本身是否完整、无漂移
bash scripts/verify-efi.sh --json       # EFI 与 config 不变量是否一致

# 如果当前就是目标 Mac（macOS 26 / x86_64 / hw.model=MacBookPro16,2）：
bash scripts/check-status.sh --json     # 驱动/功能体检（只读）
```

根据结果选路线（详见 `RUNBOOK.md §0`）：

- **仓库自检 FAIL** → 先修仓库（多为文件被改：`git status` / `git checkout -- <file>`，或校验和需重生成）。
- **空盘/只有 Windows 的目标机，要全新装** → `RUNBOOK.md` S0 → S8。
- **目标 Mac 已经能进 macOS 26**（例如还插着 U 盘引导） → `RUNBOOK.md` S5 → S8。
- **只想改 config/kext/更新** → 读 `RUNBOOK.md` S9 的 SOP 与 `docs/05-维护与升级.md`。
- **某个功能不工作** → `check-status.sh --json` 的 `checks` 里找 `fail`/`warn` 项 → `docs/04` 对应 Q。

## 3. 硬性规则（违反 = 失败）

1. **先备份再写**：修改 ESP 上的 EFI / config / kext 前，先备份（`RUNBOOK.md S6` 或 `docs/05 §1`）。
2. **写入后必须验证**：写入 ESP 后 `sync` → 卸载 → 重新挂载 → `cmp`/`diff` 校验；改 config 后 `plutil -lint` + `bash scripts/verify-efi.sh`。
3. **真实三码不进仓库**：仓库内 `EFI/OC/config.plist` 与 `config-history/*.plist` 的 `SystemSerialNumber/MLB/SystemUUID/ROM` 都是占位值（`C02XXXXXXXXX` 等）。上机前让用户用 GenSMBIOS 生成 `MacBookPro16,2` 三码，或从用户自己的备份/U 盘 EFI 取；**绝不把真实三码、密码、token 写进仓库或回复中**。
4. **管理员权限方式**：用 `sudo bash scripts/...`（脚本内部会检查 root）；**不要**用 `osascript ... with administrator privileges` 反复提权——同一会话 5 分钟内第二次调用会静默以 uid 501 执行，导致 `diskutil mount` 报 `skipping EFI partition owned by uid 0`。
5. **不要执行**：`softwareupdate --schedule off`（会把自动更新写回开启）；升级到 macOS 27（Intel 不支持）；在未确认硬件一致时把本仓库 EFI 直接烧到别的机型。
6. **安装阶段与最终阶段的差异**：仓库 config `ShowPicker=false`（开机直接进系统）。做安装 U 盘时需要能选恢复项：把 U 盘那份 config 的 `ShowPicker` 临时改 `true`（或开机按住 `Esc`/`Option`/`0`）。不要把仓库 config 改成 `true`。
7. **不夸大**：没实际运行验证的不说"已完成/已修好"；输出时明确写"已验证 / 未验证"。
8. **只做用户要求的范围**：不要顺手改无关系统设置、不要提交用户私人文件。

## 4. 仓库地图

```
AGENTS.md                  ← 本文件（AI 入口）
RUNBOOK.md                 ← 线性步骤手册（S0–S11）
README.md                  ← 人类入口（硬件表、状态表、快速开始）
CHANGELOG.md               ← 2026-12-22 适配全过程时间线
LICENSE                    ← 文档/脚本 MIT（EFI 内第三方组件遵循各自许可）
manifest/
  project.json             ← 机器可读规格（一切参数的唯一来源）
  SHA256SUMS               ← EFI/ + resources/ 553 个文件的 SHA-256
EFI/                       ← 可直接使用的 OpenCore 1.0.8 EFI（已脱敏三码）
  BOOT/BOOTx64.efi
  OC/config.plist          ← 最终 config（ShowPicker=false, 24 条 Kernel.Add）
  OC/ACPI/  (16 个 .aml)
  OC/Drivers/ (5 个 .efi)   OC/Kexts/ (20 个 bundle)   OC/Resources/ (主题)   OC/Tools/OpenShell.efi
config-history/            ← 每个修复阶段的 config 快照（先读 config-history/README.md）
docs/
  01-硬件与兼容性.md  02-从零安装步骤.md  03-驱动与修复记录.md
  04-常见问题排查.md  05-维护与升级.md    06-资源清单与致谢.md
  07-IR红外摄像头使用指南.md（自包含：IR 流 / 补光灯 / 参考代码）
resources/                 ← DVMT 工具包 zip、SimpleHDA/IntelSSTDMIC/daliansky 原始说明（只读参考）
scripts/
  self-test.sh             ← 仓库自检（语法/JSON/校验和/EFI/敏感信息）
  verify-efi.sh            ← EFI 完整性与 config 不变量
  verify-checksums.sh      ← SHA256 校验
  verify-usb.sh            ← 启动 U 盘校验（传入挂载点）
  check-status.sh          ← 目标 Mac 体检（硬件/驱动/功能）
  mount-efi.sh             ← 挂载/卸载内置盘 ESP（mount|unmount|status）
  set-power.sh             ← pmset 睡眠参数（root）
  disable-auto-update.sh   ← 关闭自动更新（root）
  set-trackpad.sh          ← 轻点来点按 + 三指拖移
  postinstall.sh           ← 后置一键（普通用户运行，内部 sudo）
```

## 5. 所有检查脚本都支持 `--json`（除注明的）

| 脚本 | 参数 | 关键输出字段 | 期望退出码 |
|---|---|---|---|
| `scripts/self-test.sh` | `[--json]` | `ok, fail, warn, checks[]` | 0 |
| `scripts/verify-efi.sh` | `[--json]` | `ok, fail, warn, checks[]`（`config:smbios` 占位为 `warn` 属正常） | 0 |
| `scripts/verify-checksums.sh` | `[--json]` | `ok, total, passed, failed, failures[]` | 0 |
| `scripts/verify-usb.sh <mount>` | `[--json]`（作为第二个参数） | `ok, checks[]` | 0 |
| `scripts/check-status.sh` | `[--json]` | `ok, platform, boot_args, kexts, display, audio, mic_dsp, bluetooth, wifi, pmset, trackpad, softwareupdate, checks[]` | 0（核心项无 FAIL） |

提示：`check-status.sh --json` 里的 `warn` 项多为"尚未做后置设置"或环境差异（Wi-Fi 未连、SMBIOS 等），按 `RUNBOOK.md S7/S8` 处理即可。

## 6. 标准执行循环

对 `RUNBOOK.md` 的每一步：

1. **读**该步的"目标 / 前置 / 操作 / 通过标准 / 失败分支"；
2. 若是 **AUTO**：直接执行命令，记录退出码与输出关键字段；
3. 若是 **MANUAL**：把精确的操作指引（哪台机器/哪个界面/点哪里/填什么值）告诉用户，等用户确认完成后跑对应验证命令；
4. **未通过** → 查 `docs/04` 对应 Q 或该步失败分支，不要跳到下一步；
5. 全部通过 → 按 `RUNBOOK.md S11` 输出简洁交付报告（做到哪步、改了什么、验证证据、剩余人工动作、未验证风险）。

## 7. 关键事实速记（详细以 manifest 为准）

- 目标机：联想小新 Pro 13 2019 IML / i5-10210U / UHD 620（2.5K）/ 16G / UMIS 512G / Intel AX201 / ALC257 + Intel cAVS DMIC；独显 MX250 已屏蔽且**无 macOS 驱动**。
- 系统上限：**macOS 26 Tahoe（实测 26.7.4 / 25G429）**，SMBIOS `MacBookPro16,2`；macOS 27 仅 Apple Silicon，禁止升级。
- 安装前必需：BIOS `Secure Boot=Disabled, USB Boot=Enabled, Fast Boot=Disabled`；**DVMT Pre-Allocated 必须 64MB**（InsydeH2OUVE 改 `SaSetup 0x107: 01→02`，工具在 `resources/小新PRO13修改DVMT工具包.zip`，Windows 下跑 `DVMT-set.CMD`）。
- 恢复镜像：产品 `140-93589`、board-id `Mac-E1008331FDC96864`；`BaseSystem.dmg`=960,530,321B、`BaseSystem.chunklist`=3,604B；用 `macrecovery.py` 取，断流见 `docs/02 §3.3`。
- 最终 boot-args：`alcid=11 igfxrpsc=1 -igfxblr hbfx-ahbm=7 hbfx-patch-pci=XHC -ibtcompatbeta revpatch=sbvmm -btlfxallowanyaddr -sstdmiclayout=5`（无 `-v`/`debug=0x100`）。
- Kernel.Add 前三位必须：`Lilu.kext → SimpleHDA.kext → IntelSSTDMIC.kext`（共 24 条启用）。
- 三个关键修复：**声音**=SimpleHDA 1.0.4 + AppleALC + `alcid=11`；**蓝牙**=NVRAM 两个 Data 键（GUID `7C436110-AB2A-4BBB-A880-FE41995C9F82`：`bluetoothExternalDongleFailed=00`、`bluetoothInternalControllerInfo=14×00`）+ `-btlfxallowanyaddr` + 冷启动；**麦克风**=IntelSSTDMIC 1.0.8 + `-sstdmiclayout=5` + 冷启动。
- 后置配置：`bash scripts/postinstall.sh`（睡眠参数 + 关自动更新 + 触控板轻点/三指拖移 + 体检）；手动再做 Wi-Fi「自动加入热点→永不」。
- 已知限制：读卡器/指纹无解；AirDrop/接力不可用；睡眠唤醒 Wi-Fi 约 15s 重连；SimpleHDA 为 alpha；HDMI 外接与系统更新未实测。
- 仓库地址：https://github.com/guoymai/xiaoxin-pro13-2019-tahoe-hackintosh （版本见 `manifest/project.json → project.version`）。