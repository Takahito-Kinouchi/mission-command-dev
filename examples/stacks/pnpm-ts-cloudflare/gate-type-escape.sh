#!/bin/bash
set -euo pipefail

# 型逃げ（TypeScript の "as" 濫用等）検出ゲートの唯一の入口。CI で実行する
# （Issue #229「TypeScript の型逃げを削減し、`as` を境界に閉じ込める」の再発防止）。
#
# 追跡対象の *.ts/*.tsx/*.vue/*.js/*.mjs/*.cjs（git ls-files。node_modules/dist/lockfile 等は
# 未追跡のため自然に除外される）を走査し、以下を検出したら fail させる:
#   - `as any`
#   - `as unknown as`
#   - `@ts-ignore`
#   - `eslint-disable-next-line @typescript-eslint/no-explicit-any`
#   - `eslint-disable-line @typescript-eslint/no-explicit-any`
#   - 理由コメントの無い裸の `@ts-expect-error`（同一行に説明が続かないもの）
#   - 行末が裸の `as` で終わる行（`as\n  any` / `as\n  unknown as Foo` のような
#     フォーマッタ起因の行分割による検出逃れの可能性がある、というヒューリスティック検出。
#     手動レビューが必要な候補として警告するだけで、必ずしも型逃げそのものではない。
#     行単位の走査である以上、3行以上に分割される・空白の挟み方を変える等の
#     さらなる逃れ方は検出できない best-effort な対策であることに留意する
#     （gate-sql-guard.sh が自身の検出範囲の限界を明記しているのと同じ姿勢）。
#
# `as any` 検出は、行全体が `//` コメントである行（先頭空白を除いた残りが `//` で始まる行）を
# スキップしてから判定する（gate-sql-guard.sh が `^[[:space:]]*--` 行を SQL 検出から除外するのと
# 同じ流儀）。ただし実コードの後ろに続く `// as any の話` のようなインラインコメント片は
# スキップしない（コメント部分を除いた行頭側にコードが残っている行は対象のまま）。
#
# 許可したい場合のみ、同一行または直前の非空行に `// type-escape-allow:<理由>` 形式の
# 許可コメントを置く（generic に "type-escape-allow" を含めば許可）。境界越えとして
# 正当化済みの例外（Vitest のモック型付け等）にのみ使うこと（gate-sql-guard.sh の
# `-- roe-allow:<KEYWORD>` と同じ流儀）。
#
# 対象ファイルが 0 件のときは skip して pass（grace no-op、他の gate-*.sh と同じ流儀）。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

files=()
while IFS= read -r file; do
  [ -n "$file" ] && files+=("$file")
done < <(git ls-files -- '*.ts' '*.tsx' '*.vue' '*.js' '*.mjs' '*.cjs')

