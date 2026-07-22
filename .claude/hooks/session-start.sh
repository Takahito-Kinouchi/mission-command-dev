#!/bin/bash
set -euo pipefail

# Claude Code on the web（リモート実行環境）向けの SessionStart フック。
# gh CLI を冪等にインストールする。ローカル環境では既存の gh を尊重し何もしない。
# 同期実行（async ではない）。コンテナ状態はフック完了後にキャッシュされるため、
# 一度入れれば以降のセッションは下の存在チェックで即 return する。

# リモート環境以外（ローカル開発）では何もしない。
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

# すでに gh があれば何もしない（冪等）。
if command -v gh >/dev/null 2>&1; then
  exit 0
fi

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  SUDO="sudo"
fi

if command -v apt-get >/dev/null 2>&1; then
  # update はベストエフォート（一部 PPA が 403 を返してもフックを止めない）。
  # パッケージリストはコンテナにキャッシュ済みのため update 無しでも install できる。
  $SUDO apt-get update -y || true
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y gh
fi

if command -v gh >/dev/null 2>&1; then
  echo "gh installed: $(gh --version | head -n1)"
else
  echo "warning: gh installation failed" >&2
fi
