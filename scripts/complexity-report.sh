#!/bin/bash
set -euo pipefail

# 複雑度計測レポート専用スクリプト。**ブロッキングゲートではない**——`gate-`接頭辞を
# 付けないのはそのためで、閾値超過をどう扱うか（リファクタリング Issue を起票するか
# 否か）の判断は complexity-refactor ルーチン（AI）に委譲し、このスクリプトは常に
# `exit 0` で終える（CI やローカルの品質ゲートを赤くしない）。
#
# Lizard（uvx 経由の ephemeral 実行）で cyclomatic complexity(CCN) 等を計測する。
# Lizard は TypeScript(.ts/.tsx) を解釈するが .vue SFC には対応しない。
# テストファイル(*.test.ts / *.spec.ts 等)はプロダクトコードではないため計測対象から除外する。
#
# 計測対象ディレクトリはリポジトリ固有のレイアウトに依存しないよう
# プラガブルにする: .mc/stack.conf の COMPLEXITY_PATHS（スペース区切り）が
# あればそれを使う。未設定なら git 追跡下の *.ts/*.tsx を含む最上位
# ディレクトリ群を既定値として自動検出する（src/ web/src 等の決め打ちをしない）。

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$REPO_ROOT" ]; then
  REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
cd "$REPO_ROOT"

STACK_CONF="$REPO_ROOT/.mc/stack.conf"
if [ -f "$STACK_CONF" ]; then
  # shellcheck source=/dev/null
  source "$STACK_CONF"
fi

# 版は固定する（再現性確保。bootstrap-uv.sh の UV_VERSION と同じ流儀）。
LIZARD_VERSION="1.23.0"

# uvx 解決のため（リモート/CI 環境で ~/.local/bin が PATH に無いことがある）。
export PATH="$HOME/.local/bin:$PATH"

warn_ccn=15
while [ $# -gt 0 ]; do
  case "$1" in
    --warn-ccn)
      # 値が無い場合でも shift 2 で落ちない（report-only は常に exit 0 を守る）。
      if [ $# -ge 2 ]; then
        warn_ccn="$2"
        shift 2
      else
        shift 1
      fi
      ;;
    *)
      shift
      ;;
  esac
done

if ! command -v uvx >/dev/null 2>&1; then
  echo "complexity: uvx not available — skip (pass)"
  exit 0
fi

targets=()
if [ -n "${COMPLEXITY_PATHS:-}" ]; then
  # shellcheck disable=SC2206
  configured=($COMPLEXITY_PATHS)
  for t in "${configured[@]}"; do
    [ -d "$t" ] && targets+=("$t")
  done
else
  # 既定値: git 追跡下の *.ts/*.tsx を含む最上位ディレクトリを自動検出する。
  while IFS= read -r dir; do
    [ -n "$dir" ] && [ -d "$dir" ] && targets+=("$dir")
  done < <(
    git ls-files -- '*.ts' '*.tsx' 2>/dev/null \
      | awk -F/ 'NF>1{print $1}' \
      | sort -u
  )
fi

if [ ${#targets[@]} -eq 0 ]; then
  echo "complexity: no target directory (set COMPLEXITY_PATHS in .mc/stack.conf, or no tracked *.ts/*.tsx under a subdirectory) — skip (pass)"
  exit 0
fi

files=()
while IFS= read -r file; do
  files+=("$file")
done < <(
  find "${targets[@]}" -type f \
    \( -name '*.ts' -o -name '*.tsx' \) \
    ! -name '*.test.ts' ! -name '*.test.tsx' \
    ! -name '*.spec.ts' ! -name '*.spec.tsx' \
    2>/dev/null
)

if [ ${#files[@]} -eq 0 ]; then
  echo "complexity: no .ts/.tsx product code under ${targets[*]} — skip (pass)"
  exit 0
fi

echo "complexity: measuring ${#files[@]} file(s) with lizard@${LIZARD_VERSION} (warn CCN > ${warn_ccn})"

uvx "lizard@${LIZARD_VERSION}" -l typescript -C "$warn_ccn" \
  -x "*.test.ts" -x "*.test.tsx" -x "*.spec.ts" -x "*.spec.tsx" \
  "${targets[@]}" || true

echo "complexity: これは補助シグナルであり、リファクタリング要否の判断は complexity-refactor ルーチン（AI）が行う（docs/routines/complexity-refactor.md）"

exit 0
