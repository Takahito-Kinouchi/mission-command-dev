#!/bin/bash
set -euo pipefail

# gate-review-report.sh の受け入れテスト。
# すべて mktemp の一時ファイル + 環境変数だけで完結させ、リポジトリ内のファイルは一切書き換えない。
#
# 検証内容:
#   (a) 3 節すべてに実質的な記載がある PR 本文        → pass
#   (b) 3 節がテンプレのプレースホルダ（HTML コメントのみ）→ fail
#   (c) 3 節の見出し自体が本文に存在しない              → fail
#   (d) pull_request イベントでない / docs-only         → no-op で pass
#   (e) Dependabot PR（PR_AUTHOR=dependabot[bot]）       → 見出しが無くても no-op で pass

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GATE="$REPO_ROOT/scripts/gate-review-report.sh"

if [ ! -f "$GATE" ]; then
  echo "error: gate script not found: $GATE" >&2
  exit 1
fi

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

# (a) 実質的な記載あり → pass
body_filled="$tmp_dir/body-filled.txt"
cat > "$body_filled" <<'EOF'
## レビューレポート (docs/SOP.md §1-5 / §1-8 / §1-10)

### code-simplifier（§1-5）

冗長な条件分岐を1箇所整理した。他は変更不要と判断。

### レビューエージェント（code-review / §1-8）

指摘なし。詳細: #123

### セキュリティレビュー（security-review / §1-8）

指摘なし。詳細: #123

## ROE 抵触の確認 (docs/ROE.md §1)
EOF

if ! GH_EVENT_NAME=pull_request CODE_CHANGED=true PR_BODY="$(cat "$body_filled")" bash "$GATE" >/dev/null 2>&1; then
  fail "(a) expected a fully-filled review report to pass"
fi
echo "OK (a): fully-filled review report passes"

# (b) プレースホルダ（HTML コメントのみ）→ fail
body_placeholder="$tmp_dir/body-placeholder.txt"
cat > "$body_placeholder" <<'EOF'
## レビューレポート (docs/SOP.md §1-5 / §1-8 / §1-10)

### code-simplifier（§1-5）

<!-- 反映した簡素化、または「変更不要」の判断とその根拠。 -->

### レビューエージェント（code-review / §1-8）

<!-- 主要な所見と対応（指摘ゼロならその旨）。詳細コメントへのリンク: #NN -->

### セキュリティレビュー（security-review / §1-8）

<!-- 主要な所見と対応（指摘ゼロならその旨）。詳細コメントへのリンク: #NN -->

## ROE 抵触の確認 (docs/ROE.md §1)
EOF

if GH_EVENT_NAME=pull_request CODE_CHANGED=true PR_BODY="$(cat "$body_placeholder")" bash "$GATE" >/dev/null 2>&1; then
  fail "(b) expected a placeholder-only review report to fail"
fi
echo "OK (b): placeholder-only review report fails"

# (c) 見出し自体が無い → fail
body_missing="$tmp_dir/body-missing.txt"
cat > "$body_missing" <<'EOF'
## 概要 (What / Why)

ドキュメントだけの変更です。
EOF

if GH_EVENT_NAME=pull_request CODE_CHANGED=true PR_BODY="$(cat "$body_missing")" bash "$GATE" >/dev/null 2>&1; then
  fail "(c) expected a review report with missing headings to fail"
fi
echo "OK (c): missing review-report headings fail"

# (d-1) pull_request イベントでない（push:main 等）→ no-op で pass
if ! GH_EVENT_NAME=push CODE_CHANGED=true PR_BODY="$(cat "$body_missing")" bash "$GATE" >/dev/null 2>&1; then
  fail "(d-1) expected a non-pull_request event to no-op pass"
fi
echo "OK (d-1): non-pull_request event no-ops"

# (d-2) docs-only PR（CODE_CHANGED=false）→ no-op で pass
if ! GH_EVENT_NAME=pull_request CODE_CHANGED=false PR_BODY="$(cat "$body_missing")" bash "$GATE" >/dev/null 2>&1; then
  fail "(d-2) expected a docs-only PR to no-op pass"
fi
echo "OK (d-2): docs-only PR no-ops"

# (e) Dependabot PR（PR_AUTHOR=dependabot[bot]）→ 見出しが無くても no-op で pass
if ! GH_EVENT_NAME=pull_request CODE_CHANGED=true PR_AUTHOR="dependabot[bot]" PR_BODY="$(cat "$body_missing")" bash "$GATE" >/dev/null 2>&1; then
  fail "(e) expected a Dependabot PR to no-op pass even without review-report sections"
fi
echo "OK (e): Dependabot PR no-ops"

echo "PASS: gate-review-report validates the PR body review-report section"
