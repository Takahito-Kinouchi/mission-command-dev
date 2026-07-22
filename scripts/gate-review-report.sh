#!/bin/bash
set -euo pipefail

# レビューレポート検証ゲートの唯一の入口（PR 本文の「レビューレポート」節を検査する）。
# CI で実行する（Issue #290）。
#
# 背景: SOP §1-8 は code-simplifier / レビューエージェント（code-review）/
# セキュリティレビュー（security-review）をプッシュ前にローカル実行することを義務付けるが、
# これらは AI サブエージェントのため CI に実行系が無く機械的に再実行できない。
# これまでは push 自体をローカルフック（.claude/hooks/review-gate.sh）でブロックしていたが、
# Claude Code の auto-mode classifier（本リポジトリの外側にある安全レイヤー）が
# 「フラグファイル書き込み」を過去にブロックしたパターンの再試行とみなし、人間が
# 明示的に許可した後もブロックし続ける事象が発生した（Issue #290）。
# push のブロックという「AI 自身が unlock 操作を行う」設計をやめ、監査可能な記録である
# PR 本文の「レビューレポート」節（.github/pull_request_template.md）を CI が検査する
# 方式に変更した。
#
# 検査対象の見出し（.github/pull_request_template.md と一致させること）:
#   ### code-simplifier
#   ### レビューエージェント
#   ### セキュリティレビュー
#
# 各見出し配下の内容から HTML コメント（テンプレのプレースホルダ）を除去し、
# 実質的な内容が残っていなければ「未実行」とみなして fail する
# （PR テンプレの「記載が無い＝未実行とみなす」という規約を機械化したもの）。
#
# grace no-op 条件（このゲートが適用されない場合は pass）:
#   - pull_request イベントでない（push:main 等。PR 本文という概念が無いため検査不能）
#   - docs-only PR（CODE_CHANGED=false。changes ジョブの分類を再利用する想定）
#   - Dependabot が起票した PR（PR_AUTHOR=dependabot[bot]。本文は Dependabot が
#     自動生成しレビューレポート節を持たない。依存版数更新のレビューはマージ時の
#     人間の追認と test/e2e/dep-scan ゲートで担保する）。
#
# 入力（環境変数。CI ワークフロー側で ${{ }} を run: に直書きせず env 経由で渡すこと）:
#   GH_EVENT_NAME … github.event_name。"pull_request" 以外なら skip。
#   CODE_CHANGED  … needs.changes.outputs.code（"true"/"false"）。既定 "true"。
#   PR_BODY       … github.event.pull_request.body（PR 本文の生テキスト）。
#   PR_AUTHOR     … github.event.pull_request.user.login（PR 起票者）。dependabot[bot] なら skip。

GH_EVENT_NAME="${GH_EVENT_NAME:-}"
CODE_CHANGED="${CODE_CHANGED:-true}"
PR_AUTHOR="${PR_AUTHOR:-}"

if [ "$GH_EVENT_NAME" != "pull_request" ]; then
  echo "gate-review-report: not a pull_request event (GH_EVENT_NAME='$GH_EVENT_NAME') — skip (pass)"
  exit 0
fi

if [ "$CODE_CHANGED" != "true" ]; then
  echo "gate-review-report: docs-only PR (CODE_CHANGED=false) — skip (pass)"
  exit 0
fi

if [ "$PR_AUTHOR" = "dependabot[bot]" ]; then
  echo "gate-review-report: Dependabot PR (PR_AUTHOR='$PR_AUTHOR') — skip (pass; auto-generated body has no review-report section)"
  exit 0
fi

if [ -z "${PR_BODY+set}" ]; then
  echo "gate-review-report: PR_BODY is not set — skip (pass; cannot inspect what does not exist)"
  exit 0
fi

# 検査対象の見出し（正規表現。awk / grep の ~ に渡す部分一致パターン）とラベル。
# 順序が対応する 2 本の配列として持つ（区切り文字での詰め込みを避け、可読性を優先）。
section_patterns=(
  '^###[[:space:]]+code-simplifier'
  '^###[[:space:]]+レビューエージェント'
  '^###[[:space:]]+セキュリティレビュー'
)
section_labels=(
  'code-simplifier セクション'
  'レビューエージェント セクション'
  'セキュリティレビュー セクション'
)

# 見出し直下から次の見出し（## または ###）の直前までを抽出する。
# 見出し自体が本文中に一つも見つからなければ exit 1（呼び出し側はこれで「見出し欠落」を判定し、
# 別途 grep で同じパターンを探し直す必要が無い）。
extract_section() {
  local body="$1" pat="$2"
  awk -v pat="$pat" '
    BEGIN { capture = 0; matched = 0 }
    {
      if ($0 ~ /^(###|##)[[:space:]]/) {
        if (capture) { exit }
        if ($0 ~ pat) { capture = 1; matched = 1; next }
        next
      }
      if (capture) { print }
    }
    END { exit (matched ? 0 : 1) }
  ' <<< "$body"
}

# HTML コメント（<!-- ... -->。複数行にまたがりうる）を非貪欲に除去する。
strip_html_comments() {
  awk '
    BEGIN { in_comment = 0 }
    {
      line = $0
      out = ""
      while (length(line) > 0) {
        if (in_comment) {
          idx = index(line, "-->")
          if (idx == 0) { line = "" } else { line = substr(line, idx + 3); in_comment = 0 }
        } else {
          idx = index(line, "<!--")
          if (idx == 0) { out = out line; line = "" } else {
            out = out substr(line, 1, idx - 1)
            line = substr(line, idx + 4)
            in_comment = 1
          }
        }
      }
      print out
    }
  '
}

failures=0

for i in "${!section_patterns[@]}"; do
  pat="${section_patterns[$i]}"
  label="${section_labels[$i]}"

  set +e
  section_raw="$(extract_section "$PR_BODY" "$pat")"
  extract_status=$?
  set -e

  if [ "$extract_status" -ne 0 ]; then
    echo "gate-review-report: missing heading for $label (expected a heading matching /$pat/)" >&2
    failures=$((failures + 1))
    continue
  fi

  section_stripped="$(strip_html_comments <<< "$section_raw")"
  trimmed="$(tr -d '[:space:]' <<< "$section_stripped")"

  if [ -z "$trimmed" ]; then
    echo "gate-review-report: $label is empty (template placeholder only, 実質的な記載が無い) — treated as not executed" >&2
    failures=$((failures + 1))
  fi
done

if [ "$failures" -gt 0 ]; then
  echo "gate-review-report: $failures review-report section(s) missing or unfilled. Fill in .github/pull_request_template.md の「レビューレポート」節 (docs/SOP.md §1-10)." >&2
  exit 1
fi

echo "gate-review-report: all review-report sections present and filled (pass)"
