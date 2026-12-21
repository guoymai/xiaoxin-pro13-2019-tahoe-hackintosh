#!/bin/bash
# verify-usb.sh —— 校验制作好的 macOS 启动 U 盘（只读）
# 用法：bash scripts/verify-usb.sh /Volumes/你的U盘 [--json]
# 检查内容：EFI/BOOT/BOOTx64.efi、EFI/OC/OpenCore.efi、config.plist 可解析、Kexts 数量、
#           com.apple.recovery.boot/BaseSystem.dmg 与 BaseSystem.chunklist（Tahoe 140-93589 时大小为 960530321 / 3604）
# 退出码：0 = 无 FAIL；1 = 存在 FAIL；2 = 用法错误
set -u
MOUNT="${1:-}"
JSON=0
[ "${2:-}" = "--json" ] && JSON=1
[ -z "$MOUNT" ] || [ "$MOUNT" = "-h" ] || [ "$MOUNT" = "--help" ] && { sed -n '2,8p' "$0"; exit 2; }
[ -d "$MOUNT" ] || { echo "目录不存在: $MOUNT"; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo '{"ok":false,"error":"python3 未安装"}'; exit 2; }

exec python3 - "$MOUNT" "$JSON" <<'PY'
import sys, os, json, plistlib
mount, json_mode = sys.argv[1], sys.argv[2] == '1'
checks = []
def add(cid, ok, detail, level='fail'):
    checks.append({'id': cid, 'status': 'ok' if ok else level, 'detail': detail})

required = ['EFI/BOOT/BOOTx64.efi', 'EFI/OC/OpenCore.efi', 'EFI/OC/config.plist',
            'com.apple.recovery.boot/BaseSystem.dmg', 'com.apple.recovery.boot/BaseSystem.chunklist']
for rel in required:
    p = os.path.join(mount, rel)
    if os.path.isfile(p):
        add('exists:' + rel, True, f'{rel} 存在（{os.path.getsize(p)} 字节）')
    else:
        add('exists:' + rel, False, f'缺少 {rel}')

dmg = os.path.join(mount, 'com.apple.recovery.boot/BaseSystem.dmg')
chunk = os.path.join(mount, 'com.apple.recovery.boot/BaseSystem.chunklist')
if os.path.isfile(dmg):
    sz = os.path.getsize(dmg)
    exact = sz == 960530321
    add('recovery:dmg_size', exact,
        f'BaseSystem.dmg {sz} 字节' + ('（与 Tahoe 140-93589 一致）' if exact else '（与 Tahoe 140-93589 的 960,530,321 字节不同；若是其它系统版本/产品号可忽略，但需确认下载完整）'),
        level='fail' if sz < 900_000_000 else 'warn')
if os.path.isfile(chunk):
    sz = os.path.getsize(chunk)
    add('recovery:chunklist_size', sz == 3604, f'BaseSystem.chunklist {sz} 字节（期望 3604）', level='warn')

cfg_path = os.path.join(mount, 'EFI/OC/config.plist')
if os.path.isfile(cfg_path):
    try:
        cfg = plistlib.load(open(cfg_path, 'rb'))
        add('config:parse', True, 'U 盘 config.plist 可解析')
        nv = cfg['NVRAM']['Add'].get('7C436110-AB2A-4BBB-A880-FE41995C9F82', {})
        ba = nv.get('boot-args', '')
        need = ['alcid=11', '-btlfxallowanyaddr', '-sstdmiclayout=5']
        miss = [x for x in need if x not in ba.split()]
        add('config:boot_args', not miss, ('boot-args: ' + ba) if not miss else f'boot-args 缺少 {miss}')
        names = [e['BundlePath'] for e in cfg['Kernel']['Add'] if e.get('Enabled')]
        add('config:kext_order', names[:3] == ['Lilu.kext', 'SimpleHDA.kext', 'IntelSSTDMIC.kext'], 'Kernel.Add 前三位: ' + ' -> '.join(names[:3]))
        sp = cfg['Misc']['Boot'].get('ShowPicker')
        add('config:showpicker', sp is True, f'ShowPicker={sp}（安装阶段应为 true 才能在菜单里选恢复项；装完改 false 直接进系统）', level='warn')
    except Exception as e:
        add('config:parse', False, f'U 盘 config.plist 无法解析: {e}')
kext_dir = os.path.join(mount, 'EFI/OC/Kexts')
kn = len([f for f in os.listdir(kext_dir) if f.endswith('.kext')]) if os.path.isdir(kext_dir) else 0
add('efi:kexts_count', kn >= 20, f'U 盘 EFI/OC/Kexts 共 {kn} 个 bundle（期望 20）')

fails = [c for c in checks if c['status'] == 'fail']
warns = [c for c in checks if c['status'] == 'warn']
ok = not fails
if json_mode:
    print(json.dumps({'ok': ok, 'mount': mount, 'fail': len(fails), 'warn': len(warns), 'checks': checks}, ensure_ascii=False, indent=2))
else:
    print(f'== 校验启动 U 盘: {mount}')
    for c in checks:
        tag = {'ok': '[OK]  ', 'warn': '[WARN]', 'fail': '[FAIL]'}[c['status']]
        print(f'  {tag} {c["detail"]}')
    print(f'== 结果: FAIL={len(fails)} WARN={len(warns)} -> ' + ('U 盘可用 ✓' if ok else 'U 盘存在问题'))
sys.exit(0 if ok else 1)
PY