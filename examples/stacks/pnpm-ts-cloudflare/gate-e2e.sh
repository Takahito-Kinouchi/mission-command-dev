#!/bin/bash
set -euo pipefail

# E2E ゲートの唯一の入口（Playwright）。手元（pnpm test:e2e）と CI が
# 同じこのスクリプトを呼び、三者一致を担保する。
#
# E2E spec（e2e/**/*.spec.ts または **/*.e2e.ts）がまだ無い段階では
# 対象 0 件 → skip して pass（grace no-op）。Playwright は spec ゼロだと
# exit 1 になるため、ここで明示ガードする。
#
# spec があるときだけ Chromium の存在を確認し、無い場合だけ導入してから
# 実行する（不要なブラウザダウンロードを避ける）。失敗は非ゼロ終了で fail
# させる。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

specs=()
while IFS= read -r file; do
  [ -n "$file" ] && specs+=("$file")
done < <(
  find e2e src web -type f \
    \( -name '*.spec.ts' -o -name '*.spec.mts' -o -name '*.e2e.ts' \) \
    2>/dev/null
)

if [ ${#specs[@]} -eq 0 ]; then
  echo "e2e: no Playwright specs (e2e/**/*.spec.ts) — skip (pass)"
  exit 0
fi

echo "e2e: found ${#specs[@]} spec file(s) — ensuring Chromium and running Playwright"
bash scripts/ensure-playwright-browsers.sh
pnpm exec playwright test
