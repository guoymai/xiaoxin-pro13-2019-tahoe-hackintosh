# RUNBOOK · 从零到可用的线性步骤手册

> 给 **AI Agent** 与**执行者**共用的确定性操作手册。配套机器可读规格：`manifest/project.json`；背景原理与细节：`docs/`。
> 约定：所有相对路径都相对仓库根目录；`<USB_MOUNT>` 指 U 盘挂载点（如 `/Volumes/NO NAME`）。
> **总原则**：一次只做一步 → 跑"通过标准"命令 → 预期满足后再进入下一步；任何写入前先备份；任何写入后必须校验；FAIL 时不要猜，按"失败分支"跳转。

---

## 0. 先选路线

| 当前状态 | 从哪一步开始 | 说明 |
|---|---|---|
| 目标机是空盘/只有 Windows，要全新安装 macOS 26 Tahoe | **S0 → S8** | 需要另一台 Windows 电脑（刷 DVMT、做 U 盘）+ ≥32GB U 盘 + 5GHz Wi-Fi |
| 已经装好 macOS 26（不管是否还在用 U 盘引导），只想修/换 EFI 或做优化 | **S5 → S8** | 在目标 Mac 上执行 |
| 只改了仓库里的文档 / config / 脚本，想确认没改坏 | **S0** | 跑仓库自检即可 |
| 想更新系统、更新 OpenCore/kext | 先读 `docs/05-维护与升级.md`，再按本手册 S9 SOP | 更新前必须备份 EFI |

每一步标注了执行者：
- **AUTO**：AI 在目标 Mac / 本机终端即可完成（有校验命令）
- **MANUAL**：必须由人在 BIOS / Windows / 恢复界面 / 图形界面操作
- **HYBRID**：AI 准备命令与文件，人执行部分物理操作

---

# 阶段 A · 安装前

## S0. 环境确认与仓库自检（AUTO，任何电脑）

**目标**：确认仓库完整、没有漂移，再开始后续操作。

```bash
cd <仓库根目录>
bash scripts/self-test.sh          # 仓库自检：脚本语法 / manifest / 校验和 / EFI 不变量 / 无敏感信息
# 期望：退出码 0，输出 "仓库自检通过 ✓"（若只跑在非 macOS 上，verify-efi 仍可用；check-status 需要 macOS）
```

**通过标准**：`scripts/self-test.sh` 退出码 `0`。
**接下来**：读 `manifest/project.json` 的 `hardware`，确认目标机与本仓库适配机型一致：
- 联想小新 Pro 13 2019（IML），i5-10210U / UHD 620 / 16GB / AX201 / ALC257 + Intel cAVS DMIC / UMIS 512G
- 不一致时先停，评估差异（见 `docs/01-硬件与兼容性.md`）。

**失败分支**：`self-test` FAIL → 看对应 `[FAIL]` 行修复（校验和失败说明 EFI/resources 被改过，`git checkout -- EFI resources` 恢复后再试）。

---

## S1. BIOS 设置（MANUAL，目标机）

开机按 `F2`（或 Novo 小孔）进 Insyde UEFI，设置并保存：

| BIOS 项 | 值 |
|---|---|
| Secure Boot | **Disabled** |
| USB Boot | **Enabled** |
| Fast Boot | **Disabled** |
| Boot Mode | **UEFI**（不要 Legacy） |

> 找不到 DVMT / CFG Lock 是正常的（原厂隐藏，由 S2 处理）；CFG Lock 不用改。
**通过标准**：保存重启后能进系统/BIOS 设置仍生效。
**下一步**：S2。

---

## S2. 修改 DVMT Pre-Allocated 32MB → 64MB（MANUAL，Windows）

**为什么必须做**：UHD 620 在 2.5K 屏下 32MB DVMT 进不了安装器，会卡 `KextLog: ... deferred rematching count 3`；macOS 26 内核补丁无效，只能改 BIOS 变量。

**材料**：`resources/小新PRO13修改DVMT工具包.zip`（8.37MB）。

