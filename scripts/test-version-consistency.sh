#!/bin/bash
set -euo pipefail

# バージョン整合性の受け入れテスト（release.yml がタグ作成前のゲートとして呼ぶ）。
#
# 検証内容:
#   (a) plugins/mission-command/.claude-plugin/plugin.json の version が SemVer 形式
#   (b) 同 version と .claude-plugin/marketplace.json の version が一致
#   (c) 同 version と marketplace.json の .plugins[0].version が一致
#   (d) CHANGELOG.md に `## [<version>]` セクションが存在する
#
# jq が無い環境では明示エラーで exit 1（暗黙スキップしない。gate-link-check.sh と同じ流儀）。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

PLUGIN_JSON="plugins/mission-command/.claude-plugin/plugin.json"
MARKETPLACE_JSON=".claude-plugin/marketplace.json"
CHANGELOG="CHANGELOG.md"

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq not found on PATH." >&2
  exit 1
fi

for f in "$PLUGIN_JSON" "$MARKETPLACE_JSON" "$CHANGELOG"; do
  if [ ! -f "$f" ]; then
    echo "FAIL: required file not found: $f" >&2
    exit 1
  fi
done

fail_count=0

check() {
  local desc="$1"
  local ok="$2"
  if [ "$ok" = "0" ]; then
    echo "OK: $desc"
  else
    echo "FAIL: $desc" >&2
    fail_count=$((fail_count + 1))
  fi
}

plugin_version="$(jq -r '.version' "$PLUGIN_JSON")"
marketplace_version="$(jq -r '.version' "$MARKETPLACE_JSON")"
marketplace_plugin_version="$(jq -r '.plugins[0].version' "$MARKETPLACE_JSON")"

echo "plugin.json version:              $plugin_version"
echo "marketplace.json version:         $marketplace_version"
echo "marketplace.json plugins[0].version: $marketplace_plugin_version"

# (a) SemVer 形式チェック（major.minor.patch。プレリリース/ビルドメタは今回のスコープ外）。
semver_regex='^[0-9]+\.[0-9]+\.[0-9]+$'
if [[ "$plugin_version" =~ $semver_regex ]]; then
  check "plugin.json version matches SemVer ($plugin_version)" 0
else
  check "plugin.json version matches SemVer ($plugin_version)" 1
fi

# (b) plugin.json と marketplace.json のトップレベル version 一致
if [ "$plugin_version" = "$marketplace_version" ]; then
  check "plugin.json version == marketplace.json version" 0
else
  check "plugin.json version == marketplace.json version" 1
fi

# (c) marketplace.json の plugins[0].version 一致
if [ "$plugin_version" = "$marketplace_plugin_version" ]; then
  check "plugin.json version == marketplace.json .plugins[0].version" 0
else
  check "plugin.json version == marketplace.json .plugins[0].version" 1
fi

# (d) CHANGELOG.md に該当バージョンのセクションが存在する
changelog_heading="## [$plugin_version]"
if grep -qF "$changelog_heading" "$CHANGELOG"; then
  check "CHANGELOG.md has a section for $changelog_heading" 0
else
  check "CHANGELOG.md has a section for $changelog_heading" 1
fi

echo ""
if [ "$fail_count" -gt 0 ]; then
  echo "FAIL: version consistency check found ${fail_count} issue(s)" >&2
  exit 1
fi

echo "PASS: plugin.json / marketplace.json / CHANGELOG.md versions are consistent ($plugin_version)"