if [ ${#files[@]} -eq 0 ]; then
  echo "type-escape: no tracked TypeScript/JavaScript sources — skip (pass)"
  exit 0
fi

violations=0

# ts-expect-error の後続コメント（同一行）が空かどうかを判定する。
# 例:
#   // @ts-expect-error 理由             -> ok（理由あり）
#   // @ts-expect-error                  -> ng（裸）
#   const x = 1; // @ts-expect-error     -> ng（裸、末尾にディレクティブのみ）
has_bare_ts_expect_error() {
  local line="$1"
  local after="${line#*@ts-expect-error}"
  # 先頭空白を除去
  after="${after#"${after%%[![:space:]]*}"}"
  [ -z "$after" ]
}

# label:pattern のペアのリスト（拡張正規表現、bash [[ =~ ]] で評価する）。
# 単純な部分文字列/正規表現一致のみで判定できるパターンをここにまとめ、
# 特殊な判定が要る `as any`（語境界）と裸の `@ts-expect-error` は個別に扱う。
simple_checks=(
  "'as unknown as' 検出:as unknown as"
  "'@ts-ignore' 検出:@ts-ignore"
  "'eslint-disable-next-line .../no-explicit-any' 検出:eslint-disable-next-line.*no-explicit-any"
  "'eslint-disable-line .../no-explicit-any' 検出:eslint-disable-line.*no-explicit-any"
)

# label/pattern の分割は固定リストに対して一度だけ行えば十分なため、ファイル×行の
# 二重ループの内側で毎回 ${check%%:*} 等をやり直さないよう、ループの外で一度だけ
# 並列配列に展開しておく（走査対象行数が多いほど効く軽量な最適化）。
check_labels=()
check_patterns=()
for check in "${simple_checks[@]}"; do
  check_labels+=("${check%%:*}")
  check_patterns+=("${check#*:}")
done
check_count=${#simple_checks[@]}

for f in "${files[@]}"; do
  [ -f "$f" ] || continue
  prev_allow=0
  lineno=0
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))

    is_allow=0
    [[ $line == *type-escape-allow* ]] && is_allow=1

    # 行全体が `//` コメントの行（先頭空白を除いた残りが `//` で始まる行）は
    # `as any` の英語散文一致（例: コメント中の "as any"）による誤検知を避けるため除外する。
    # 実コードに続くインラインコメント片（`const x = 1; // as any の話` 等）は
    # 行頭側にコードが残っているため対象外にはならない。
    is_comment_only=0
    [[ $line =~ ^[[:space:]]*// ]] && is_comment_only=1

    is_blank=0
    [[ $line =~ ^[[:space:]]*$ ]] && is_blank=1

    if [ "$is_allow" -eq 0 ] && [ "$prev_allow" -eq 0 ]; then
      if [ "$is_comment_only" -eq 0 ] &&
        [[ $line =~ (^|[^a-zA-Z])as[[:space:]]+any([^a-zA-Z]|$) ]]; then
        echo "type-escape: 'as any' 検出: $f:$lineno: $line"
        violations=$((violations + 1))
      fi

      for ((i = 0; i < check_count; i++)); do
        if [[ $line =~ ${check_patterns[$i]} ]]; then
          echo "type-escape: ${check_labels[$i]}: $f:$lineno: $line"
          violations=$((violations + 1))
        fi
      done

      if [[ $line == *"@ts-expect-error"* ]] && has_bare_ts_expect_error "$line"; then
        echo "type-escape: 理由コメントの無い裸の '@ts-expect-error' 検出: $f:$lineno: $line"
        violations=$((violations + 1))
      fi

      # 行分割による検出逃れのヒューリスティック: コメント行・空行を除き、行末（末尾空白を
      # トリムした後）が語境界つきの裸の `as` で終わる行を要手動レビュー候補として警告する。
      # `as any` / `as unknown as` 等が既に同一行で完結しているケースは上の各 check で
      # 検出済みのはずだが、`as` の直後で改行してキャストの続き（`any` / `unknown as Foo` 等）を
      # 次行に送るフォーマット上のすり抜けを拾うための保険。
      if [ "$is_comment_only" -eq 0 ] && [ "$is_blank" -eq 0 ] &&
        [[ $line =~ (^|[^a-zA-Z])as[[:space:]]*$ ]]; then
        echo "type-escape: line ends with bare 'as' — possible line-split cast evasion: $f:$lineno"
        violations=$((violations + 1))
      fi
    fi

    # 直前の非空行の allow 状態を引き継ぐ（空行はまたいで保持）。
    if [ "$is_blank" -eq 0 ]; then
      prev_allow=$is_allow
    fi
  done <"$f"
done

if [ "$violations" -gt 0 ]; then
  echo "type-escape: found $violations type-escape violation(s). 'as' は境界（Response.json() 直後 /" >&2
  echo "type-escape: localStorage / DOM・フォーム・dataset 参照 / Cloudflare・Vitest のテスト環境の型ギャップ）" >&2
  echo "type-escape: に限定し、正当な理由がある場合のみ同一行または直前の非空行に" >&2
  echo "type-escape: '// type-escape-allow:<理由>' を追記すること。" >&2
  exit 1
fi

echo "type-escape: scanned ${#files[@]} file(s) — no unjustified type escapes (pass)"