1. 在 **Windows** 上解压整个 zip（用 7-Zip / Bandizip / 资源管理器；macOS 自带解压会导致中文文件名乱码）。
2. 右键 `InsydeH2OUVE\DVMT-set.CMD` →「以管理员身份运行」（内部会先装 `WDFInst`，再用 `H2OUVE-W-CONSOLEx64.exe` 把 `SaSetup` 偏移 `0x107` 从 `01` 改为 `02`）。
3. 看到写入成功后**重启**。
4. 若脚本失败：管理员运行 `WDFInst.exe` → `H2OUVE-W-GUIx64.exe` → `File → Load runtime` → `Variable → SaSetup` → 偏移 `0x107` 改成 `02` → 勾选保存 → 重启。

**通过标准**：没有直接命令行可验证；在 S4 启动恢复系统时能**越过** `deferred rematching count 3` 进入图形安装界面即证明生效（仍卡住 → 重做本步并确认写入 `0x107=02`）。
**下一步**：S3。

---

## S3. 制作启动 U 盘（HYBRID）

**材料**：≥32GB U 盘（会被清空）+ 本仓库 `EFI/` + 恢复镜像。

### S3.1 分区（MANUAL）
- **GPT + 单个 FAT32 分区**（卷标随意；EFI System Partition 或普通 FAT32 主分区均可）。
- Windows：磁盘管理删卷后新建 FAT32；macOS：磁盘工具 → 抹掉 → 方案 `GUID 分区图`、格式 `MS-DOS (FAT)`。

### S3.2 拷贝 EFI（AUTO / MANUAL）
把仓库 `EFI/` 整个目录拷到 U 盘根目录，得到 `<USB_MOUNT>/EFI/BOOT/BOOTx64.efi`、`<USB_MOUNT>/EFI/OC/...`。

> ⚠️ **安装阶段需要 OpenCore 选择菜单**：仓库最终版 config 是 `ShowPicker=false`（直接进系统）。
> 两种做法任选其一：
> - **推荐**：把 U 盘上 `EFI/OC/config.plist` 的 `Misc → Boot → ShowPicker` 临时改成 `true`（可让 AI 用 `plutil`/python 改并 `plutil -lint`），装完系统后 U 盘可不管；
> - 或保持 `false`，开机时按住 `Esc` 调出 OpenCore 选择器。

### S3.3 获取恢复镜像（AUTO 可选，网络可能需绕路）
目标文件放到 `<USB_MOUNT>/com.apple.recovery.boot/`：
- `BaseSystem.dmg` = **960,530,321 字节**
- `BaseSystem.chunklist` = **3,604 字节**
（产品 `140-93589`，board-id `Mac-E1008331FDC96864`，macOS 26 Tahoe 恢复镜像）

正常网络：
```bash
python3 macrecovery.py -b Mac-E1008331FDC96864 -m 00000000000000000000000000000000 \
        -o com.apple.recovery.boot downloadrecoveryimage
```
（`macrecovery.py` 在 OpenCorePkg 的 `Utilities/macrecovery/`。）
若 `oscdn.apple.com` 解析到国内 CDN 断流（1MiB 就断），按 `docs/02-从零安装步骤.md §3.3 方法 B` 用阿里 DoH 换节点 + `curl --resolve` + `AssetToken` Cookie 分段下载。

### S3.4 校验 U 盘（AUTO）
```bash
bash scripts/verify-usb.sh <USB_MOUNT>
# 期望：FAIL=0；仅 "ShowPicker" 一项可能因你选的做法不同而 WARN/OK
```
**通过标准**：退出码 `0`（`FAIL=0`）。
**下一步**：S4。

---

## S4. U 盘启动并安装 macOS（MANUAL，目标机）

