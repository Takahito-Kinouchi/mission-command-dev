#!/bin/bash
set -euo pipefail

# Claude Code プラグイン（superpowers / frontend-design 等）をリモート実行環境で
# 冪等に再インストールする SessionStart ブートストラップ。
# 既存 bootstrap-gitleaks.sh / bootstrap-lychee.sh と同じ流儀:
#   - リモート環境（CLAUDE_CODE_REMOTE=true）以外では何もしない。ローカルの
#     プラグイン構成を尊重する。
#   - すでに導入済みなら何もしない（冪等）。
#   - 取得失敗は stderr に明示するが、セッション全体は止めない（exit 0）。
#
# なぜ必要か:
#   リモートコンテナはセッションごとにまっさらにクローンされる。プラグインの
#   「有効化指定」(.claude/settings.json の enabledPlugins) は repo にコミット
#   され残るが、プラグイン本体（skills/agents）は ~/.claude 配下に展開されるため
#   コールドスタートでは消える。enabledPlugins を正本に、本体を毎回入れ直す。
#
# 正本は .claude/settings.json の enabledPlugins。ここへ "name@marketplace" を
# true で足せば、リモートでも自動でインストールされる（このスクリプトは個別
# プラグイン名をハードコードしない）。
#
# 注意（適用タイミング）: プラグインは Claude Code 起動時にロードされる。コールド
# スタントの初回セッションでは本フックがインストールしても当該セッションでは未
# ロードのことがある（次セッションから有効）。コンテナ状態はフック完了後に
# キャッシュされるため、以降のセッションでは即ロードされる。

# リモート環境以外（ローカル開発）では何もしない。
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

# claude CLI が無ければ何もできない（存在しないはずだが防御的に）。
if ! command -v claude >/dev/null 2>&1; then
  echo "warning: claude CLI not found; skip plugin bootstrap" >&2
  exit 0
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SETTINGS="$REPO_ROOT/.claude/settings.json"

if [ ! -f "$SETTINGS" ]; then
  echo "plugin bootstrap: $SETTINGS not found — skip" >&2
  exit 0
fi

# enabledPlugins のうち値が true のキー（"name@marketplace"）を列挙する。
# node はリモート環境に常設（package.json engines: node>=22）。
plugins="$(node -e '
  const s = require(process.argv[1]);
  const e = (s && s.enabledPlugins) || {};
  for (const [k, v] of Object.entries(e)) if (v) console.log(k);
' "$SETTINGS" 2>/dev/null || true)"

if [ -z "$plugins" ]; then
  echo "plugin bootstrap: no enabledPlugins in settings — nothing to do"
  exit 0
fi

# 既存インストール一覧（grep で存在チェックして再取得を避ける）。
installed="$(claude plugin list 2>/dev/null || true)"

rc=0
while IFS= read -r p; do
  [ -n "$p" ] || continue
  if printf '%s\n' "$installed" | grep -qF "$p"; then
    echo "plugin already installed: $p"
    continue
  fi
  echo "installing plugin: $p"
  if ! claude plugin install "$p"; then
    echo "warning: failed to install plugin '$p' (network policy?)" >&2
    rc=1
  fi
done <<EOF
$plugins
EOF

if [ "$rc" -ne 0 ]; then
  echo "plugin bootstrap: some plugins failed to install (see warnings above)" >&2
fi

# セッションは止めない（CI/pre-commit 側はプラグインに依存しない）。
exit 0
