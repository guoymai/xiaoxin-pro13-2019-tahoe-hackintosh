#!/bin/bash
# verify-efi.sh —— 校验仓库 EFI 的完整性、config 不变量与 manifest 一致性（只读）
# 用法：
#   bash scripts/verify-efi.sh                 # 人类可读
#   bash scripts/verify-efi.sh --json          # 输出 JSON（供 AI agent / 程序解析）
#   bash scripts/verify-efi.sh [--json] <仓库根目录>
# 退出码：0 = 无 FAIL（可含 WARN）；1 = 存在 FAIL；2 = 用法/环境错误
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JSON=0
for a in "$@"; do
  case "$a" in
    --json) JSON=1 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) [ -d "$a" ] && ROOT="$(cd "$a" && pwd)" || { echo "未知参数或目录不存在: $a" >&2; exit 2; } ;;
  esac
done
command -v python3 >/dev/null 2>&1 || { echo '{"ok":false,"error":"python3 未安装"}' ; exit 2; }
exec python3 - "$ROOT" "$JSON" <<'PY'
import sys, os, plistlib, json

root, json_mode = sys.argv[1], sys.argv[2] == '1'
efi = os.path.join(root, 'EFI')
checks = []
def add(cid, ok, detail, level='fail'):
    checks.append({'id': cid, 'status': 'ok' if ok else level, 'detail': detail})

if not os.path.isdir(efi):
    out = {'ok': False, 'fail': 1, 'warn': 0, 'error': 'EFI 目录不存在: ' + efi, 'checks': []}
    print(json.dumps(out, ensure_ascii=False, indent=2) if json_mode else '找不到 EFI 目录: ' + efi)
    sys.exit(1)

for rel in ['BOOT/BOOTx64.efi', 'OC/OpenCore.efi', 'OC/config.plist',
            'OC/Drivers/OpenHfsPlus.efi', 'OC/Drivers/OpenRuntime.efi', 'OC/Drivers/OpenCanopy.efi',
            'OC/Tools/OpenShell.efi']:
    p = os.path.join(efi, rel)
    add('exists:' + rel, os.path.isfile(p), ('存在 ' if os.path.isfile(p) else '缺少 ') + rel)

acpi_dir = os.path.join(efi, 'OC/ACPI'); kexts_dir = os.path.join(efi, 'OC/Kexts')
acpi_n = len([f for f in os.listdir(acpi_dir) if f.endswith('.aml')]) if os.path.isdir(acpi_dir) else 0
kext_n = len([f for f in os.listdir(kexts_dir) if f.endswith('.kext')]) if os.path.isdir(kexts_dir) else 0
add('count:acpi', acpi_n >= 16, f'ACPI 共 {acpi_n} 个 .aml（期望 >= 16）')
add('count:kexts', kext_n >= 20, f'Kexts 共 {kext_n} 个 bundle（期望 >= 20）')
add('exists:resources', os.path.isdir(os.path.join(efi, 'OC/Resources/Image')), 'OC/Resources/Image 主题目录')

cfg = None
try:
    cfg = plistlib.load(open(os.path.join(efi, 'OC/config.plist'), 'rb'))
    add('config:parse', True, 'config.plist 可解析')
except Exception as e:
    add('config:parse', False, f'config.plist 无法解析: {e}')

