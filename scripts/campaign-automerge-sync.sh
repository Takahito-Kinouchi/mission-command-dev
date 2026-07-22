#!/bin/bash
# campaign-automerge の main 追従同期ロジックの正典（canonical, tested reference）。
# Issue #331: issue/* -> campaign/* のマージ成功後、campaign ブランチが main から
# 乖離し続けないよう、GitHub の "Merge a branch" API（POST /repos/{repo}/merges）で
# main を campaign ブランチへサーバサイドでマージする（checkout なし。ADR 0008 / 0012
# の no-checkout 安全設計を維持）。
#
# .github/workflows/campaign-automerge.yml の "Sync main into campaign branch"
# ステップは、この API のレスポンス HTTP ステータスコードをアクションへマップする
# ロジックを、意図的にこのファイルを source せずインライン YAML 内に個別実装している
# （そのワークフローは ADR 0008 により checkout ステップを持たず、実行時にこのファイルを
# source できないため）。したがってインライン YAML のロジックとここの関数は手作業で
# 同期を保つ必要がある。scripts/test-campaign-automerge-sync.sh がその同期を
# drift guard（.github/workflows/campaign-automerge.yml の中に正典のステータスコード・
# ステップ名の断片が存在することを grep で検証する）で強制する。
#
# この後は関数定義のみ。直接実行された場合のみ、末尾で set -euo pipefail を
# 有効にしてセルフテストを行う（source されたときに親シェルを落とさないため）。

# campaign_merge_status_action <http_status>
#   POST /repos/{repo}/merges（GitHub "Merge a branch" API）のレスポンス HTTP
#   ステータスコードをアクション文字列へマップして echo する。
#     201 -> merged      (main が campaign へマージされ、ブランチがサーバ側で更新された)
#     204 -> up_to_date  (campaign は既に main を含んでいる。no-op)
#     409 -> conflict    (自動マージ不可。人間が解消する — 自動解消しない)
#     *   -> error       (想定外。呼び出し元は大声で fail すること)
campaign_merge_status_action() {
  case "$1" in
    201) echo "merged" ;;
    204) echo "up_to_date" ;;
    409) echo "conflict" ;;
    *)   echo "error" ;;
  esac
}

# 直接実行された場合のみセルフテストを行う（source 時は何もしない）。
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
  set -euo pipefail
  echo "This file is a sourceable library. Run scripts/test-campaign-automerge-sync.sh instead." >&2
  exit 1
fi
