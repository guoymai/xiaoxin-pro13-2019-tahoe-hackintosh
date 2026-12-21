#!/bin/bash
# check-status.sh —— 黑苹果一键体检（只读，不修改任何设置）
# 用法：
#   bash scripts/check-status.sh            # 人类可读
#   bash scripts/check-status.sh --json     # 输出 JSON（供 AI agent / 程序解析）
# 退出码：0 = 核心项无 FAIL（可能含 WARN）；1 = 存在 FAIL；2 = 环境错误（如非 macOS/缺 python3）
# 输出内容：系统版本 / boot-args / NVRAM / 已加载 kext / 显卡 / 声卡 / 麦克风 DSP / 蓝牙 / Wi-Fi / 电池 / 睡眠设置 / 触控板 / 自动更新
set -u
JSON=0
[ "${1:-}" = "--json" ] && JSON=1
[ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ] && { sed -n '2,9p' "$0"; exit 0; }
[ "$(uname -s)" = "Darwin" ] || { echo '{"ok":false,"error":"此脚本只能在 macOS 上运行"}'; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo '{"ok":false,"error":"python3 未安装"}'; exit 2; }
exec python3 - "$JSON" <<'PY'
import sys, os, json, subprocess, plistlib, re

json_mode = sys.argv[1] == '1'
def run(cmd):
    try:
        r = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=90)
        return r.stdout.strip()
    except Exception:
        return ''

checks = []
def add(cid, ok, detail, level='fail'):
    checks.append({'id': cid, 'status': 'ok' if ok else level, 'detail': detail})

# ---------- 系统 ----------
plat = {
    'product': run('sw_vers -productName'),
    'version': run('sw_vers -productVersion'),
    'build': run('sw_vers -buildVersion'),
    'kernel': run('uname -r'),
    'arch': run('uname -m'),
    'hw_model': run('sysctl -n hw.model'),
}
add('platform:macos26', plat['version'].startswith('26.'), f"macOS {plat['version']} ({plat['build']}) / hw.model={plat['hw_model']}")
add('platform:arch', plat['arch'] == 'x86_64', f"架构 {plat['arch']}")

# ---------- boot-args / NVRAM ----------
boot_args = run('nvram boot-args 2>/dev/null').split('boot-args', 1)[-1].strip()
toks = boot_args.split()
need = ['alcid=11', '-btlfxallowanyaddr', '-sstdmiclayout=5']
miss = [x for x in need if x not in toks]
add('boot_args:required', not miss, ('boot-args: ' + boot_args) if not miss else f'boot-args 缺少 {miss}; 当前: {boot_args}')
bad = [x for x in ('-v', 'debug=0x100') if x in toks]
add('boot_args:no_verbose', not bad, 'boot-args 不含跑码参数' if not bad else f'boot-args 含跑码参数 {bad}')
bt_nvram = {}
for k in ('bluetoothExternalDongleFailed', 'bluetoothInternalControllerInfo'):
    out = run(f'nvram {k} 2>/dev/null')
    bt_nvram[k] = ('present' if out.strip() else 'missing')
add('nvram:bluetooth_keys', all(v == 'present' for v in bt_nvram.values()), f'蓝牙 NVRAM 键: {bt_nvram}')
efi_mounted = os.path.isdir('/Volumes/EFI/EFI')

# ---------- kexts ----------
loaded_raw = run('kmutil showloaded --list-only 2>/dev/null || kextstat -l 2>/dev/null')
expected_kexts = ['as.vit9696.Lilu', 'cn.laobamac.SimpleHDA', 'com.labrouss.IntelSSTDMIC', 'as.vit9696.VirtualSMC',
                  'as.vit9696.WhateverGreen', 'as.vit9696.AppleALC', 'com.1revenger1.ECEnabler',
                  'as.acidanthera.BlueToolFixup', 'com.zxystd.AirportItlwm']
kexts = {k: (k.lower() in loaded_raw.lower()) for k in expected_kexts}
missing_k = [k for k, v in kexts.items() if not v]
add('kexts:loaded', not missing_k, '关键 kext 全部已加载' if not missing_k else f'未加载: {missing_k}')

