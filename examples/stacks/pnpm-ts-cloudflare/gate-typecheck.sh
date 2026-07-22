#!/bin/bash
set -euo pipefail

# 型ゲートの唯一の入口（tsc --noEmit）。
# 手元（pnpm typecheck）と CI が同じこのスクリプトを呼び、三者一致を担保する。
#
# アプリの TypeScript ソース（src/ web/ の *.ts/tsx/vue）がまだ無い段階では
# 対象 0 件 → skip して pass（grace no-op）。tsc は入力ゼロだと
# "No inputs were found" で fail するため、ここで明示ガードする。
# 対象があれば tsconfig.json の include に従って型検査し、型エラーは fail させる。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

files=()
while IFS= read -r file; do
  files+=("$file")
done < <(
  find src web -type f \
    \( -name '*.ts' -o -name '*.tsx' -o -name '*.vue' \) \
    2>/dev/null
)

if [ ${#files[@]} -eq 0 ]; then
  echo "typecheck: no TypeScript sources under src/ or web/ — skip (pass)"
  exit 0
fi

echo "typecheck: running vue-tsc --noEmit over ${#files[@]} source file(s)"
pnpm exec vue-tsc --noEmit
