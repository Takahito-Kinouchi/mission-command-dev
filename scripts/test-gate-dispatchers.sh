#!/bin/bash
set -euo pipefail

# scripts/gate-lint.sh / gate-typecheck.sh / gate-test.sh / gate-e2e.sh /
# gate-dep-scan.sh の受け入れテスト。
#
# 5 本すべて同じディスパッチャ契約（.mc/stack.conf の *_CMD を読み、
# 未設定なら skip / exit 0、設定済みなら bash -c で実行し終了コードを
# 伝播する）を持つため、1 つのループで全 5 本をパラメタライズして検証する。
#
# 各スクリプトごとに throwaway git repo を mktemp -d に作り直す（実リポジトリの
# 状態には一切触れない）。
#
# 検証内容（各ディスパッチャにつき）:
#   (a) .mc/stack.conf が無い（未設定） → skip して exit 0
#   (b) .mc/stack.conf があり *_CMD が成功するコマンド → exit 0
#   (c) .mc/stack.conf があり *_CMD が失敗するコマンド → 非ゼロ終了

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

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

# name:var の組。ループでパラメタライズする（5 本すべてを 1 本の代表テストで網羅）。
dispatchers=(
  "gate-lint.sh:LINT_CMD"
  "gate-typecheck.sh:TYPECHECK_CMD"
  "gate-test.sh:TEST_CMD"
  "gate-e2e.sh:E2E_CMD"
  "gate-dep-scan.sh:DEP_SCAN_CMD"
)

for entry in "${dispatchers[@]}"; do
  script_name="${entry%%:*}"
  var_name="${entry##*:}"
  src="$REPO_ROOT/scripts/$script_name"

  if [ ! -f "$src" ]; then
    check "$script_name exists" 1
    continue
  fi
  check "$script_name exists" 0

  if bash -n "$src" 2>/dev/null; then
    check "$script_name: bash -n syntax check" 0
  else
    check "$script_name: bash -n syntax check" 1
    continue
  fi

  fixture="$(mktemp -d)"
  trap 'rm -rf "$fixture"' EXIT

  (
    cd "$fixture"
    git init -q
    mkdir -p scripts .mc
    cp "$src" "scripts/$script_name"
    chmod +x "scripts/$script_name"
  )

  # --- (a) .mc/stack.conf 無し → skip / exit 0 ---
  set +e
  out_a="$(cd "$fixture" && bash "scripts/$script_name" 2>&1)"
  rc_a=$?
  set -e
  if [ "$rc_a" -eq 0 ] && printf '%s\n' "$out_a" | grep -qi "not configured"; then
    check "$script_name (a) unconfigured -> exit 0 + not-configured message" 0
  else
    echo "$out_a" >&2
    check "$script_name (a) unconfigured -> exit 0 + not-configured message" 1
  fi

  # --- (b) $var_name="true" -> exit 0 ---
  printf '%s="true"\n' "$var_name" > "$fixture/.mc/stack.conf"
  set +e
  out_b="$(cd "$fixture" && bash "scripts/$script_name" 2>&1)"
  rc_b=$?
  set -e
  if [ "$rc_b" -eq 0 ]; then
    check "$script_name (b) $var_name=true -> exit 0" 0
  else
    echo "$out_b" >&2
    check "$script_name (b) $var_name=true -> exit 0" 1
  fi

  # --- (c) $var_name="false" -> 非ゼロ終了 ---
  printf '%s="false"\n' "$var_name" > "$fixture/.mc/stack.conf"
  set +e
  out_c="$(cd "$fixture" && bash "scripts/$script_name" 2>&1)"
  rc_c=$?
  set -e
  if [ "$rc_c" -ne 0 ]; then
    check "$script_name (c) $var_name=false -> nonzero exit" 0
  else
    echo "$out_c" >&2
    check "$script_name (c) $var_name=false -> nonzero exit" 1
  fi

  rm -rf "$fixture"
  trap - EXIT
done

echo ""
echo "summary: ${pass_count} passed, ${fail_count} failed"

if [ "$fail_count" -gt 0 ]; then
  exit 1
fi

echo "PASS: all 5 gate dispatchers behave as configured (skip/pass/fail contract)"