1. **关机 → 插好 U 盘 → 开机连按 `F12`** → 选 `EFI USB Device (<你的U盘型号>)`。
2. OpenCore 界面：若只显示 Windows 或空白，按 **空格键** 显示隐藏项；恢复项是**齿轮图标 + U 盘卷标名**。屏幕全黑时先等几秒/按触控板；实在不行可试 `空格 + 回车`。
3. 选恢复项 → 跑码 → 语言选简体中文 → 进入「macOS 恢复」。
4. 右上角 Wi-Fi 连 **5GHz** 网络（2.4GHz 会很慢；点 Wi-Fi 图标若黑屏多半只是息屏，动触控板即可，**不要长按电源**）。
5. 磁盘工具 → 菜单「显示 → 显示所有设备」→ 选中**内置盘 `UMIS RPITJ512PED2OWX`**（不要选错 U 盘）→ 抹掉：名称 `Macintosh HD`、格式 `APFS`、方案 `GUID 分区图`。
6. 退出磁盘工具 → **安装 macOS Tahoe** → 同意 → 选 `Macintosh HD` → 开始下载安装（约 15GB，预计时间显示 2 小时+ 属正常，实际看网速）。
7. 期间会重启数次：**每次都要从 U 盘引导**（内置盘此时还没有 EFI）——关机插 U 盘 F12 进 U 盘，选恢复项/安装器继续。
8. 进入「设置助理」→ 完成初始化 → 进入桌面。

**通过标准**：进入 macOS 桌面。
**下一步**：S5。

---

# 阶段 B · 首次进入 macOS 之后（都在目标 Mac 上）

## S5. 体检（AUTO）

```bash
cd <仓库目录>    # 或把仓库拷进 Mac 后进入该目录
bash scripts/check-status.sh --json | python3 -m json.tool | head -60
```
**通过标准**：核心检查（`status` 非 `warn` 的那些）无 `fail`：
- `platform:macos26`、`platform:arch` OK
- `boot_args:required`、`kexts:loaded`、`display:gpu` OK
- `audio`、`mic:IntelSSTDMIC_dsp`、`bluetooth`、`wifi`、`power`、`trackpad`、`softwareupdate` 在此时允许 `warn`（后置设置还没做）
**失败分支**：见 `docs/04-常见问题排查.md`（例如无声音 Q9、蓝牙 Q10、麦克风 Q11）；需要重设的参数用 S7 脚本。

**下一步**：S6（把 EFI 写入内置盘，脱离 U 盘）。如果只是临时借用 U 盘 EFI，可先跳 S7。

---

## S6. 把 EFI 写入内置盘 ESP，脱离 U 盘（AUTO，需管理员）

**目标**：内置盘 `disk0s1` 拥有可用 EFI，拔掉 U 盘也能启动。

1. 挂载内置盘 ESP 并备份（`scripts/mount-efi.sh` 内部用 `diskutil mount disk0s1`，需要 `sudo`；**不要**用 `osascript with administrator privileges` 反复提权，会静默降权）：
```bash
sudo bash scripts/mount-efi.sh mount          # -> /Volumes/EFI
# 备份一个已有的/旧的 EFI（如果存在）
sudo ditto -c -k --sequesterRsrc --keepParent /Volumes/EFI/EFI ~/Desktop/EFI_backup_$(date +%Y%m%d_%H%M).zip 2>/dev/null || true
```
2. **三码处理（必做，二选一）**：
   - 用 GenSMBIOS 为 `MacBookPro16,2` 生成 `SystemSerialNumber / MLB / SystemUUID / ROM`，填入将要拷入的 `config.plist` 的 `PlatformInfo → Generic`；
   - 或如果这台机器之前用 U 盘上的 EFI 正常跑过（U 盘 config 里有你真实三码），直接把**当前正在引导的 U 盘**的 `EFI/OC/config.plist` 里这四个值抄过来。
   > 仓库自带的 config 三码是占位值，若你要登录 Apple 服务必须换成真实唯一的有效三码。
3. 拷入 EFI 并校验：
```bash
sudo rm -rf /Volumes/EFI/EFI
sudo cp -R <仓库目录>/EFI /Volumes/EFI/EFI
sudo chmod -R u+rwX,go+rX /Volumes/EFI/EFI
sync
sudo -v && sudo bash scripts/mount-efi.sh unmount && sudo bash scripts/mount-efi.sh mount
diff -rq <仓库目录>/EFI /Volumes/EFI/EFI && echo "EFI 拷贝一致 ✓"
sudo bash scripts/mount-efi.sh unmount
```
> 若 `diff` 仅因你改了 config 三码而报告 config.plist 不同，属正常（其余应一致）。
4. 退出 U 盘（关机 → 拔 U 盘 → 开机）。

