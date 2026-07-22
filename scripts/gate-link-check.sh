#!/bin/bash
set -euo pipefail

# link-check ゲートの唯一の入口（lychee）。
# 手元 / pre-commit / CI が同じこのスクリプトを呼び、三者一致を担保する。
#
# 対象は追跡対象の全 *.md（git ls-files。node_modules は未追跡、.github/.claude 等も網羅）。
# 設定は lychee.toml / .lycheeignore。相対リンク・アンカー切れは厳格に fail。
# 外部 URL はリトライ＋キャッシュ＋アンチBOT応答の受理で flaky を抑制（lychee.toml）。
#
# lychee が無ければ暗黙スキップせず明示エラーで exit 1（ROE §5 / gitleaks-scan.sh と同じ流儀）。
# 追跡対象の *.md が 0 件のときは skip して pass（grace no-op）。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

export PATH="$HOME/.local/bin:$PATH"
if ! command -v lychee >/dev/null 2>&1; then
  echo "error: lychee not found on PATH. Run scripts/bootstrap-lychee.sh first." >&2
  exit 1
fi

md=()
while IFS= read -r file; do
  [ -n "$file" ] && md+=("$file")
done < <(git ls-files '*.md')
if [ ${#md[@]} -eq 0 ]; then
  echo "link-check: no tracked *.md files — skip (pass)"
  exit 0
fi

echo "link-check: checking links in ${#md[@]} markdown file(s) with lychee"
exec lychee --config "$REPO_ROOT/lychee.toml" "${md[@]}"