if cfg:
    ref_missing = []
    for a in cfg['ACPI']['Add']:
        if a.get('Enabled') and not os.path.exists(os.path.join(acpi_dir, a['Path'])):
            ref_missing.append('ACPI:' + a['Path'])
    for d in cfg['UEFI']['Drivers']:
        if d.get('Enabled') and not os.path.exists(os.path.join(efi, 'OC/Drivers', d['Path'])):
            ref_missing.append('Driver:' + d['Path'])
    kadd = [e for e in cfg['Kernel']['Add'] if e.get('Enabled')]
    for e in kadd:
        bp = os.path.join(kexts_dir, e['BundlePath'])
        if not os.path.isdir(bp):
            ref_missing.append('Kext:' + e['BundlePath']); continue
        if e.get('ExecutablePath') and not os.path.isfile(os.path.join(bp, e['ExecutablePath'])):
            ref_missing.append('KextExe:' + e['BundlePath'])
        if e.get('PlistPath') and not os.path.isfile(os.path.join(bp, e['PlistPath'])):
            ref_missing.append('KextPlist:' + e['BundlePath'])
    add('config:refs', not ref_missing,
        'config 引用的 ACPI/Drivers/Kexts 文件全部存在' if not ref_missing else '缺失: ' + ', '.join(ref_missing))

    names = [e['BundlePath'] for e in kadd]
    expect3 = ['Lilu.kext', 'SimpleHDA.kext', 'IntelSSTDMIC.kext']
    add('config:kext_order', names[:3] == expect3,
        'Kernel.Add 前三位: ' + ' -> '.join(names[:3]) + ('' if names[:3] == expect3 else '（期望 Lilu -> SimpleHDA -> IntelSSTDMIC）'))

    nv = cfg['NVRAM']['Add'].get('7C436110-AB2A-4BBB-A880-FE41995C9F82', {})
    ba = nv.get('boot-args', ''); toks = ba.split()
    need = ['alcid=11', '-btlfxallowanyaddr', '-sstdmiclayout=5']
    miss = [x for x in need if x not in toks]
    add('config:boot_args', not miss, ('boot-args: ' + ba) if not miss else f'boot-args 缺少 {miss}; 当前: {ba}')
    bad = [x for x in ('-v', 'debug=0x100') if x in toks]
    add('config:no_verbose', not bad, 'boot-args 不含跑码参数' if not bad else f'boot-args 仍含 {bad}')

    for k, want in (('bluetoothExternalDongleFailed', '00'),
                    ('bluetoothInternalControllerInfo', '0000000000000000000000000000')):
        v = nv.get(k)
        ok = isinstance(v, bytes) and v.hex() == want
        add('config:nvram:' + k, ok,
            f'{k} = {v.hex() if isinstance(v, bytes) else type(v).__name__}（期望 Data {want}）')
    dele = cfg['NVRAM'].get('Delete', {}).get('7C436110-AB2A-4BBB-A880-FE41995C9F82', [])
    need_del = ['boot-args', 'bluetoothExternalDongleFailed', 'bluetoothInternalControllerInfo']
    add('config:nvram_delete', all(k in dele for k in need_del),
        'NVRAM.Delete 已包含 boot-args 与两个蓝牙键' if all(k in dele for k in need_del) else f'NVRAM.Delete 缺少: {[k for k in need_del if k not in dele]}')

    quirks_k = cfg['Kernel']['Quirks']
    ok = quirks_k.get('CustomSMBIOSGuid') and quirks_k.get('DisableLinkeditJettison')
    add('config:quirks', bool(ok), 'Kernel.Quirks 含 CustomSMBIOSGuid + DisableLinkeditJettison')

    g = cfg['PlatformInfo']['Generic']
    serial = g.get('SystemSerialNumber', '')
    uuid = g.get('SystemUUID', '').replace('-', '')
    placeholder = ('X' in serial) or (not serial) or (set(uuid) == {'0'})
    add('config:smbios', not placeholder,
        'SMBIOS 三码已填写（序列号 ' + serial[:4] + '…）' if not placeholder
        else 'SMBIOS 三码为占位值（公开仓库正常）；上机前请用 GenSMBIOS 为 MacBookPro16,2 生成三码填入 PlatformInfo→Generic',
        level='warn')

    # 与 manifest/project.json 的不变量比对（防止仓库内 config 与规格漂移）
    mpath = os.path.join(root, 'manifest/project.json')
    if os.path.isfile(mpath):
        try:
            m = json.load(open(mpath))
            inv = m.get('config_invariants', {})
            drift = []
            if inv.get('boot_args') and ba.split() != inv['boot_args']:
                drift.append('boot_args 与 manifest 不一致')
            if inv.get('kernel_add_enabled_count') is not None and len(kadd) != inv['kernel_add_enabled_count']:
                drift.append(f"Kernel.Add 启用数 {len(kadd)} != manifest {inv['kernel_add_enabled_count']}")
            mb = inv.get('misc_boot', {})
            for k, v in mb.items():
                if cfg['Misc']['Boot'].get(k) != v:
                    drift.append(f'Misc.Boot.{k}={cfg["Misc"]["Boot"].get(k)!r} != manifest {v!r}')
            ms = inv.get('misc_security', {})
            for k, v in ms.items():
                if cfg['Misc']['Security'].get(k) != v:
                    drift.append(f'Misc.Security.{k}={cfg["Misc"]["Security"].get(k)!r} != manifest {v!r}')
            add('manifest:consistency', not drift,
                'config 与 manifest/project.json 不变量一致' if not drift else '；'.join(drift), level='warn')
        except Exception as e:
            add('manifest:consistency', False, f'无法读取 manifest: {e}', level='warn')
    else:
        add('manifest:exists', False, '缺少 manifest/project.json', level='warn')

# 权限检查
badperm = []
for dp, dns, fns in os.walk(efi):
    for d in dns:
        p = os.path.join(dp, d)
        if (os.stat(p).st_mode & 0o777) != 0o755: badperm.append(os.path.relpath(p, root))
    for f in fns:
        p = os.path.join(dp, f)
        if (os.stat(p).st_mode & 0o777) != 0o644: badperm.append(os.path.relpath(p, root))
    if len(badperm) > 5: break
add('efi:permissions', not badperm,
    'EFI 文件权限规范（目录 755 / 文件 644）' if not badperm else '权限不规范（示例）: ' + ', '.join(badperm[:5]) + '；修复：find EFI -type d -exec chmod 755 {} +; find EFI -type f -exec chmod 644 {} +')

fails = [c for c in checks if c['status'] == 'fail']
warns = [c for c in checks if c['status'] == 'warn']
ok = not fails

if json_mode:
    print(json.dumps({'ok': ok, 'root': root, 'fail': len(fails), 'warn': len(warns), 'checks': checks}, ensure_ascii=False, indent=2))
else:
    print(f'== 校验 EFI: {efi}')
    for c in checks:
        tag = {'ok': '[OK]  ', 'warn': '[WARN]', 'fail': '[FAIL]'}[c['status']]
        print(f'  {tag} {c["detail"]}')
    print(f'== 结果: FAIL={len(fails)} WARN={len(warns)}')
    print('EFI 校验通过 ✓' if ok else 'EFI 存在问题，见上方 [FAIL]')
sys.exit(0 if ok else 1)
PY