# ---------- system_profiler 合并采样 ----------
sp = {}
try:
    raw = subprocess.run(['system_profiler', '-json', 'SPHardwareDataType', 'SPDisplaysDataType',
                          'SPAudioDataType', 'SPBluetoothDataType', 'SPAirPortDataType'],
                         capture_output=True, text=True, timeout=120).stdout
    sp = json.loads(raw) if raw.strip() else {}
except Exception as e:
    sp = {}

# 显卡/显示器
display = {'chipset': None, 'metal': None, 'vram': None, 'resolution': None, 'ui_looks_like': None}
for gpu in sp.get('SPDisplaysDataType', []) or []:
    if not isinstance(gpu, dict):
        continue
    display['chipset'] = gpu.get('_name') or gpu.get('sppci_model')
    display['vram'] = gpu.get('_spdisplays_vram') or gpu.get('spdisplays_vram')
    metal = gpu.get('spdisplays_mtlgpufamilysupport')
    if metal:
        display['metal'] = metal.replace('spdisplays_', '')
    for n in gpu.get('spdisplays_ndrvs', []) or []:
        if not isinstance(n, dict):
            continue
        if (n.get('spdisplays_main') in ('spdisplays_yes', 'Yes', True)) or display['resolution'] is None:
            display['resolution'] = n.get('_spdisplays_pixels') or n.get('spdisplays_pixelresolution') or n.get('_spdisplays_resolution')
            display['ui_looks_like'] = n.get('spdisplays_resolution') or n.get('_spdisplays_resolution')
add('display:gpu', bool(display['chipset']) and bool(display['metal']),
    f"GPU={display['chipset']} VRAM={display['vram']} Metal={display['metal']} 分辨率={display['resolution']}（UI 看起来像 {display['ui_looks_like']}）")

# 声卡
audio = {'devices': [], 'default_output': None, 'default_input': None}
for item in sp.get('SPAudioDataType', []) or []:
    if not isinstance(item, dict):
        continue
    for dev in item.get('_items', []) or []:
        if not isinstance(dev, dict):
            continue
        name = dev.get('_name')
        audio['devices'].append(name)
        if dev.get('coreaudio_default_audio_output_device') == 'spaudio_yes' or dev.get('coreaudio_default_audio_system_device') == 'spaudio_yes':
            audio['default_output'] = name
        if dev.get('coreaudio_default_audio_input_device') == 'spaudio_yes':
            audio['default_input'] = name
add('audio:output', audio['default_output'] is not None, f"默认输出={audio['default_output']}；设备={audio['devices']}")
add('audio:input', audio['default_input'] is not None, f"默认输入={audio['default_input']}", level='warn')

# 麦克风 DSP
ioreg = run('ioreg -l 2>/dev/null')
def grab(key):
    m = re.search(r'"%s"\s*=\s*"?([^"\n]+)"?' % re.escape(key), ioreg)
    return m.group(1).strip() if m else None
mic_dsp = {'DspAlive': grab('DspAlive'), 'EngineClass': grab('EngineClass'), 'LastError': grab('LastError')}
dsp_ok = str(mic_dsp['DspAlive']).lower() in ('yes', '1') and 'OK' in str(mic_dsp['LastError'] or '')
add('mic:IntelSSTDMIC_dsp', dsp_ok, f"DspAlive={mic_dsp['DspAlive']} EngineClass={mic_dsp['EngineClass']} LastError={mic_dsp['LastError']}", level='warn')

# 蓝牙
bluetooth = {'state': None, 'chipset': None, 'firmware': None, 'address': None}
for item in sp.get('SPBluetoothDataType', []) or []:
    if not isinstance(item, dict):
        continue
    cp = item.get('controller_properties') or {}
    if cp:
        bluetooth = {
            'state': cp.get('controller_state'),
            'chipset': cp.get('controller_chipset'),
            'firmware': cp.get('controller_firmwareVersion'),
            'address': cp.get('controller_address'),
        }
bt_ok = (bluetooth.get('state') == 'attrib_on' and bluetooth.get('chipset') == 'THIRD_PARTY_DONGLE')
add('bluetooth:controller', bt_ok, f"State={bluetooth['state']} Chipset={bluetooth['chipset']} Firmware={bluetooth['firmware']}", level='warn')

