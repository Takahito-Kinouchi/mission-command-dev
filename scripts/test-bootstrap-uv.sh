#!/bin/bash
set -euo pipefail

# scripts/bootstrap-uv.sh の受け入れテスト。
# scripts/test-bootstrap-dev-hooks.sh と同じ流儀:
#   - 実ネットワークには触れず、tmpdir に用意した偽 PATH / 偽バイナリでシナリオを再現する。
#
# 検証内容:
#   (a) uv と uvx が既に PATH 上にある → 何もインストールせず即終了（冪等）
#   (b) ネットワーク不通（curl が必ず失敗する偽物）→ セッションを止めず警告を出して exit 0
#   (c) ダウンロードした tar.gz にパストラバーサル（"../"）を含むメンバーがある
#       → 展開せず警告を出して exit 0（zip-slip 対策のガード）

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/bootstrap-uv.sh"

if [ ! -x "$SCRIPT" ]; then
  echo "error: bootstrap script is not executable: $SCRIPT" >&2
  exit 1
fi

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

# --- (a) uv/uvx が既に導入済みなら no-op で即終了する ---
fakebin_a="$tmpdir/bin-a"
mkdir -p "$fakebin_a"

cat >"$fakebin_a/uv" <<'EOF'
#!/bin/bash
echo "uv 0.0.0-fake (fake)"
EOF
chmod +x "$fakebin_a/uv"

cat >"$fakebin_a/uvx" <<'EOF'
#!/bin/bash
echo "uvx 0.0.0-fake (fake)"
EOF
chmod +x "$fakebin_a/uvx"

# fakebin_a を優先しつつ実系の coreutils（head 等）も解決できる PATH にする
# （既存チェック分岐は curl 等を使わないため fakebin_a 単独で十分だが、
#   バージョン表示の内部処理が head に依存するため実系 PATH も足しておく）。
if ! out_a="$(PATH="$fakebin_a:/usr/bin:/bin" "$SCRIPT" 2>&1)"; then
  echo "$out_a" >&2
  fail "(a) expected exit 0 when uv/uvx already present"
fi

if ! printf '%s\n' "$out_a" | grep -q "already installed"; then
  echo "$out_a" >&2
  fail "(a) expected an 'already installed' no-op message"
fi
echo "OK (a): no-op when uv/uvx already on PATH"

# --- (b) ダウンロード失敗（ネットワーク不通）はセッションを止めない ---
fakebin_b="$tmpdir/bin-b"
mkdir -p "$fakebin_b"

# command -v で解決される curl/tar/uname/find/mktemp/install 等は素通しし、
# curl だけ常に失敗する偽物に差し替える（ネットワーク不通を再現）。
cat >"$fakebin_b/curl" <<'EOF'
#!/bin/bash
echo "curl: (7) Couldn't connect to server (fake offline)" >&2
exit 7
EOF
chmod +x "$fakebin_b/curl"

fake_home="$tmpdir/home-b"
mkdir -p "$fake_home"

if ! out_b="$(PATH="$fakebin_b:/usr/bin:/bin" HOME="$fake_home" "$SCRIPT" 2>&1)"; then
  echo "$out_b" >&2
  fail "(b) expected exit 0 (non-fatal) when download fails"
fi

if ! printf '%s\n' "$out_b" | grep -q "failed to download uv"; then
  echo "$out_b" >&2
  fail "(b) expected a clear download-failure warning"
fi
echo "OK (b): download failure is a non-fatal warning, session not blocked"

# --- (c) パストラバーサルを含む tar.gz は展開せず安全側で止まる ---
fakebin_c="$tmpdir/bin-c"
mkdir -p "$fakebin_c"

# 悪意あるメンバー名（"../evil"）を含む tar.gz を用意する。
evil_src="$tmpdir/evil-src"
mkdir -p "$evil_src/sub"
echo "evil payload" >"$evil_src/sub/payload"
evil_tar="$tmpdir/evil.tar.gz"
tar -czf "$evil_tar" -C "$evil_src" --transform 's,^sub/payload,../evil,' sub/payload

# 偽 curl は -o で指定された出力先へ、この悪意ある tar.gz を「ダウンロード成功」として置く。
cat >"$fakebin_c/curl" <<EOF
#!/bin/bash
out=""
prev=""
for arg in "\$@"; do
  if [ "\$prev" = "-o" ]; then
    out="\$arg"
  fi
  prev="\$arg"
done
cp "$evil_tar" "\$out"
EOF
chmod +x "$fakebin_c/curl"

fake_home_c="$tmpdir/home-c"
mkdir -p "$fake_home_c"

if ! out_c="$(PATH="$fakebin_c:/usr/bin:/bin" HOME="$fake_home_c" "$SCRIPT" 2>&1)"; then
  echo "$out_c" >&2
  fail "(c) expected exit 0 (non-fatal) when the archive contains unsafe paths"
fi

if ! printf '%s\n' "$out_c" | grep -q "unsafe paths"; then
  echo "$out_c" >&2
  fail "(c) expected a clear 'unsafe paths' warning"
fi
echo "OK (c): path-traversal archive is rejected before extraction"

echo "PASS: bootstrap-uv is idempotent and non-fatal on failure"
