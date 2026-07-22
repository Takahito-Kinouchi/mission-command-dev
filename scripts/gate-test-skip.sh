#!/bin/bash
set -euo pipefail

# テスト無効化／意図的スキップ禁止の機械ゲート。
#
# モード:
#   staged [paths...]  … pre-commit 用。引数があればそのパスのみ、なければ staged diff を走査。
#   full [paths...]    … CI / SessionStart 用。引数があればそのパスのみ、なければ tracked files を走査。
#   commit-msg <file>  … commit-msg 用。Git の commit message を検査し、[skip ci] 系の明示スキップを止める。
#
# 対象:
#   - テスト API の意図的スキップ/集中実行: test.skip / describe.skip / it.skip / .only / xit / fit / fdescribe
#   - CI の明示スキップ: [skip ci], [ci skip], skip-checks:true 系
#
# docs/ は説明用途で例示がありうるため対象外にする。コード・テスト・設定ファイルを対象に、
# 見かけ上 green を作るための「握りつぶし」を止める。

mode="${1:-full}"
shift || true

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

test_skip_re='(^|[^[:alnum:]_])((describe|it|test|suite)\.(skip|only)|fit|fdescribe|xit)[[:space:]]*\('
ci_skip_re='(\[skip[[:space:]]*ci\]|\[ci[[:space:]]*skip\]|skip[-[:space:]]*checks:[[:space:]]*true|skip[[:space:]]+ci|ci[[:space:]]+skip)'

is_scan_target() {
  case "$1" in
    docs/*|*.md|*.mdx|*.rst)
      return 1
      ;;
    .github/workflows/*.yml|.github/workflows/*.yaml)
      return 0
      ;;
    *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.mts|*.cts|*.vue|*.json|*.yml|*.yaml|*.sh)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

report_skip_match() {
  local file="$1"
  local line_no="$2"
  local line_text="$3"

  echo "guard: intentional test skip detected: $file:$line_no: $line_text" >&2
}

scan_file() {
  local file="$1"

  if [ ! -f "$file" ]; then
    return 0
  fi

  if ! is_scan_target "$file"; then
    return 0
  fi

  local matched=0
  local line_no=0
  local line_text
  local trimmed

  while IFS= read -r line_text || [ -n "$line_text" ]; do
    line_no=$((line_no + 1))
    trimmed="${line_text#"${line_text%%[![:space:]]*}"}"

    case "$trimmed" in
      ''|'//'*|'#'*|'<!--'*|'*'*)
        continue
        ;;
    esac

    if printf '%s\n' "$line_text" | grep -Eq "$test_skip_re"; then
      report_skip_match "$file" "$line_no" "$line_text"
      matched=1
    fi
  done <"$file"

  return "$matched"
}

scan_paths() {
  local file
  local violations=0

  for file in "$@"; do
    if scan_file "$file"; then
      :
    else
      violations=$((violations + 1))
    fi
  done

  [ "$violations" -eq 0 ]
}

collect_staged_files() {
  git -C "$REPO_ROOT" diff --cached --name-only --diff-filter=ACMR
}

collect_tracked_files() {
  git -C "$REPO_ROOT" ls-files
}

scan_message_file() {
  local file="$1"

  if [ ! -f "$file" ]; then
    echo "error: commit message file not found: $file" >&2
    return 2
  fi

  if grep -nEqi "$ci_skip_re" "$file"; then
    echo "guard: commit message contains a CI skip token ($file)." >&2
    echo "guard: remove [skip ci] / [ci skip] / skip-checks:true before committing." >&2
    echo "guard: this keeps CI from being skipped and producing a fake green." >&2
    return 1
  fi

  echo "guard: commit message has no CI skip token — ok"
  return 0
}

case "$mode" in
  staged)
    if [ "$#" -gt 0 ]; then
      scan_paths "$@"
      exit $?
    fi

    staged_files=()
    while IFS= read -r file; do
      [ -n "$file" ] && staged_files+=("$file")
    done < <(collect_staged_files)
    if [ "${#staged_files[@]}" -eq 0 ]; then
      echo "guard: no staged files to scan — skip (pass)"
      exit 0
    fi

    if scan_paths "${staged_files[@]}"; then
      echo "guard: staged files contain no intentional test skips — ok"
      exit 0
    fi

    echo "guard: intentional test skip found. Remove the skip or justify the test rewrite in the PR." >&2
    exit 1
    ;;

  full)
    if [ "$#" -gt 0 ]; then
      scan_paths "$@"
      exit $?
    fi

    tracked_files=()
    while IFS= read -r file; do
      [ -n "$file" ] && tracked_files+=("$file")
    done < <(collect_tracked_files)
    if [ "${#tracked_files[@]}" -eq 0 ]; then
      echo "guard: no tracked files to scan — skip (pass)"
      exit 0
    fi

    if scan_paths "${tracked_files[@]}"; then
      echo "guard: tracked files contain no intentional test skips — ok"
      exit 0
    fi

    echo "guard: intentional test skip found. Remove the skip or justify the test rewrite in the PR." >&2
    exit 1
    ;;

  commit-msg)
    msg_file="${1:-}"
    if [ -z "$msg_file" ]; then
      echo "usage: $0 commit-msg <message-file>" >&2
      exit 2
    fi
    scan_message_file "$msg_file"
    ;;

  *)
    echo "usage: $0 [staged|full|commit-msg]" >&2
    exit 2
    ;;
esac
