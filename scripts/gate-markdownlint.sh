#!/bin/bash
set -euo pipefail

# markdownlint ゲートの唯一の入口（markdownlint-cli2）。
# 手元 / pre-commit / CI が同じこのスクリプトを呼び、三者一致を担保する。
#
# 本リポジトリ（mission-command フレームワーク）は package.json を持たない
# （pnpm 等のスタック固有ツールチェーンに依存しない）ため、`pnpm exec` では
# なく `npx` で markdownlint-cli2 を ephemeral 実行する（版は固定。再現性確保）。
#
# 走査範囲・除外・ルールは .markdownlint-cli2.jsonc が正（globs: **/*.md, ignores: node_modules）。
# 違反は markdownlint-cli2 の非ゼロ終了で fail。
# 追跡対象の *.md が 0 件のときは skip して pass（grace no-op）。
# 件数判定は git ls-files で行う（node_modules はそもそも未追跡、.github/.claude 等も網羅）。

MARKDOWNLINT_CLI2_VERSION="0.22.1"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

count="$(git ls-files '*.md' | wc -l | tr -d ' ')"
if [ "$count" -eq 0 ]; then
  echo "markdownlint: no tracked *.md files — skip (pass)"
  exit 0
fi

if ! command -v npx >/dev/null 2>&1; then
  echo "error: npx not found on PATH. Install Node.js to run markdownlint-cli2." >&2
  exit 1
fi

echo "markdownlint: linting markdown via markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION} (.markdownlint-cli2.jsonc globs)"
npx --yes "markdownlint-cli2@${MARKDOWNLINT_CLI2_VERSION}"
