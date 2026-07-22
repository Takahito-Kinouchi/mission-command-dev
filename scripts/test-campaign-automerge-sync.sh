#!/bin/bash
set -euo pipefail

# scripts/campaign-automerge-sync.sh の受け入れテスト。
#
# 検証内容:
#   (a) campaign_merge_status_action が GitHub "Merge a branch" API
#       (POST /repos/{repo}/merges) の HTTP ステータスコードを正しいアクションへ
#       マップすること（201->merged / 204->up_to_date / 409->conflict / それ以外->error）
#   (b) drift guard: .github/workflows/campaign-automerge.yml のインライン
#       同期ステップが、このファイルの正典ロジックから乖離していないこと
#       （Issue #331）

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$REPO_ROOT/scripts/campaign-automerge-sync.sh"
WORKFLOW="$REPO_ROOT/.github/workflows/campaign-automerge.yml"

if [ ! -f "$LIB" ]; then
  echo "error: library script not found: $LIB" >&2
  exit 1
fi

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# shellcheck source=scripts/campaign-automerge-sync.sh
source "$LIB"

# --- (a) campaign_merge_status_action ---

assert_action() {
  local status="$1" expected="$2" actual
  actual=$(campaign_merge_status_action "$status")
  if [ "$actual" != "$expected" ]; then
    fail "(a) expected HTTP $status to map to '$expected', got '$actual'"
  fi
  echo "OK (a): HTTP $status -> '$expected'"
}

assert_action "201" "merged"
assert_action "204" "up_to_date"
assert_action "409" "conflict"
assert_action "500" "error"
assert_action "404" "error"
assert_action "422" "error"

# --- (b) drift guard ---
# .github/workflows/campaign-automerge.yml はワークフローに checkout ステップが
# 無い（ADR 0008）ため、このファイルを実行時に source できない。インライン YAML の
# ロジックがこのファイルの正典から乖離していないかを、リテラル文字列の存在で
# 最低限保証する。

if [ ! -f "$WORKFLOW" ]; then
  fail "(b) workflow file not found: $WORKFLOW"
fi

assert_workflow_contains() {
  local needle="$1" label="$2"
  if ! grep -qF "$needle" "$WORKFLOW"; then
    fail "(b) drift guard: campaign-automerge.yml no longer contains $label ('$needle') — keep the inline sync step in sync with campaign_merge_status_action"
  fi
  echo "OK (b): workflow contains $label"
}

assert_workflow_contains "/merges" "the GitHub 'Merge a branch' API path"
assert_workflow_contains "201" "the merged (201) status code"
assert_workflow_contains "204" "the up_to_date (204) status code"
assert_workflow_contains "409" "the conflict (409) status code"
assert_workflow_contains '"main"' "the head value 'main'"
assert_workflow_contains "Sync main into campaign branch" "the step name 'Sync main into campaign branch'"

# Action-phrase assertions: tie each status code's handling to its expected action so a
# future edit that swaps the 201/204/409 branch bodies is more likely to trip the guard
# (the guard is still presence-based by design — the workflow can't source the lib at
# runtime — but these phrases are distinctive per action).
assert_workflow_contains "campaign branch now follows main" "the merged (201) action message"
assert_workflow_contains "already up to date with main" "the up_to_date (204) action message"
assert_workflow_contains "gh pr create --repo" "the conflict (409) sync-PR creation"

echo "PASS: campaign-automerge main sync classification"
