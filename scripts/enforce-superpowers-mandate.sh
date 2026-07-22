#!/bin/bash
set -euo pipefail

# superpowers サブエージェント委譲の強制ゲート。
# SessionStart フックとして実行し、superpowers が enabledPlugins に設定されているか検証し、
# 委譲強制の mandate を stdout に出力する（→ <system-reminder> としてセッション全文脈に注入）。
# ローカル・リモート両環境で実行する（bootstrap-plugins.sh と異なり環境チェックなし）。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SETTINGS="$REPO_ROOT/.claude/settings.json"

if [ ! -f "$SETTINGS" ]; then
  echo "warning: superpowers mandate: .claude/settings.json not found — cannot verify configuration" >&2
  exit 0
fi

if ! grep -qE '"superpowers@superpowers-marketplace"[[:space:]]*:[[:space:]]*true' "$SETTINGS"; then
  echo "warning: superpowers mandate: superpowers@superpowers-marketplace is not enabled in $SETTINGS" >&2
  echo "warning: superpowers mandate: add it to enabledPlugins to enable subagent delegation" >&2
  exit 0
fi

echo "superpowers mandate: subagent delegation is REQUIRED for all implementation tasks."
echo "superpowers mandate: DO NOT implement directly — invoke Agent tool via superpowers skill."
echo "superpowers mandate: model selection: sonnet=implementation/reasoning, haiku=commands/reporting."
echo "superpowers mandate: superpowers plugin is configured and ready."
