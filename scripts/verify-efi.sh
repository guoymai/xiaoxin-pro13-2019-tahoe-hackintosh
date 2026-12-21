#!/bin/bash
# verify-efi.sh —— 校验本仓库 EFI 目录的完整性（只读，不修改任何东西）
# 用法：bash scripts/verify-efi.sh [仓库根目录]
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ $# -ge 1 ] && ROOT="$1"
EFI="$ROOT/EFI"
CONFIG="$EFI/OC/config.plist"
fail=0; warn=0
ok()   { printf '  [OK]   %s\n' "$1"; }
bad()  { printf '  [FAIL] %s\n' "$1"; fail=$((fail+1)); }
note() { printf '  [WARN] %s\n' "$1"; warn=$((warn+1)); }

echo "== 校验 EFI: $EFI"
[ -d "$EFI" ] || { echo "找不到 EFI 目录"; exit 1; }

for f in \
  "BOOT/BOOTx64.efi" "OC/OpenCore.efi" "OC/config.plist" \
  "OC/Drivers/OpenHfsPlus.efi" "OC/Drivers/OpenRuntime.efi" "OC/Drivers/OpenCanopy.efi" \
  "OC/Tools/OpenShell.efi"; do
  [ -f "$EFI/$f" ] && ok "存在 $f" || bad "缺少 $f"
done

echo "== ACPI / Kexts / Resources"
acpi_n=$(find "$EFI/OC/ACPI" -name '*.aml' 2>/dev/null | wc -l | tr -d ' ')
kext_n=$(find "$EFI/OC/Kexts" -maxdepth 1 -name '*.kext' 2>/dev/null | wc -l | tr -d ' ')
[ "$acpi_n" -ge 16 ] && ok "ACPI 共 $acpi_n 个 .aml" || bad "ACPI 只有 $acpi_n 个（期望 16）"
[ "$kext_n" -ge 20 ] && ok "Kexts 共 $kext_n 个 bundle" || bad "Kexts 只有 $kext_n 个（期望 20）"
[ -d "$EFI/OC/Resources/Image" ] && ok "OpenCanopy Resources 存在" || bad "缺少 OC/Resources/Image（主题会把 picker 显示成文字）"
# 检查 config 中引用的 kext / acpi / driver 都真实存在
if command -v python3 >/dev/null 2>&1; then
  python3 - "$EFI" <<'PY'
import plistlib, sys, os
efi = sys.argv[1]; cfg = os.path.join(efi, 'OC/config.plist')
try:
    p = plistlib.load(open(cfg, 'rb'))
except Exception as e:
    print('  [FAIL] config.plist 无法解析:', e); sys.exit(1)
print('  [OK]   config.plist 可解析')
missing = 0
for a in p['ACPI']['Add']:
    if a.get('Enabled') and not os.path.exists(os.path.join(efi, 'OC/ACPI', a['Path'])):
        print('  [FAIL] ACPI 缺失', a['Path']); missing += 1
for d in p['UEFI']['Drivers']:
    if d.get('Enabled') and not os.path.exists(os.path.join(efi, 'OC/Drivers', d['Path'])):
        print('  [FAIL] Driver 缺失', d['Path']); missing += 1
kadd = [e for e in p['Kernel']['Add'] if e.get('Enabled')]
names = [e['BundlePath'] for e in kadd]
for e in kadd:
    bp = os.path.join(efi, 'OC/Kexts', e['BundlePath'])
    if not os.path.isdir(bp):
        print('  [FAIL] Kext 缺失', e['BundlePath']); missing += 1
        continue
    exe = e.get('ExecutablePath') or ''
    if exe and not os.path.isfile(os.path.join(bp, exe)):
        print('  [FAIL] Kext 可执行文件缺失', e['BundlePath'], exe); missing += 1
    pl = e.get('PlistPath') or ''
    if pl and not os.path.isfile(os.path.join(bp, pl)):
        print('  [FAIL] Kext Info.plist 缺失', e['BundlePath']); missing += 1
if missing == 0: print('  [OK]   config 引用的 ACPI/Drivers/Kexts 文件全部存在')
# 顺序检查
order_expect = ['Lilu.kext', 'SimpleHDA.kext', 'IntelSSTDMIC.kext']
head3 = names[:3]
if head3 == order_expect: print('  [OK]   Kernel.Add 前三位顺序正确:', ' → '.join(head3))
else: print('  [WARN] Kernel.Add 前三位为', head3, '（期望 Lilu → SimpleHDA → IntelSSTDMIC）')
# boot-args
nv = p['NVRAM']['Add'].get('7C436110-AB2A-4BBB-A880-FE41995C9F82', {})
ba = nv.get('boot-args', '')
need = ['alcid=11', '-btlfxallowanyaddr', '-sstdmiclayout=5']
miss = [x for x in need if x not in ba.split()]
if miss: print('  [FAIL] boot-args 缺少:', ' '.join(miss), '| 当前:', ba)
else: print('  [OK]   boot-args 关键参数齐全:', ba)
if '-v' in ba.split() or 'debug=0x100' in ba.split(): print('  [WARN] boot-args 仍含跑码参数 -v/debug=0x100')
for k in ('bluetoothExternalDongleFailed', 'bluetoothInternalControllerInfo'):
    if k in nv and isinstance(nv[k], bytes): print('  [OK]   NVRAM 蓝牙键值存在:', k, '=', nv[k].hex())
    else: print('  [FAIL] NVRAM 缺少 Data 类型键值:', k)
# 三码占位检查
g = p['PlatformInfo']['Generic']
serial = g.get('SystemSerialNumber', '')
if 'X' in serial or not serial or set(g.get('SystemUUID', '').replace('-', '')) == {'0'}:
    print('  [WARN] SMBIOS 三码是占位值（公开仓库版本正常）。上机前请用 GenSMBIOS 生成 MacBookPro16,2 三码填入 PlatformInfo→Generic')
else:
    print('  [OK]   SMBIOS 三码已填写（序列号', serial[:4] + '…' + '）')
sys.exit(0 if missing == 0 else 2)
PY
  rc=$?
  [ $rc -eq 0 ] || fail=$((fail+1))
else
  note "没有 python3，跳过 config 引用检查"
fi

echo "== 权限"
badperm=$(find "$EFI" \( -type d ! -perm -755 \) -o \( -type f ! -perm -644 \) | head -5)
[ -z "$badperm" ] && ok "文件权限正常（目录 755 / 文件 644）" || note "有权限不规范的文件，建议：find EFI -type d -exec chmod 755 {} +; find EFI -type f -exec chmod 644 {} +"

echo "== 结果：FAIL=$fail（另有 [WARN] 见上方）"
[ $fail -eq 0 ] && echo "EFI 校验通过 ✓" || { echo "EFI 存在问题，见上方 [FAIL]"; exit 1; }