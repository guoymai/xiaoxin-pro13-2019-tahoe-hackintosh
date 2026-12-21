# config-history —— 最终 config 的演进快照

> 所有文件都已**脱敏**：`PlatformInfo → Generic` 的 `SystemSerialNumber / MLB / SystemUUID / ROM` 统一替换为占位值，除此之外与当天真实文件一致。
> 用途：回溯每一项修复到底改了 config 的哪些键；新机器想"只做某一步"时，可以直接对照本表。
> 对比方式：`diff <(plutil -convert xml1 -o - 旧.plist) <(plutil -convert xml1 -o - 新.plist)`

| # | 文件 | 相对上一阶段的改动 | 关键状态 |
|---|---|---|---|
| 0 | `config.plist_加SimpleHDA前_备份.plist` | **基线**：系统刚装好、尚未修复任何项时的 config | Kernel.Add 启用 22 条；`ShowPicker=true`；boot-args 含 `debug=0x100 -v`；无 SimpleHDA、无蓝牙 NVRAM 键、无 IntelSSTDMIC |
| 1 | `config.plist_含SimpleHDA_备份.plist`<br>（内容同 `config.plist_加蓝牙NVRAM前_备份.plist`） | 声音修复：`Kernel.Add` 索引 1 加入 `SimpleHDA.kext`（`MinKernel=25.0.0`，紧跟 Lilu） | Kernel.Add 启用 23 条；配合 AppleALC 1.9.8 + `alcid=11` + `DisableLinkeditJettison=true` |
| 2 | `config.plist_含SimpleHDA和蓝牙NVRAM_备份.plist`<br>（内容同 `config.plist_加IntelSSTDMIC前_备份.plist`） | 蓝牙修复：`NVRAM→Add→7C436110-...` 加 `bluetoothExternalDongleFailed=Data 00`、`bluetoothInternalControllerInfo=Data 14×00`；`NVRAM→Delete` 同 GUID 加这两个键；boot-args 追加 `-btlfxallowanyaddr` | 需冷启动生效 |
| 3 | `config.plist_含SimpleHDA蓝牙NVRAM和IntelSSTDMIC_备份.plist`<br>（内容同 `config.plist_去跑码前_备份.plist`） | 麦克风修复：`Kernel.Add` 索引 2 加入 `IntelSSTDMIC.kext`；boot-args 追加 `-sstdmiclayout=5` | Kernel.Add 启用 24 条（最终顺序）；需冷启动 |
| 4 | `config.plist_改直接启动前_备份.plist` | 去跑码：boot-args 去掉 `debug=0x100 -v` | 已是最终 boot-args（不含 `-v`） |
| 5 | `config.plist_最终版_备份.plist`<br>（内容同 `config.plist_最终版.plist`，也同 `EFI/OC/config.plist`） | 直接启动：`Misc→Boot→ShowPicker=false`（Timeout=0、HideAuxiliary=true、PickerMode=External、Variant=`Acidanthera\Own`） | **最终版**，已验证不插 U 盘直接进 macOS |

> 注：文件名里的"备份"是当天改 config 前留的备份，因此 `xxx前_备份` 表示改动**之前**的状态；看表时按 # 顺序理解即可。