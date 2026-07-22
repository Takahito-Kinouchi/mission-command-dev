#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/enforce-superpowers-mandate.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

# テスト 1: 正常ケース — mandate 4 行が stdout に出る
settings_ok="$tmpdir/settings_ok.json"
cat >"$settings_ok" <<'EOF'
{
  "enabledPlugins": {
    "superpowers@superpowers-marketplace": true
  }
}
EOF

fake_repo="$tmpdir/repo"
mkdir -p "$fake_repo/scripts" "$fake_repo/.claude"
cp "$SCRIPT" "$fake_repo/scripts/enforce-superpowers-mandate.sh"
cp "$settings_ok" "$fake_repo/.claude/settings.json"

output="$(bash "$fake_repo/scripts/enforce-superpowers-mandate.sh" 2>/dev/null)"
if ! printf '%s\n' "$output" | grep -q "superpowers mandate: subagent delegation is REQUIRED"; then
  echo "test 1 failed: mandate not in stdout" >&2
  echo "output was: $output" >&2
  exit 1
fi
if ! printf '%s\n' "$output" | grep -q "superpowers plugin is configured and ready"; then
  echo "test 1 failed: ready message not in stdout" >&2
  exit 1
fi
echo "test 1 ok: mandate output present"

# テスト 2: 設定ファイルなし — warning が stderr に出て exit 0
fake_no_settings="$tmpdir/repo_no_settings"
mkdir -p "$fake_no_settings/scripts"
cp "$SCRIPT" "$fake_no_settings/scripts/enforce-superpowers-mandate.sh"

if ! stderr_output="$(bash "$fake_no_settings/scripts/enforce-superpowers-mandate.sh" 2>&1 >/dev/null)"; then
  echo "test 2 failed: should exit 0 when settings.json missing" >&2
  exit 1
fi
if ! printf '%s\n' "$stderr_output" | grep -q "not found"; then
  echo "test 2 failed: missing settings warning not emitted" >&2
  echo "stderr was: $stderr_output" >&2
  exit 1
fi
echo "test 2 ok: missing settings.json handled gracefully"

# テスト 3: superpowers が enabledPlugins にない — warning が stderr に出て exit 0
settings_no_sp="$tmpdir/settings_no_sp.json"
cat >"$settings_no_sp" <<'EOF'
{
  "enabledPlugins": {
    "other-plugin@somewhere": true
  }
}
EOF
fake_no_sp="$tmpdir/repo_no_sp"
mkdir -p "$fake_no_sp/scripts" "$fake_no_sp/.claude"
cp "$SCRIPT" "$fake_no_sp/scripts/enforce-superpowers-mandate.sh"
cp "$settings_no_sp" "$fake_no_sp/.claude/settings.json"

if ! stderr3="$(bash "$fake_no_sp/scripts/enforce-superpowers-mandate.sh" 2>&1 >/dev/null)"; then
  echo "test 3 failed: should exit 0 when superpowers not configured" >&2
  exit 1
fi
if ! printf '%s\n' "$stderr3" | grep -q "not enabled"; then
  echo "test 3 failed: not-enabled warning not emitted" >&2
  echo "stderr was: $stderr3" >&2
  exit 1
fi
echo "test 3 ok: unconfigured superpowers handled gracefully"

# テスト 4: superpowers が false — warning が stderr に出て exit 0
settings_false="$tmpdir/settings_false.json"
cat >"$settings_false" <<'EOF'
{
  "enabledPlugins": {
    "superpowers@superpowers-marketplace": false
  }
}
EOF
fake_false="$tmpdir/repo_false"
mkdir -p "$fake_false/scripts" "$fake_false/.claude"
cp "$SCRIPT" "$fake_false/scripts/enforce-superpowers-mandate.sh"
cp "$settings_false" "$fake_false/.claude/settings.json"

if ! stderr4="$(bash "$fake_false/scripts/enforce-superpowers-mandate.sh" 2>&1 >/dev/null)"; then
  echo "test 4 failed: should exit 0 when superpowers is false" >&2
  exit 1
fi
if ! printf '%s\n' "$stderr4" | grep -q "not enabled"; then
  echo "test 4 failed: false-value warning not emitted" >&2
  echo "stderr was: $stderr4" >&2
  exit 1
fi
echo "test 4 ok: superpowers=false handled gracefully"

echo "enforce-superpowers-mandate test: ok"