**通过标准**：
- 开机**无需 U 盘**，不显示选择菜单直接进 macOS（`ShowPicker=false`）；
- 进系统后 `bash scripts/check-status.sh --json` 核心检查全 OK；
- 开机时按住 `Esc`（或 `Option/Alt`、`0`）能调出 OpenCore 选择器；按 `F12` 仍是联想固件启动菜单（插 U 盘可选 `EFI USB Device`）。
**失败分支**：进不去 → 插 U 盘按 F12 从 U 盘启动 → 检查内置盘 EFI 是否完整/三码格式是否合法（`plutil -lint`）→ 或 `docs/04` Q7/Q8。

---

## S7. 后置配置（AUTO，以普通用户运行）

```bash
bash scripts/postinstall.sh    # 普通用户运行，不要加 sudo；内部会提示一次管理员密码
```
脚本依次：睡眠参数（`set-power.sh`）→ 关闭自动更新（`disable-auto-update.sh`）→ 触控板轻点+三指拖移（`set-trackpad.sh`）→ 体检。
**通过标准**：输出 `postinstall 完成`，且体检 `FAIL=0`。
**还需手动做一项**（脚本无法改，SIP 保护）：`系统设置 → Wi-Fi → 当前网络 → 详细信息… → 自动加入热点 → 永不`（缩短睡眠唤醒后 Wi-Fi 约 15 秒重连）。

---

## S8. 功能验收（AUTO + MANUAL 确认）

```bash
bash scripts/check-status.sh --json
```
逐项对照 `manifest/project.json → snapshot_on_success_expected` 与下表（实际 SSID/信道/电量会变化，只看驱动/功能是否工作）：

| 项目 | 通过标准 | 手动确认（可选） |
|---|---|---|
| 系统 | `platform.version` 以 `26.` 开头，`arch=x86_64`，`hw_model=MacBookPro16,2` | 关于本机 |
| 核显/显示 | `display.chipset` 含 `Intel HD Graphics`，`metal=Metal 3`，分辨率 `2560 x 1600` | 显示流畅、亮度可调 |
| 声音输出 | `audio.default_output` 非空（内建输出/耳机），kexts 中 `AppleALC` + `SimpleHDA` 已加载 | 播放音乐有声，外放与耳机都试 |
| 麦克风 | `mic_dsp.DspAlive=Yes`、`EngineClass=CmlDspAudioEngine`、`LastError=OK FW_READY`，`audio.default_input` 非空 | 语音备忘录录音有波形 |
| 蓝牙 | `bluetooth.state=attrib_on`，`chipset=THIRD_PARTY_DONGLE`，firmware `v8787 c8787` | 系统设置里搜索蓝牙设备可配对 |
| Wi-Fi | `wifi.status` 已连接，PHY 802.11ac/n/ac，5GHz 可用 | 打开网页正常 |
| 睡眠/唤醒 | `power:sleep_settings` OK（hibernatemode/standby/...=0） | 苹果菜单睡眠 → 唤醒可进桌面 |
| 触控板 | `trackpad:defaults` OK（Clicking=1, TrackpadThreeFingerDrag=1） | 轻点即点击；三指轻滑保持不动可拖动窗口 |
| 自动更新 | `softwareupdate` 键均为 0 | 软件更新里不会自动装系统更新 |

**通过标准**：全部满足即完成部署。任何一项 FAIL → `docs/04-常见问题排查.md` 对应 Q。
**下一步**：无（完成）。如需改动/更新 → 阶段 C。

---

# 阶段 C · 维护与改造

## S9. 修改 config / kext / 更新系统 的标准流程（AUTO 辅助 + MANUAL 重启）

1. **备份正在使用的 EFI**（见 S6 第 1 步，或 `docs/05-维护与升级.md §1`）。
2. 只做**一个**改动（config 一个键 / 一个 kext / 一次系统小版本更新）。
3. 改仓库内文件时：
   - 保持 `manifest/project.json` 的 `config_invariants` 与 `EFI/OC/config.plist` 一致；若有意改变不变量，先改 manifest 并在 `CHANGELOG.md` 记录原因；
   - 若替换了 EFI/resources 文件，重新生成校验和：`( find EFI resources -type f ! -name '.DS_Store' -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256 ) > manifest/SHA256SUMS`；
   - 跑 `bash scripts/verify-efi.sh` 与 `bash scripts/self-test.sh`，必须 0 FAIL。
