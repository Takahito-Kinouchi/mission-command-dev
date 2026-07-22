#!/bin/bash
set -euo pipefail

# コミットメッセージに Claude-Session URL が含まれていたら機械的に除去する。
# pre-commit の commit-msg フックとして呼ばれる（引数 $1 = commit-msg ファイルパス）。
# セッション URL はセッション固有の一時情報であり git 履歴に残すべきでない（SOP §1-7）。

MSG_FILE="${1:-}"
if [ -z "$MSG_FILE" ]; then
  echo "guard-no-claude-session-url: no message file given" >&2
  exit 1
fi

if [ ! -f "$MSG_FILE" ]; then
  echo "guard-no-claude-session-url: message file not found: $MSG_FILE" >&2
  exit 1
fi

tmp_file="$(mktemp)"
trap 'rm -f "$tmp_file"' EXIT

sed '/claude\.ai\/code\/session/d;/^Claude-Session:/d' "$MSG_FILE" > "$tmp_file"

if ! cmp -s "$MSG_FILE" "$tmp_file"; then
  mv "$tmp_file" "$MSG_FILE"
  echo "guard-no-claude-session-url: stripped Claude-Session URL from commit message" >&2
fi

if ! grep -q '[^[:space:]]' "$MSG_FILE"; then
  echo "Error: commit message became empty after stripping Claude-Session URL." >&2
  echo "Write a substantive commit message before committing." >&2
  exit 1
fi
