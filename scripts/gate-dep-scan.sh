#!/bin/bash
set -euo pipefail

# dep-scan ゲートの唯一の入口（プラガブル・スタック非依存）。
# 本リポジトリ（mission-command フレームワーク）はスタックを持たないため、
# 実コマンドは導入先リポジトリが .mc/stack.conf の DEP_SCAN_CMD に定義する
# （/mission-command:init が生成する。テンプレは .mc/stack.conf.example）。
#
# DEP_SCAN_CMD が未設定なら「まだ配線されていない」とみなし skip して pass
# （grace no-op）。設定済みなら bash -c で実行し、終了コードをそのまま
# 伝播させる（CI もローカルもこのスクリプト経由で三者一致を担保する）。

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

cmd="${DEP_SCAN_CMD:-}"

if [ -z "$cmd" ]; then
  echo "[gate-dep-scan] not configured — skipped（/mission-command:init で設定）"
  exit 0
fi

echo "[gate-dep-scan] running: $cmd"

set +e
bash -c "$cmd"
rc=$?
set -e

if [ "$rc" -eq 0 ]; then
  echo "[gate-dep-scan] pass: $cmd"
else
  echo "[gate-dep-scan] fail (exit $rc): $cmd" >&2
fi

exit "$rc"
