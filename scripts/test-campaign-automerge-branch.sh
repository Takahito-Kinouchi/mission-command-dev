#!/bin/bash
set -euo pipefail

# scripts/campaign-automerge-branch.sh の受け入れテスト。
#
# 検証内容:
#   (a) campaign_head_ref_is_issue_branch が issue/* / claude/issue-* /
#       claude/<その他> を issue ブランチと判定し、campaign/* / claude/campaign* /
#       claude/campaign/* を除外すること
#   (b) campaign_branch_issue_num が issue/<N> / claude/issue-<N> から番号を
#       正しく抽出し、番号を含まないブランチ名では空文字列を返すこと
#   (c) drift guard: .github/workflows/campaign-automerge.yml のインライン
#       ロジックが、このファイルの正典の正規表現断片から乖離していないこと

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$REPO_ROOT/scripts/campaign-automerge-branch.sh"
WORKFLOW="$REPO_ROOT/.github/workflows/campaign-automerge.yml"

if [ ! -f "$LIB" ]; then
  echo "error: library script not found: $LIB" >&2
  exit 1
fi

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# shellcheck source=scripts/campaign-automerge-branch.sh
source "$LIB"

# --- (a) campaign_head_ref_is_issue_branch ---

assert_is_issue_branch() {
  local ref="$1"
  if ! campaign_head_ref_is_issue_branch "$ref"; then
    fail "(a) expected '$ref' to be classified as an issue branch"
  fi
  echo "OK (a): '$ref' is an issue branch"
}

assert_is_not_issue_branch() {
  local ref="$1"
  if campaign_head_ref_is_issue_branch "$ref"; then
    fail "(a) expected '$ref' to NOT be classified as an issue branch"
  fi
  echo "OK (a): '$ref' is not an issue branch"
}

assert_is_issue_branch "issue/261-foo"
assert_is_issue_branch "claude/issue-261-continuation-7ngizk"
assert_is_issue_branch "claude/issue-999-example"
assert_is_issue_branch "claude/family-task-app-1zfokv"

assert_is_not_issue_branch "campaign/217-foo"
assert_is_not_issue_branch "claude/campaign-217-foo"
assert_is_not_issue_branch "claude/campaign/217-foo"

# --- (b) campaign_branch_issue_num ---

assert_issue_num() {
  local ref="$1" expected="$2" actual
  actual=$(campaign_branch_issue_num "$ref")
  if [ "$actual" != "$expected" ]; then
    fail "(b) expected issue number for '$ref' to be '$expected', got '$actual'"
  fi
  echo "OK (b): '$ref' -> issue number '$expected'"
}

assert_issue_num "issue/261-foo" "261"
assert_issue_num "claude/issue-261-continuation-7ngizk" "261"
assert_issue_num "claude/issue-999-example" "999"
assert_issue_num "claude/family-task-app-1zfokv" ""
assert_issue_num "campaign/217-foo" ""
assert_issue_num "claude/campaign-217-foo" ""
assert_issue_num "claude/campaign/217-foo" ""

# --- (c) drift guard ---
# .github/workflows/campaign-automerge.yml はワークフローに checkout ステップが
# 無い（ADR 0008）ため、このファイルを実行時に source できない。インライン YAML の
# ロジックがこのファイルの正典の正規表現から乖離していないかを、リテラル文字列の
# 存在で最低限保証する。

if [ ! -f "$WORKFLOW" ]; then
  fail "(c) workflow file not found: $WORKFLOW"
fi

if ! grep -qF '(issue/|claude/)' "$WORKFLOW"; then
  fail "(c) drift guard: campaign-automerge.yml no longer contains the widened head-ref pattern '(issue/|claude/)' — keep Condition 1b in sync with campaign_head_ref_is_issue_branch"
fi
echo "OK (c): workflow contains widened head-ref pattern '(issue/|claude/)'"

if ! grep -qF 'claude/campaign' "$WORKFLOW"; then
  fail "(c) drift guard: campaign-automerge.yml no longer contains the claude/campaign exclusion — keep Condition 1b in sync with campaign_head_ref_is_issue_branch"
fi
echo "OK (c): workflow contains the claude/campaign exclusion"

if ! grep -qF 'claude/issue-' "$WORKFLOW"; then
  fail "(c) drift guard: campaign-automerge.yml no longer contains the claude/issue- extraction fragment — keep BRANCH_ISSUE_NUM in sync with campaign_branch_issue_num"
fi
echo "OK (c): workflow contains the claude/issue- issue-number extraction fragment"

echo "PASS: campaign-automerge branch classification"
