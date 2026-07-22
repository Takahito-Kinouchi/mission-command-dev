#!/bin/bash
set -euo pipefail

# lychee（リンク切れ検査）を冪等に導入する。リモート/ローカル両環境で動作。
# scripts/bootstrap-gitleaks.sh と同じ流儀:
#   - すでに導入済みなら何もしない（存在チェックのログだけ出す）
#   - 取得失敗は明示エラーを stderr に出すが、セッション全体は止めない（exit 0）
# リンク検査は lychee の既定エンジン＋リポジトリ直下の lychee.toml で行う。
# 外部レジストリには依存せず、GitHub Releases から版固定のバイナリを取得する。

# 版は固定する（再現性確保）。更新時はここだけ変える。
LYCHEE_VERSION="0.15.1"

# すでに実行可能な lychee があれば存在チェックのログだけ出して終了（冪等）。
if command -v lychee >/dev/null 2>&1 && lychee --version >/dev/null 2>&1; then
  echo "lychee already installed: $(lychee --version 2>&1 | head -n1)"
  exit 0
fi

existing_lychee="$(command -v lychee 2>/dev/null || true)"
if [ -n "$existing_lychee" ] && [ "$existing_lychee" = "$HOME/.local/bin/lychee" ]; then
  echo "removing non-working lychee at $existing_lychee"
  rm -f "$existing_lychee" || true
  hash -r 2>/dev/null || true
fi

# アーキテクチャ/OS 判定（lychee の資産名へマップ。target triple 形式）。
arch="$(uname -m)"
os="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$os:$arch" in
  linux:x86_64 | linux:amd64) triple="x86_64-unknown-linux-gnu" ;;
  linux:aarch64 | linux:arm64) triple="aarch64-unknown-linux-gnu" ;;
  darwin:*)
    if command -v brew >/dev/null 2>&1; then
      echo "installing lychee with Homebrew on macOS"
      brew install lychee || true
      if command -v lychee >/dev/null 2>&1 && lychee --version >/dev/null 2>&1; then
        echo "lychee installed: $(lychee --version 2>&1 | head -n1)"
      else
        echo "warning: lychee installation could not be verified" >&2
      fi
    else
      echo "warning: macOS lychee bootstrap requires Homebrew; skipping" >&2
    fi
    exit 0
    ;;
  *)
    echo "warning: unsupported platform '$os/$arch' for lychee bootstrap; skipping" >&2
    exit 0
    ;;
esac

asset="lychee-v${LYCHEE_VERSION}-${triple}.tar.gz"
url="https://github.com/lycheeverse/lychee/releases/download/v${LYCHEE_VERSION}/${asset}"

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

echo "installing lychee v${LYCHEE_VERSION} ($asset) -> $bindir"
if ! curl -fsSL -m 120 "$url" -o "$tmpdir/lychee.tar.gz"; then
  echo "error: failed to download lychee from $url (network policy?)" >&2
  exit 0 # セッションは止めない。CI/pre-commit 側は gate が lychee 不在を明示 fail させる。
fi

tar -xzf "$tmpdir/lychee.tar.gz" -C "$tmpdir" lychee
$SUDO install -m 0755 "$tmpdir/lychee" "$bindir/lychee"

# ~/.local/bin が PATH に無いと解決できないので案内する。
case ":$PATH:" in
  *":$bindir:"*) : ;;
  *) echo "note: add '$bindir' to PATH to use lychee (e.g. export PATH=\"$bindir:\$PATH\")" >&2 ;;
esac

# 存在チェック（受け入れ条件: SessionStart 後にバージョンが解決する）。
if "$bindir/lychee" --version >/dev/null 2>&1; then
  echo "lychee installed: $("$bindir/lychee" --version 2>&1 | head -n1)"
else
  echo "warning: lychee installation could not be verified" >&2
fi