# Wi-Fi
wifi = {'status': None, 'current_network': None, 'phy_mode': None, 'channel': None, 'rate': None, 'security': None}
for item in sp.get('SPAirPortDataType', []) or []:
    if not isinstance(item, dict):
        continue
    for iface in item.get('spairport_airport_interfaces', []) or []:
        if not isinstance(iface, dict):
            continue
        wifi['status'] = iface.get('spairport_status_information') or wifi['status']
        cur = iface.get('spairport_current_network_information')
        if isinstance(cur, dict):
            wifi['current_network'] = cur.get('_name')
            wifi['phy_mode'] = cur.get('spairport_network_phymode')
            wifi['channel'] = cur.get('spairport_network_channel')
            wifi['rate'] = cur.get('spairport_network_rate')
            wifi['security'] = cur.get('spairport_security_mode')
wifi_ok = wifi['status'] in ('spairport_status_connected', 'attrib_on', 'connected') or bool(wifi['current_network'])
add('wifi:connected', wifi_ok, f"status={wifi['status']} network={wifi['current_network']} PHY={wifi['phy_mode']} 信道={wifi['channel']} 速率={wifi['rate']}", level='warn')

# ---------- 电池 / 电源 ----------
batt = run('pmset -g batt 2>/dev/null')
battery = {'raw': batt}

# pmset 解析
pmset = {'Battery': {}, 'AC': {}}
section = None
for line in run('pmset -g custom 2>/dev/null').splitlines():
    s = line.strip()
    if s.startswith('Battery Power'):
        section = 'Battery'; continue
    if s.startswith('AC Power'):
        section = 'AC'; continue
    if section and s:
        parts = s.split()
        if len(parts) >= 2:
            try:
                pmset[section][parts[0]] = int(parts[1])
            except ValueError:
                pmset[section][parts[0]] = parts[1]
# 只校验本机 pmset 实际暴露的键（不同机型 autopoweroff/womp/acwake 等可能不出现）
want_zero = {'hibernatemode': 0, 'standby': 0, 'autopoweroff': 0, 'powernap': 0, 'proximitywake': 0, 'womp': 0, 'tcpkeepalive': 0, 'acwake': 0}
want_per = {'Battery': {'sleep': 10, 'displaysleep': 5, 'disksleep': 10},
            'AC': {'sleep': 20, 'displaysleep': 10, 'disksleep': 10}}
sleep_bad = []
for sec in ('Battery', 'AC'):
    for k, v in want_zero.items():
        if k in pmset[sec] and pmset[sec][k] != v:
            sleep_bad.append(f'{sec}.{k}={pmset[sec][k]}（期望 {v}）')
    for k, v in want_per[sec].items():
        if pmset[sec].get(k) != v:
            sleep_bad.append(f'{sec}.{k}={pmset[sec].get(k)}（期望 {v}）')
add('power:sleep_settings', not sleep_bad, '睡眠参数符合建议（hibernatemode/standby/... 为 0，电池 10/5，电源 20/10）' if not sleep_bad else '与建议值不同: ' + ', '.join(sleep_bad) + '（可运行 sudo bash scripts/set-power.sh）', level='warn')

# ---------- 触控板 ----------
def dread(domain, key):
    out = run(f'defaults read {domain} {key} 2>/dev/null')
    return out if out != '' else None
tp = {}
for d, short in (('com.apple.AppleMultitouchTrackpad', 'usb'), ('com.apple.driver.AppleBluetoothMultitouch.trackpad', 'bt')):
    tp[short] = {
        'Clicking': dread(d, 'Clicking'),
        'TrackpadThreeFingerDrag': dread(d, 'TrackpadThreeFingerDrag'),
        'TrackpadThreeFingerHorizSwipeGesture': dread(d, 'TrackpadThreeFingerHorizSwipeGesture'),
        'TrackpadThreeFingerVertSwipeGesture': dread(d, 'TrackpadThreeFingerVertSwipeGesture'),
    }
