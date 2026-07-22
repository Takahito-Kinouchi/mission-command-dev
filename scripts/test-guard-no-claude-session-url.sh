#!/bin/bash
set -euo pipefail

# commit-msg ガードの受け入れテスト。
# すべて mktemp の一時ファイルだけで完結させ、リポジトリ外のメッセージファイルを直接書き換える。
#
# 検証内容:
#   (a) Claude-Session 行を含む commit message → 行が除去され、残りは保持される
#   (b) URL を含まない commit message       → そのまま通る
#   (c) 除去後に空になる commit message     → fail する

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GUARD="$REPO_ROOT/scripts/guard-no-claude-session-url.sh"

if [ ! -x "$GUARD" ]; then
  echo "error: guard script is not executable: $GUARD" >&2
  exit 1
fi

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

# (a) 混入ケース: URL を除去して残りを保つ。
message_a="$tmp_dir/message-a.txt"
cat > "$message_a" <<'EOF'
feat: add hook guard

Claude-Session: https://claude.ai/code/session_01B42GAAXFVSGa4t5UaFaSte

Keep the rest of the commit body.
EOF

if ! bash "$GUARD" "$message_a" >/dev/null 2>&1; then
  fail "(a) expected guard to sanitize a message with Claude-Session URL"
fi

if grep -q 'claude\.ai/code/session' "$message_a"; then
  fail "(a) expected Claude-Session URL to be removed"
fi

if ! grep -q '^feat: add hook guard$' "$message_a"; then
  fail "(a) expected the commit subject to remain"
fi

if ! grep -q '^Keep the rest of the commit body\.$' "$message_a"; then
  fail "(a) expected the non-session body to remain"
fi
echo "OK (a): Claude-Session URL stripped and message preserved"

# (b) クリーンケース: そのまま通る。
message_b="$tmp_dir/message-b.txt"
cat > "$message_b" <<'EOF'
fix: keep clean

No session link here.
EOF

if ! bash "$GUARD" "$message_b" >/dev/null 2>&1; then
  fail "(b) expected a clean commit message to pass unchanged"
fi

if ! grep -q '^fix: keep clean$' "$message_b"; then
  fail "(b) expected the clean subject to remain"
fi
echo "OK (b): clean commit message passed"

# (c) 空メッセージ化: 最低限の本文が無ければ止める。
message_c="$tmp_dir/message-c.txt"
cat > "$message_c" <<'EOF'
Claude-Session: https://claude.ai/code/session_01B42GAAXFVSGa4t5UaFaSte
EOF

if bash "$GUARD" "$message_c" >/dev/null 2>&1; then
  fail "(c) expected guard to reject an empty commit message after stripping"
fi
echo "OK (c): empty message rejected"

echo "PASS: commit-msg guard sanitizes Claude-Session URLs"
