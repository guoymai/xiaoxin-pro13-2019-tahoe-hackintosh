#!/bin/bash
# verify-checksums.sh —— 用 manifest/SHA256SUMS 校验仓库 EFI/ 与 resources/ 的完整性（只读）
# 用法：bash scripts/verify-checksums.sh [--json]
# 退出码：0 = 全部一致；1 = 有缺失或不一致；2 = 环境错误
set -u
JSON=0
[ "${1:-}" = "--json" ] && JSON=1
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2
LIST="manifest/SHA256SUMS"
[ -f "$LIST" ] || { echo "缺少 $LIST"; exit 2; }

OUT="$(shasum -a 256 -c "$LIST" 2>&1)"
total=$(wc -l < "$LIST" | tr -d ' ')
ok=$(printf '%s\n' "$OUT" | grep -c ': OK$' || true)
bad_lines=$(printf '%s\n' "$OUT" | grep -v ': OK$' || true)
bad=$(printf '%s\n' "$bad_lines" | grep -c . || true)

if [ "$JSON" -eq 1 ]; then
  python3 - "$total" "$ok" "$bad" "$bad_lines" <<'PY'
import sys, json
total, ok, bad, bad_lines = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
print(json.dumps({
  'ok': bad == 0,
  'total': total, 'passed': ok, 'failed': bad,
  'failures': [l for l in bad_lines.splitlines() if l.strip()][:50],
  'command': 'shasum -a 256 -c manifest/SHA256SUMS'
}, ensure_ascii=False, indent=2))
PY
else
  echo "== 校验和校验: ${LIST}（共 $total 个文件）"
  [ "$bad" -eq 0 ] && echo "全部一致 ✓ ($ok/$total)" || { echo "不一致/缺失 $bad 个："; printf '%s\n' "$bad_lines" | head -30; }
fi
[ "$bad" -eq 0 ] || exit 1