#!/bin/bash
set -euo pipefail

# main 直 push 禁止ガード（ローカル pre-push 段）。
# 本リポジトリは GitHub Free + private のため native なブランチ保護 / Ruleset が
# 使えない（docs/branch-protection.md 参照）。その代替として、手元の push を
# git の pre-push フック規約でブロックし「main は PR 経由のみ」を担保する。
#
# 配線（一度だけ）:
#   pipx install pre-commit || pip install --user pre-commit
#   pre-commit install --hook-type pre-push   # .git/hooks/pre-push を配線
#
# 限界: フックは導入した手元のみ有効でリモート側は強制しない（検知/規律ベース）。
#
# 入力: git は pre-push フックの stdin に
#   <local ref> <local sha> <remote ref> <remote sha>
# を 1 行ずつ渡す。remote ref が refs/heads/main への push を含めば fail させる。
# stdin が空（フック外からの直接実行など）の場合は、現在ブランチが main なら fail。

PROTECTED_BRANCH="main"
blocked=0

# stdin（tty でなければ pre-push の ref 行）を一括取得
refs_input=""
if [ ! -t 0 ]; then
  refs_input="$(cat)"
fi

if [ -n "$refs_input" ]; then
  # pre-push 規約: 各行 "<local ref> <local sha> <remote ref> <remote sha>"
  while read -r _local_ref _local_sha remote_ref _remote_sha; do
    [ -z "${remote_ref:-}" ] && continue
    if [ "$remote_ref" = "refs/heads/${PROTECTED_BRANCH}" ]; then
      blocked=1
    fi
  done <<<"$refs_input"
else
  # フォールバック: ref 行が無い直接実行時は現在ブランチで判定
  current="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"
  if [ "$current" = "$PROTECTED_BRANCH" ]; then
    blocked=1
  fi
fi

if [ "$blocked" -ne 0 ]; then
  echo "guard: push to '${PROTECTED_BRANCH}' is blocked." >&2
  echo "guard: ${PROTECTED_BRANCH} は PR 経由のみ。作業ブランチを切って PR を作成してください。" >&2
  echo "guard: 根拠: docs/ROE.md §5 / docs/branch-protection.md（GitHub Free の擬似ブランチ保護）" >&2
  exit 1
fi

echo "guard: no push to '${PROTECTED_BRANCH}' — ok"
exit 0
