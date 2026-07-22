#!/bin/bash
set -euo pipefail

# gitleaks（機密スキャナ）を冪等に導入する。リモート/ローカル両環境で動作。
# 既存 .claude/hooks/session-start.sh（gh 導入）と同じ流儀:
#   - すでに導入済みなら何もしない（存在チェックのログだけ出す）
#   - 取得失敗は明示エラーを stderr に出すが、セッション全体は止めない（exit 0）
# secret 検出は gitleaks の標準ルールセットで行う（カスタムルールは持たない）。
# 外部レジストリには依存せず、GitHub Releases から版固定のバイナリを取得する。

# 版は固定する（再現性確保）。更新時はここだけ変える。
GITLEAKS_VERSION="8.30.1"

# すでに gitleaks があれば存在チェックのログだけ出して終了（冪等）。
if command -v gitleaks >/dev/null 2>&1; then
  echo "gitleaks already installed: $(gitleaks version 2>&1 | head -n1)"
  exit 0
fi

# アーキテクチャ判定（gitleaks の資産名へマップ）。
arch="$(uname -m)"
case "$arch" in
  x86_64 | amd64) gl_arch="x64" ;;
  aarch64 | arm64) gl_arch="arm64" ;;
  *)
    echo "warning: unsupported arch '$arch' for gitleaks bootstrap; skipping" >&2
    exit 0
    ;;
esac

os="$(uname -s | tr '[:upper:]' '[:lower:]')"
asset="gitleaks_${GITLEAKS_VERSION}_${os}_${gl_arch}.tar.gz"
url="https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/${asset}"

# 配置先: 書き込めれば /usr/local/bin、無理なら ~/.local/bin。
if [ -w /usr/local/bin ] || { [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; }; then
  bindir="/usr/local/bin"
  SUDO=""
  [ -w "$bindir" ] || SUDO="sudo"
else
  bindir="${HOME}/.local/bin"
  SUDO=""
  mkdir -p "$bindir"
fi

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

echo "installing gitleaks v${GITLEAKS_VERSION} ($asset) -> $bindir"
if ! curl -fsSL -m 60 "$url" -o "$tmpdir/gitleaks.tar.gz"; then
  echo "error: failed to download gitleaks from $url (network policy?)" >&2
  exit 0 # セッションは止めない。CI/pre-commit 側は scan で gitleaks 不在を明示 fail させる。
fi

tar -xzf "$tmpdir/gitleaks.tar.gz" -C "$tmpdir" gitleaks
$SUDO install -m 0755 "$tmpdir/gitleaks" "$bindir/gitleaks"

# ~/.local/bin が PATH に無いと解決できないので案内する。
case ":$PATH:" in
  *":$bindir:"*) : ;;
  *) echo "note: add '$bindir' to PATH to use gitleaks (e.g. export PATH=\"$bindir:\$PATH\")" >&2 ;;
esac

# 存在チェック（受け入れ条件: SessionStart 後にバージョンが解決する）。
if "$bindir/gitleaks" version >/dev/null 2>&1; then
  echo "gitleaks installed: $("$bindir/gitleaks" version 2>&1 | head -n1)"
else
  echo "warning: gitleaks installation could not be verified" >&2
fi
