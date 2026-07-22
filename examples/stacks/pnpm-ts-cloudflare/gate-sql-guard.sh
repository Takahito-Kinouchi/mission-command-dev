#!/bin/bash
set -euo pipefail

# 破壊的 SQL 検出ゲートの唯一の入口。CI で実行する（ROE §1 の不可逆操作と連動）。
#
# migrations/ 配下の *.sql を走査し、ガード無しの DROP / DELETE / ALTER（語境界・大小無視）を
# 検出したら fail させる。許可したい場合のみ、同一行または直前の非空行に
# `-- roe-allow:<KEYWORD>` 形式のガードコメントを置く（generic に "roe-allow" を含めば許可）。
#
# ただしガードコメントで通しても migrations/ は保護 paths のため、PR テンプレの
# ROE 確認で人間が追認する（自動素通しさせない＝ROE §5）。CODEOWNERS は ADR-0002 で
# 不採用のため、PR テンプレ＋SOP 規律が追認経路となる。
#
# migrations/ 不在 or *.sql 0 件のときは skip して pass（grace no-op）。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

shopt -s nocasematch
files=()
while IFS= read -r file; do
  [ -n "$file" ] && files+=("$file")
done < <(find migrations -type f -name '*.sql' 2>/dev/null)

if [ ${#files[@]} -eq 0 ]; then
  echo "sql-guard: no migrations/**/*.sql — skip (pass)"
  exit 0
fi

# 語境界つきの破壊的キーワード（nocasematch で大小無視）。
kw_re='(^|[^a-zA-Z])(drop|delete|alter)([^a-zA-Z]|$)'
violations=0

for f in "${files[@]}"; do
  prev_allow=0
  lineno=0
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))

    is_allow=0
    [[ $line == *roe-allow* ]] && is_allow=1

    is_comment=0
    [[ $line =~ ^[[:space:]]*-- ]] && is_comment=1

    # FOREIGN KEY 参照アクション（ON DELETE / ON UPDATE）は破壊的 DML ではないため除外。
    # 検査前に該当トークンを無害化して誤検知を防ぐ。
    # nocasematch が bash [[ ]] にのみ作用するため sed で別途対応。大小両方を明示。
    scan_line=$(echo "$line" | sed -E 's/[Oo][Nn][[:space:]]+[Dd][Ee][Ll][Ee][Tt][Ee][[:space:]]*/ON_REF_DEL /g; s/[Oo][Nn][[:space:]]+[Uu][Pp][Dd][Aa][Tt][Ee][[:space:]]*/ON_REF_UPD /g')

    if [[ $is_comment -eq 0 && $scan_line =~ $kw_re ]]; then
      if [ "$is_allow" -eq 0 ] && [ "$prev_allow" -eq 0 ]; then
        echo "sql-guard: unguarded destructive SQL: $f:$lineno: $line"
        violations=$((violations + 1))
      fi
    fi

    # 直前の非空行の allow 状態を引き継ぐ（空行はまたいで保持）。
    if [[ ! $line =~ ^[[:space:]]*$ ]]; then
      prev_allow=$is_allow
    fi
  done <"$f"
done

if [ "$violations" -gt 0 ]; then
  echo "sql-guard: found $violations unguarded destructive statement(s). Add '-- roe-allow:<KEYWORD>' and obtain human追認 (保護 paths) if intentional." >&2
  exit 1
fi

echo "sql-guard: scanned ${#files[@]} migration file(s) — no unguarded DROP/DELETE/ALTER (pass)"
