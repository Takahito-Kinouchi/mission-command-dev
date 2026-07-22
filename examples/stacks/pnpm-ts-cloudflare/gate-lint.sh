#!/bin/bash
set -euo pipefail

# lint ゲートの唯一の入口（ESLint + Prettier）。
# 手元（pnpm lint）と CI が同じこのスクリプトを呼び、三者一致を担保する。
#
# 対象はアプリコード（src/ web/）の *.ts/tsx/vue/js/mjs/cjs に限定する。
# 既存の docs/config を巻き込んで再整形を誘発しないため（docs の体裁は
# 別ゲート: markdownlint/link-check が担当）。
#
# アプリコードがまだ無い段階では対象 0 件 → skip して pass（grace no-op）。
# 対象があれば ESLint と Prettier --check を実行し、違反は非ゼロ終了で fail させる。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

files=()
while IFS= read -r file; do
  files+=("$file")
done < <(
  find src web -type f \
    \( -name '*.ts' -o -name '*.tsx' -o -name '*.vue' -o -name '*.js' -o -name '*.mjs' -o -name '*.cjs' \) \
    2>/dev/null
)

if [ ${#files[@]} -eq 0 ]; then
  echo "lint: no app code under src/ or web/ — skip (pass)"
  exit 0
fi

echo "lint: checking ${#files[@]} file(s) with ESLint + Prettier"
pnpm exec eslint "${files[@]}"
pnpm exec prettier --check "${files[@]}"
