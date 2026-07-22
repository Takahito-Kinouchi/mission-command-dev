#!/bin/bash
set -euo pipefail

# scripts/complexity-report.sh の受け入れテスト。
# scripts/test-bootstrap-uv.sh / scripts/test-gate-review-report.sh と同じ流儀:
#   - 実ネットワーク（uvx の ephemeral install）には依存しない範囲で検証する。
#
# 検証内容:
#   (1) スクリプトが存在し実行可能・構文が正しい（bash -n）
#   (2) uvx が PATH に無い環境では skip して exit 0（grace no-op）
#   (3) --warn-ccn などの引数を渡しても例外にならず skip に到達する
#   (4)（任意）uvx が実在する環境では、対象ファイルが1件も無いディレクトリで
#       skip して exit 0 になることを確認する

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/complexity-report.sh"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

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

# --- (1) 存在・実行可能・構文チェック ---
if [ ! -f "$SCRIPT" ]; then
  fail "script not found: $SCRIPT"
fi

if [ ! -x "$SCRIPT" ]; then
  fail "script is not executable: $SCRIPT"
fi

if bash -n "$SCRIPT" 2>/dev/null; then
  check "bash -n syntax check" 0
else
  check "bash -n syntax check" 1
fi

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

# --- (2) uvx が PATH に無い環境では grace no-op（exit 0 + skip メッセージ） ---
if out_no_uvx="$(env PATH=/usr/bin:/bin HOME="$tmpdir" bash "$SCRIPT" 2>&1)"; then
  no_uvx_exit=0
else
  no_uvx_exit=$?
fi

if [ "$no_uvx_exit" -eq 0 ]; then
  check "exit 0 when uvx is not on PATH" 0
else
  check "exit 0 when uvx is not on PATH (got exit $no_uvx_exit)" 1
fi

if printf '%s\n' "$out_no_uvx" | grep -qi "skip"; then
  check "output mentions skip when uvx is absent" 0
else
  echo "$out_no_uvx" >&2
  check "output mentions skip when uvx is absent" 1
fi

# --- (3) 引数パースが例外を出さず skip に到達する（uvx 不在環境のまま） ---
if out_args="$(env PATH=/usr/bin:/bin HOME="$tmpdir" bash "$SCRIPT" --warn-ccn 20 2>&1)"; then
  args_exit=0
else
  args_exit=$?
fi

if [ "$args_exit" -eq 0 ]; then
  check "exit 0 with --warn-ccn 20 argument (uvx absent)" 0
else
  echo "$out_args" >&2
  check "exit 0 with --warn-ccn 20 argument (uvx absent)" 1
fi

# --- (3b) --warn-ccn を値なしで渡しても shift で落ちず exit 0（report-only 契約） ---
if out_noval="$(env PATH=/usr/bin:/bin HOME="$tmpdir" bash "$SCRIPT" --warn-ccn 2>&1)"; then
  noval_exit=0
else
  noval_exit=$?
fi

if [ "$noval_exit" -eq 0 ]; then
  check "exit 0 with --warn-ccn and no value (uvx absent)" 0
else
  echo "$out_noval" >&2
  check "exit 0 with --warn-ccn and no value (uvx absent)" 1
fi

# --- (4) 任意: uvx が実在する場合、対象0件のディレクトリで skip する ---
if command -v uvx >/dev/null 2>&1; then
  empty_repo="$tmpdir/empty-repo"
  mkdir -p "$empty_repo/scripts" "$empty_repo/src" "$empty_repo/web/src"
  cp "$SCRIPT" "$empty_repo/scripts/complexity-report.sh"
  chmod +x "$empty_repo/scripts/complexity-report.sh"

  if out_empty="$(cd "$empty_repo" && bash scripts/complexity-report.sh 2>&1)"; then
    empty_exit=0
  else
    empty_exit=$?
  fi

  if [ "$empty_exit" -eq 0 ] && printf '%s\n' "$out_empty" | grep -qi "skip"; then
    check "uvx present + no target files -> skip (pass)" 0
  else
    echo "$out_empty" >&2
    check "uvx present + no target files -> skip (pass)" 1
  fi
else
  echo "SKIP (4): uvx not present in this environment — optional real-uvx check skipped"
fi

echo ""
echo "summary: ${pass_count} passed, ${fail_count} failed"

if [ "$fail_count" -gt 0 ]; then
  exit 1
fi

echo "PASS: complexity-report is a non-blocking, graceful report-only script"
