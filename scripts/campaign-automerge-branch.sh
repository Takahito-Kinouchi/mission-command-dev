#!/bin/bash
# campaign-automerge のブランチ分類ロジックの正典（canonical, tested reference）。
#
# .github/workflows/campaign-automerge.yml の Condition 1b（head ref が issue
# ブランチかどうかの判定）と cascade ステップの BRANCH_ISSUE_NUM 抽出は、この
# ファイルの関数と同じ正規表現をインラインの YAML 内に個別実装している。
#
# それらのワークフローは意図的に checkout ステップを持たない（ADR 0008 —
# PR ブランチのコードを絶対に実行してはならないため）。したがって実行時に
# このファイルを source することはできず、インライン YAML のロジックと
# ここの関数は手作業で同期を保つ必要がある。scripts/test-campaign-automerge-branch.sh
# がその同期を drift guard（.github/workflows/campaign-automerge.yml の中に
# 正典の正規表現断片が存在することを grep で検証する）で強制する。
#
# この後は関数定義のみ。直接実行された場合のみ、末尾で set -euo pipefail を
# 有効にしてセルフテストを行う（source されたときに親シェルを落とさないため）。

# campaign_head_ref_is_issue_branch <ref>
#   ref が issue ブランチ（issue/* または claude/*、ただし claude/campaign* を除く）
#   であれば真（exit 0）を返す。
campaign_head_ref_is_issue_branch() {
  local ref="$1"
  if ! printf '%s' "$ref" | grep -qE '^(issue/|claude/)'; then
    return 1
  fi
  if printf '%s' "$ref" | grep -qE '^claude/campaign'; then
    return 1
  fi
  return 0
}

# campaign_branch_issue_num <ref>
#   ref から issue 番号を抽出して echo する。issue/<N> または claude/issue-<N> の
#   形式にのみマッチする。マッチしない場合は空文字列を echo する（失敗しない）。
campaign_branch_issue_num() {
  local ref="$1"
  printf '%s' "$ref" | grep -oE '^(issue/|claude/issue-)[0-9]+' | grep -oE '[0-9]+' | head -n1 || true
}

# 直接実行された場合のみセルフテストを行う（source 時は何もしない）。
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
  set -euo pipefail
  echo "This file is a sourceable library. Run scripts/test-campaign-automerge-branch.sh instead." >&2
  exit 1
fi