tp_ok = tp['usb']['Clicking'] in ('1', 'true') and tp['usb']['TrackpadThreeFingerDrag'] in ('1', 'true')
add('trackpad:defaults', tp_ok, '轻点来点按 + 三指拖移已开启' if tp_ok else '触控板偏好未完全设置（可运行 bash scripts/set-trackpad.sh）', level='warn')

# ---------- 自动更新 ----------
su = {}
try:
    with open('/Library/Preferences/com.apple.SoftwareUpdate.plist', 'rb') as f:
        raw = plistlib.load(f)
    su = {k: raw.get(k) for k in ('AutomaticCheckEnabled', 'AutomaticDownload', 'AutomaticallyInstallMacOSUpdates', 'CriticalUpdateInstall', 'ConfigDataInstall')}
except Exception as e:
    su = {'error': str(e)}
su_bad = [k for k in ('AutomaticCheckEnabled', 'AutomaticDownload', 'AutomaticallyInstallMacOSUpdates', 'CriticalUpdateInstall', 'ConfigDataInstall') if k in su and su[k]]
add('softwareupdate:auto_off', not su_bad, '自动更新相关键均为 false' if not su_bad else f'仍为 true: {su_bad}', level='warn')

fails = [c for c in checks if c['status'] == 'fail']
warns = [c for c in checks if c['status'] == 'warn']
ok = not fails
out = {
    'ok': ok, 'fail': len(fails), 'warn': len(warns),
    'platform': plat, 'boot_args': boot_args, 'nvram': bt_nvram, 'efi_mounted': efi_mounted,
    'kexts': kexts, 'display': display, 'audio': audio, 'mic_dsp': mic_dsp,
    'bluetooth': bluetooth, 'wifi': wifi, 'battery': battery, 'pmset': pmset,
    'trackpad': tp, 'softwareupdate': su, 'checks': checks,
}

if json_mode:
    print(json.dumps(out, ensure_ascii=False, indent=2))
else:
    def line(t): print(f'\n\033[1m== {t} ==\033[0m')
    line('系统'); print(f"  · {plat['product']} {plat['version']} ({plat['build']})  {plat['arch']}  kernel {plat['kernel']}  hw.model={plat['hw_model']}")
    line('引导参数 / NVRAM'); print(f'  · boot-args: {boot_args}'); print(f"  · 蓝牙 NVRAM 键: {bt_nvram}")
    print(f"  · 内置盘 EFI: {'已挂载 /Volumes/EFI' if efi_mounted else '未挂载（正常；要修改运行 sudo bash scripts/mount-efi.sh mount）'}")
    line('关键 kext'); [print(f"  {'✓' if v else '✗'} {k}") for k, v in kexts.items()]
    line('显卡 / 显示器'); print(f"  · {display}")
    line('声卡'); print(f"  · 默认输出: {audio['default_output']} | 默认输入: {audio['default_input']} | 设备: {audio['devices']}")
    line('麦克风 DSP'); print(f"  · {mic_dsp}")
    line('蓝牙'); print(f"  · {bluetooth}")
    line('Wi-Fi'); print(f"  · {wifi}")
    line('电池'); print('  · ' + ' | '.join(batt.splitlines()))
    line('睡眠设置'); [print(f'  [{sec}] ' + ' '.join(f'{k}={pmset[sec].get(k)}' for k in ('hibernatemode', 'standby', 'autopoweroff', 'powernap', 'proximitywake', 'womp', 'sleep', 'displaysleep', 'disksleep'))) for sec in ('Battery', 'AC')]
    line('触控板'); print(f"  · {tp['usb']}")
    line('自动更新'); print(f'  · {su}')
    line('检查结果')
    for c in checks:
        mark = {'ok': '\033[32m✓\033[0m', 'warn': '\033[33m!\033[0m', 'fail': '\033[31m✗\033[0m'}[c['status']]
        print(f'  {mark} [{c["status"].upper()}] {c["id"]}: {c["detail"]}')
    print(f"\n== 总结: FAIL={len(fails)} WARN={len(warns)} -> {'核心功能正常 ✓' if ok else '存在 FAIL，请查看上方'}")
sys.exit(0 if ok else 1)
PY