4. 把改好的 `EFI/OC/config.plist`（或 kext）按 S6 的方式写入 `/Volumes/EFI/EFI/...`，`sync`、卸载重挂、`cmp`/`diff` 校验。
5. 重启 → `bash scripts/check-status.sh --json` 确认核心检查无 FAIL。
6. 失败回滚：把备份的 config/EFI 写回 ESP；若进不了系统 → 用 U 盘引导。
7. 记录到 `CHANGELOG.md`，提交并推送。

**禁止清单**（见 `manifest/project.json → safety_rules`）：
- ❌ 把真实三码/token/密码写进仓库
- ❌ `softwareupdate --schedule off`
- ❌ 升级到 macOS 27
- ❌ 在未备份的情况下覆盖 `/Volumes/EFI/EFI`
- ❌ 用 `osascript ... with administrator privileges` 反复提权
- ❌ 不经验证就宣称"已完成/已修好"

## S10. 故障快速索引（详细步骤见 `docs/04-常见问题排查.md`）

| 症状 | 优先检查 |
|---|---|
| 恢复系统卡 `deferred rematching count 3` | DVMT 未改成 64MB → S2 |
| F12 看不到 U 盘 | BIOS 三项 + U 盘是否 GPT/FAT32 + 关机插 U 盘再开机 |
| OpenCore 菜单空白/只有 Windows/空格没反应 | 按空格显示隐藏项；读 `docs/04` Q2 |
| 装完拔 U 盘进不去/BIOS 报错 | 内置盘 ESP 还没有 EFI → S6 |
| 没声音 | `verify-efi.sh` 查 SimpleHDA 条目与顺序；`docs/04` Q9 |
| 麦克风无输入 | IntelSSTDMIC + `-sstdmiclayout=5` + 冷启动；Q11 |
| 蓝牙打不开/日志刷 `Can't obtain vendorID and productID` | NVRAM 两个 Data 键 + `-btlfxallowanyaddr` + 冷启动；Q10 |
| 睡眠唤醒 Wi-Fi 不自动连/很慢 | `pmset` 参数 + "自动加入热点→永不"；Q12 |
| `diskutil mount disk0s1` 失败/uid 0 | 用 `sudo bash scripts/mount-efi.sh mount`，不要 osascript 反复提权；Q13 |
| 改完不生效 | 改到了仓库/U 盘那份额而机器从内置盘启动；Q14 |

## S11. Agent 结束报告模板（输出给用户时用）

完成任何阶段后，向用户报告至少包含：
1. **做到哪一步**：S 编号 + 结论（通过/失败在哪一步）
2. **改了什么**：文件/键/命令（以及备份存在哪里，用于回滚）
3. **验证证据**：执行了哪些 `scripts/*.sh` 命令，退出码与关键输出（如 `ok:true` / `FAIL=0`）
4. **剩余人工动作**（如有）：例如改 Wi-Fi 热点设置、重启确认
5. **未验证/风险**：明确列出没测过的东西，不要含糊说"全部完成"

---

## 附：常用命令速查

```bash
bash scripts/self-test.sh [--json]               # 仓库自检
bash scripts/verify-efi.sh [--json]              # EFI 完整性 + config 不变量 + manifest 一致性
bash scripts/verify-checksums.sh [--json]        # SHA256 校验
bash scripts/verify-usb.sh <USB_MOUNT> [--json]  # 启动 U 盘校验
bash scripts/check-status.sh [--json]            # 目标 Mac 体检
sudo bash scripts/mount-efi.sh mount|unmount     # 挂载/卸载内置盘 ESP（status 无需 sudo）
bash scripts/postinstall.sh                      # 后置配置一键（普通用户运行）
sudo bash scripts/set-power.sh                   # 仅应用睡眠参数
sudo bash scripts/disable-auto-update.sh         # 仅关闭自动更新
bash scripts/set-trackpad.sh                     # 仅应用触控板设置
```