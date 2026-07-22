#!/bin/bash
set -euo pipefail

# gitleaks による機密スキャンの唯一の入口。
# pre-commit（手元）と CI（必須チェック）が同じこのスクリプトを呼び、
# 同一エンジン・同一の標準ルールセットで結果を一致させる。
#
# モード:
#   staged … pre-commit 用。ステージ済み差分のみ走査。
#   full   … CI 用（既定）。リポジトリ全体を走査。
#
# gitleaks が無ければ暗黙スキップせず明示エラーで exit 1（ROE §5）。
# 検出時は gitleaks の非ゼロ終了をそのまま伝播して fail させる。
# --redact で秘密自体をログに出さない（ROE §2「生ログを貼らない」）。

mode="${1:-full}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v gitleaks >/dev/null 2>&1; then
  echo "error: gitleaks not found on PATH. Run scripts/bootstrap-gitleaks.sh first." >&2
  exit 1
fi

# リポジトリ直下に設定があれば明示的に使う（標準ルール＋テストフィクスチャの allowlist）。
config_args=()
if [ -f "$REPO_ROOT/.gitleaks.toml" ]; then
  config_args=(--config "$REPO_ROOT/.gitleaks.toml")
fi

case "$mode" in
  staged)
    exec gitleaks protect --staged --redact --verbose --source "$REPO_ROOT" "${config_args[@]}"
    ;;
  full)
    exec gitleaks detect --redact --verbose --source "$REPO_ROOT" "${config_args[@]}"
    ;;
  *)
    echo "usage: $0 [staged|full]" >&2
    exit 2
    ;;
esac
