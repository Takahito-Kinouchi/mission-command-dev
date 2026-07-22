#!/bin/bash
set -euo pipefail

# プレースホルダ残留検査ゲートの唯一の入口。
# /mission-command:init が置換するはずの {{OWNER}} / {{REPO}} / {{DEFAULT_BRANCH}}
# が導入先リポジトリに残っていないかを機械的に検査する。
#
# grace no-op 条件: .mc/stack.conf が存在しない（= フレームワーク本体そのもの、
# または /mission-command:init 未実行のアダプタ先リポジトリ）場合は検査せず
# skip して pass する。フレームワーク本体（このリポジトリ自身）は
# docs/routines/README.md 等にテンプレとして {{OWNER}}/{{REPO}} を意図的に
# 含むため、stack.conf の有無を「初期化済みか」の代理指標として使う。
#
# .mc/stack.conf が存在する（= 初期化済みの導入先リポジトリ）場合のみ、
# トークン残留を fail として強制する。
#
# 常に除外する対象:
#   - docs/decisions/ … 過去の意思決定記録（歴史的事実として残すため対象外）
#   - examples/       … サンプル・テンプレ集（意図的にプレースホルダを含みうる）
#   - このゲート自身とその受け入れテスト（本コメントや説明文に token 名を書くため）
#
# 走査は `git grep -nF` で追跡対象ファイルのみを対象にする（node_modules 等の
# 未追跡ディレクトリは自然に除外される）。

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$REPO_ROOT" ]; then
  REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
cd "$REPO_ROOT"

STACK_CONF="$REPO_ROOT/.mc/stack.conf"
if [ ! -f "$STACK_CONF" ]; then
  echo "[gate-placeholder] .mc/stack.conf 不在（未初期化）— skipped"
  exit 0
fi

tokens=("{{OWNER}}" "{{REPO}}" "{{DEFAULT_BRANCH}}")
excludes=(
  ':(exclude)docs/decisions'
  ':(exclude)examples'
  ':(exclude)scripts/gate-placeholder.sh'
  ':(exclude)scripts/test-gate-placeholder.sh'
)

total_hits=0

for token in "${tokens[@]}"; do
  set +e
  out="$(git grep -nF -e "$token" -- "${excludes[@]}" 2>/dev/null)"
  grep_rc=$?
  set -e

  if [ "$grep_rc" -eq 0 ] && [ -n "$out" ]; then
    echo "$out"
    hits="$(printf '%s\n' "$out" | grep -c .)"
    total_hits=$((total_hits + hits))
  fi
done

if [ "$total_hits" -gt 0 ]; then
  echo "[gate-placeholder] ${total_hits} 件のプレースホルダが残っています。/mission-command:init で置換してください。" >&2
  exit 1
fi

echo "[gate-placeholder] プレースホルダ残留なし — ok"
exit 0
