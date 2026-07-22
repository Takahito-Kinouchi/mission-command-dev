#!/bin/bash
set -euo pipefail

# gitleaks 機密スキャンの受け入れテスト。
# ROE §2: 実トークン/秘密鍵はテスト用にもコミットしない。合成（ダミー）値のみ使い、
# 走査対象はすべて mktemp -d（リポジトリ外）に生成して後始末する。
#
# 検証内容:
#   (a) 合成シークレットを含むファイル → gitleaks が検出して exit≠0
#   (b) クリーンなファイル            → gitleaks が exit 0（誤検出ゼロ）

if ! command -v gitleaks >/dev/null 2>&1; then
  echo "error: gitleaks not found on PATH. Run scripts/bootstrap-gitleaks.sh first." >&2
  exit 1
fi

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# ── (a) 汚染ケース: 検出されること ───────────────────────────────
dirty="$(mktemp -d)"
trap 'rm -rf "$dirty"' EXIT

# 合成 PEM 秘密鍵ブロック（ダミー本文）。gitleaks の private-key ルールが拾う。
cat > "$dirty/leak.txt" <<'EOF'
-----BEGIN PRIVATE KEY-----
MIIBVThIsIsAtOtAlLyFaKeKeYbOdYfOrTeStInGoNlYnOtReAlNoTaReAlKeY1234
0000000000000000000000000000000000000000000000000000000000000000
-----END PRIVATE KEY-----
EOF

# 合成 VAPID 秘密鍵風（base64url 43 字のダミー）。キー名＋高エントロピー代入。
echo 'VAPID_PRIVATE_KEY="dGhpc0lzQVRvdGFsbHlGYWtlVmFwaWRLZXlOb3RSZWFs"' \
  >> "$dirty/leak.txt"

if gitleaks detect --no-git --redact --source "$dirty" >/dev/null 2>&1; then
  fail "(a) expected gitleaks to detect synthetic secrets, but it passed"
fi
echo "OK (a): synthetic secrets detected"

# ── (b) クリーンケース: 検出されないこと ─────────────────────────
clean="$(mktemp -d)"
trap 'rm -rf "$dirty" "$clean"' EXIT

cat > "$clean/ok.txt" <<'EOF'
# This file intentionally contains no secrets.
greeting = "hello world"
count = 42
EOF

if ! gitleaks detect --no-git --redact --source "$clean" >/dev/null 2>&1; then
  fail "(b) expected gitleaks to pass on clean input, but it reported findings"
fi
echo "OK (b): clean input passed"

echo "PASS: gitleaks secret scan behaves as expected"
