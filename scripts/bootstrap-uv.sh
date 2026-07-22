#!/bin/bash
set -euo pipefail

# uv/uvx（astral-sh/uv）を冪等に導入する。リモート/ローカル両環境で動作。
# Serena MCP サーバー（.mcp.json）の起動コマンドが uvx に依存するため、
# uvx が無い環境でも Serena が起動できるようこのフックで先に導入する。
# 既存 scripts/bootstrap-gitleaks.sh / bootstrap-lychee.sh と同じ流儀:
#   - すでに導入済みなら何もしない（存在チェックのログだけ出す）
#   - 取得失敗は明示エラーを stderr に出すが、セッション全体は止めない（exit 0）
# curl | sh のような公式インストーラは使わず（サプライチェーン上の理由で本リポジトリは
# 避ける方針）、GitHub Releases から版固定のプリビルドバイナリを取得する。

# 版は固定する（再現性確保）。更新時はここだけ変える。
UV_VERSION="0.8.17"

# すでに uv と uvx の両方があれば存在チェックのログだけ出して終了（冪等）。
if command -v uv >/dev/null 2>&1 && command -v uvx >/dev/null 2>&1; then
  echo "uv already installed: $(uv --version 2>&1 | head -n1)"
  exit 0
fi

# アーキテクチャ判定（uv の資産名 = target triple へマップ）。
arch="$(uname -m)"
case "$arch" in
  x86_64 | amd64) uv_arch="x86_64" ;;
  aarch64 | arm64) uv_arch="aarch64" ;;
  *)
    echo "warning: unsupported arch '$arch' for uv bootstrap; skipping" >&2
    exit 0
    ;;
esac

# OS 判定（uv の資産名 = target triple へマップ。gnu/darwin のみ対応）。
os="$(uname -s)"
case "$os" in
  Linux) triple="${uv_arch}-unknown-linux-gnu" ;;
  Darwin) triple="${uv_arch}-apple-darwin" ;;
  *)
    echo "warning: unsupported platform '$os' for uv bootstrap; skipping" >&2
    exit 0
    ;;
esac

asset="uv-${triple}.tar.gz"
# uv のリリースタグは gitleaks/lychee と異なり "v" 接頭辞を付けない（例: 0.8.17）。
url="https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/${asset}"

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

echo "installing uv v${UV_VERSION} ($asset) -> $bindir"
if ! curl -fsSL -m 60 "$url" -o "$tmpdir/uv.tar.gz"; then
  echo "error: failed to download uv from $url (network policy?)" >&2
  exit 0 # セッションは止めない。uv/uvx 不在は Serena 起動時に明示エラーとして現れる。
fi

# gitleaks/lychee は単一メンバー名を指定して展開範囲を絞れるが、uv はアーカイブ
# レイアウトが安定しない（後述）ため展開範囲を絞れない。代わりに、展開前にメンバー名を
# 検査し、絶対パスや ".." を含むパストラバーサル（zip-slip）が無いことを確認してから
# 展開する（tmpdir の外へ書き込ませない）。
if tar -tzf "$tmpdir/uv.tar.gz" | grep -qE '^/|(^|/)\.\.(/|$)'; then
  echo "error: uv archive contains unsafe paths (absolute or '..'); aborting install" >&2
  exit 0
fi

tar -xzf "$tmpdir/uv.tar.gz" -C "$tmpdir"

# 資産のレイアウトはリリースにより「アーカイブ直下」または「target triple 名の
# サブディレクトリ配下」のどちらもあり得るため、両方に対応できるよう探索する
# （maxdepth 2 = 1階層のサブディレクトリまで）。
uv_bin="$(find "$tmpdir" -maxdepth 2 -type f -name uv | head -n1)"
uvx_bin="$(find "$tmpdir" -maxdepth 2 -type f -name uvx | head -n1)"

if [ -z "$uv_bin" ] || [ -z "$uvx_bin" ]; then
  echo "error: uv/uvx binary not found after extracting $asset" >&2
  exit 0
fi

$SUDO install -m 0755 "$uv_bin" "$bindir/uv"
$SUDO install -m 0755 "$uvx_bin" "$bindir/uvx"

# ~/.local/bin が PATH に無いと解決できないので案内する。
case ":$PATH:" in
  *":$bindir:"*) : ;;
  *) echo "note: add '$bindir' to PATH to use uv/uvx (e.g. export PATH=\"$bindir:\$PATH\")" >&2 ;;
esac

# 存在チェック(受け入れ条件: SessionStart 後にバージョンが解決する)。
if "$bindir/uv" --version >/dev/null 2>&1; then
  echo "uv installed: $("$bindir/uv" --version 2>&1 | head -n1)"
else
  echo "warning: uv installation could not be verified" >&2
fi
