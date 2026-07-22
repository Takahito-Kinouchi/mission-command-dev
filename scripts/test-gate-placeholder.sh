#!/bin/bash
set -euo pipefail

# scripts/gate-placeholder.sh の受け入れテスト。
# throwaway git repo を mktemp -d に作って検証する（実リポジトリの状態には
# 一切触れない）。
#
# 検証内容:
#   (a) .mc/stack.conf が無い（未初期化） → skip して exit 0
#   (b) .mc/stack.conf があり、追跡対象ファイルにトークンが残っている
#       → fail（exit 1）し、該当箇所を出力に列挙する
#   (c) トークンが examples/ 配下にしか無い
#       → 常時除外の対象なので pass（exit 0）
#   (d) {{PROJECT_NAME}} トークンが追跡対象ファイルに残っている
#       → 他の3トークンと同様に fail（exit 1）し、該当箇所を出力に列挙する

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/gate-placeholder.sh"

pass_count=0
fail_count=0

check() {
  local desc="$1"
  local ok="$2"
  if [ "$ok" = "0" ]; then
    echo "OK: $desc"
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $desc" >&2
    fail_count=$((fail_count + 1))
  fi
}

if [ ! -f "$SCRIPT" ]; then
  echo "FAIL: script not found: $SCRIPT" >&2
  exit 1
fi

if bash -n "$SCRIPT" 2>/dev/null; then
  check "bash -n syntax check" 0
else
  check "bash -n syntax check" 1
  echo "summary: ${pass_count} passed, ${fail_count} failed"
  exit 1
fi

fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

(
  cd "$fixture"
  git init -q
  mkdir -p scripts .mc examples
  cp "$SCRIPT" scripts/gate-placeholder.sh
  chmod +x scripts/gate-placeholder.sh
)

# --- (a) .mc/stack.conf 無し → skip / exit 0 ---
set +e
out_a="$(cd "$fixture" && bash scripts/gate-placeholder.sh 2>&1)"
rc_a=$?
set -e

if [ "$rc_a" -eq 0 ] && printf '%s\n' "$out_a" | grep -q "未初期化"; then
  check "(a) no .mc/stack.conf -> exit 0 + 未初期化 skip message" 0
else
  echo "$out_a" >&2
  check "(a) no .mc/stack.conf -> exit 0 + 未初期化 skip message" 1
fi

# --- (b) stack.conf あり + tracked file にトークン → fail ---
(
  cd "$fixture"
  touch .mc/stack.conf
  echo 'clone from {{OWNER}}/{{REPO}}' > leftover.md
  git add -A
)

set +e
out_b="$(cd "$fixture" && bash scripts/gate-placeholder.sh 2>&1)"
rc_b=$?
set -e

if [ "$rc_b" -ne 0 ] && printf '%s\n' "$out_b" | grep -q "leftover.md"; then
  check "(b) token in tracked file -> nonzero exit, lists the hit" 0
else
  echo "$out_b" >&2
  check "(b) token in tracked file -> nonzero exit, lists the hit" 1
fi

# --- (c) トークンが examples/ にしか無い → pass ---
(
  cd "$fixture"
  rm -f leftover.md
  echo 'sample: {{OWNER}}/{{REPO}} {{DEFAULT_BRANCH}}' > examples/sample.md
  git add -A
)

set +e
out_c="$(cd "$fixture" && bash scripts/gate-placeholder.sh 2>&1)"
rc_c=$?
set -e

if [ "$rc_c" -eq 0 ]; then
  check "(c) token only under examples/ -> exit 0 (excluded)" 0
else
  echo "$out_c" >&2
  check "(c) token only under examples/ -> exit 0 (excluded)" 1
fi

# --- (d) {{PROJECT_NAME}} トークンが tracked file に残っている → fail ---
(
  cd "$fixture"
  rm -f examples/sample.md
  echo 'project: {{PROJECT_NAME}}' > leftover-name.md
  git add -A
)

set +e
out_d="$(cd "$fixture" && bash scripts/gate-placeholder.sh 2>&1)"
rc_d=$?
set -e

if [ "$rc_d" -ne 0 ] && printf '%s\n' "$out_d" | grep -q "leftover-name.md"; then
  check "(d) {{PROJECT_NAME}} token in tracked file -> nonzero exit, lists the hit" 0
else
  echo "$out_d" >&2
  check "(d) {{PROJECT_NAME}} token in tracked file -> nonzero exit, lists the hit" 1
fi

echo ""
echo "summary: ${pass_count} passed, ${fail_count} failed"

if [ "$fail_count" -gt 0 ]; then
  exit 1
fi

echo "PASS: gate-placeholder skips when uninitialized, fails on real leftovers, excludes examples"
