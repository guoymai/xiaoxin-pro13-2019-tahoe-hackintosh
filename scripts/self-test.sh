#!/bin/bash
# self-test.sh —— 仓库自检：脚本语法 / manifest JSON / 校验和 / EFI 不变量 / 敏感信息泄露 / 文档入口
# 用法：bash scripts/self-test.sh [--json]
# 退出码：0 = 全部通过（可含 WARN）；1 = 有 FAIL
set -u
JSON=0
[ "${1:-}" = "--json" ] && JSON=1
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2
command -v python3 >/dev/null 2>&1 || { echo '{"ok":false,"error":"python3 未安装"}'; exit 2; }
TMP="$(mktemp -t selftest.XXXXXX)"; trap 'rm -f "$TMP"' EXIT
fail=0; warn=0
record() { # record <status ok|warn|fail> <id> <detail>
  printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$TMP"
  [ "$1" = fail ] && fail=$((fail+1))
  [ "$1" = warn ] && warn=$((warn+1))
  if [ "$JSON" -eq 0 ]; then
    printf '  %s [%s] %s: %s\n' "$([ "$1" = ok ] && echo '✓' || ([ "$1" = warn ] && echo '!' || echo '✗'))" "$(echo "$1" | tr a-z A-Z)" "$2" "$3"
  fi
  return 0
}
[ "$JSON" -eq 0 ] && echo "== 仓库自检: $ROOT"

# 1) 脚本语法与执行位
syn_bad=""; perm_bad=""
for f in scripts/*.sh; do
  bash -n "$f" 2>/dev/null || syn_bad="$syn_bad $f"
  [ -x "$f" ] || perm_bad="$perm_bad $f"
done
[ -z "$syn_bad" ] && record ok 'scripts:syntax' '全部脚本 bash -n 语法通过' || record fail 'scripts:syntax' "语法错误:$syn_bad"
[ -z "$perm_bad" ] && record ok 'scripts:executable' '全部脚本可执行' || record fail 'scripts:executable' "缺少执行位:${perm_bad}（chmod +x scripts/*.sh）"

# 2) manifest JSON
if python3 -m json.tool manifest/project.json >/dev/null 2>&1; then
  record ok 'manifest:json' 'manifest/project.json 是合法 JSON'
else
  record fail 'manifest:json' 'manifest/project.json 解析失败'
fi

# 3) 校验和
COUT="$(bash scripts/verify-checksums.sh 2>&1)"; crc=$?
if [ $crc -eq 0 ]; then record ok 'checksums' "manifest/SHA256SUMS 全部一致（$(head -1 <<<"$COUT" | sed 's/.*共 //; s/ .*//') 个文件）"
else record fail 'checksums' "校验和失败: $(printf '%s' "$COUT" | head -3)"; fi

# 4) EFI 不变量
EOUT="$(bash scripts/verify-efi.sh --json 2>&1)"; erc=$?
if [ $erc -eq 0 ]; then record ok 'efi:verify' 'verify-efi.sh 通过（0 FAIL）'
else record fail 'efi:verify' "verify-efi 失败: $(printf '%s' "$EOUT" | python3 -c 'import json,sys
try:
  d=json.load(sys.stdin); print("; ".join(c["detail"] for c in d.get("checks",[]) if c["status"]=="fail")[:400])
except Exception as e: print("输出非JSON")' 2>/dev/null)"; fi

# 5) 入口与文档存在
missing_docs=""
for f in AGENTS.md RUNBOOK.md README.md CHANGELOG.md LICENSE config-history/README.md manifest/project.json manifest/SHA256SUMS \
         docs/01-硬件与兼容性.md docs/02-从零安装步骤.md docs/03-驱动与修复记录.md docs/04-常见问题排查.md docs/05-维护与升级.md docs/06-资源清单与致谢.md; do
  [ -e "$f" ] || missing_docs="$missing_docs $f"
done
# manifest 中声明的 docs / scripts 均存在
python3 - <<'PY' > /tmp/.selftest_manifest_paths.$$ 2>/dev/null
import json, os
m=json.load(open('manifest/project.json'))
paths=[]
paths+=list(m.get('docs',{}).values())
paths+=list(m.get('project',{}).get('entrypoints',{}).values())
paths+=['scripts/'+k for k in m.get('scripts',{}).keys()]
for k in [m.get('config_history',{}).get('readme')]:
    if k: paths.append(k)
paths.append(m.get('bios',{}).get('dvmt',{}).get('tool_archive'))
print('\n'.join(p for p in paths if p and not os.path.exists(p)))
PY
missing_manifest="$(cat /tmp/.selftest_manifest_paths.$$ 2>/dev/null)"; rm -f /tmp/.selftest_manifest_paths.$$
[ -z "$missing_docs$missing_manifest" ] && record ok 'files:entrypoints' '入口/文档/manifest 引用文件齐全' || record fail 'files:entrypoints' "缺失: $missing_docs $missing_manifest"

# 6) 敏感信息泄露扫描（真实三码 / token / 私钥；排除 .git）
LEAK="$(grep -rInE 'C02GHPZDML7H|C02140902QXP8PGAD|408A6FA0-D448|gho_[A-Za-z0-9]{10,}|ghp_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----' \
        --exclude-dir=.git --exclude='self-test.sh' . 2>/dev/null | head -5)"
[ -z "$LEAK" ] && record ok 'security:no_leak' '未发现真实三码/token/私钥' || record fail 'security:no_leak' "疑似敏感信息: $LEAK"

# 7) EFI 权限（由 verify-efi 覆盖，manifest 一致性也由它覆盖）

if [ "$JSON" -eq 1 ]; then
  python3 - "$TMP" "$fail" "$warn" <<'PY'
import sys, json
rows=[l.rstrip('\n').split('\t',2) for l in open(sys.argv[1]) if l.strip()]
checks=[{'status':r[0],'id':r[1],'detail':r[2]} for r in rows]
print(json.dumps({'ok': int(sys.argv[2])==0, 'fail': int(sys.argv[2]), 'warn': int(sys.argv[3]), 'checks': checks}, ensure_ascii=False, indent=2))
PY
else
  echo "== 结果: FAIL=$fail WARN=$warn -> $([ $fail -eq 0 ] && echo '仓库自检通过 ✓' || echo '仓库自检存在问题')"
fi
[ $fail -eq 0 ] || exit 1