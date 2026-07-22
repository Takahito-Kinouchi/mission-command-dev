#!/bin/bash
set -euo pipefail

# ローカル/リモート環境の git hooks を冪等に配線する。
# 失敗してもセッション全体は止めない。各 gate は実行時に不足を明示 fail させる。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL_PRE_COMMIT=1

usage() {
  echo "usage: $0 [--no-install] [--repo <path>]" >&2
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --no-install)
      INSTALL_PRE_COMMIT=0
      shift
      ;;
    --repo)
      if [ "$#" -lt 2 ]; then
        usage
        exit 2
      fi
      REPO_ROOT="$2"
      shift 2
      ;;
    *)
      usage
      exit 2
      ;;
  esac
done

install_pre_commit() {
  if command -v pre-commit >/dev/null 2>&1; then
    return 0
  fi

  if [ "$INSTALL_PRE_COMMIT" -eq 0 ]; then
    return 0
  fi

  if command -v pipx >/dev/null 2>&1; then
    echo "installing pre-commit with pipx"
    pipx install pre-commit || true
  elif command -v python3 >/dev/null 2>&1; then
    echo "installing pre-commit with python3 -m pip --user"
    python3 -m pip install --user pre-commit || true
  elif command -v python >/dev/null 2>&1; then
    echo "installing pre-commit with python -m pip --user"
    python -m pip install --user pre-commit || true
  fi
}

install_pre_commit

if ! command -v pre-commit >/dev/null 2>&1; then
  echo "warning: pre-commit not found; git hooks were not installed." >&2
  echo "warning: install pre-commit, then run scripts/bootstrap-dev-hooks.sh." >&2
  exit 0
fi

if ! git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
  echo "warning: $REPO_ROOT is not a git repository; git hooks were not installed." >&2
  exit 0
fi

cd "$REPO_ROOT"

if ! pre-commit install --install-hooks; then
  echo "warning: failed to install pre-commit hook; continuing." >&2
  exit 0
fi

if ! pre-commit install --hook-type commit-msg; then
  echo "warning: failed to install commit-msg hook; continuing." >&2
  exit 0
fi

if ! pre-commit install --hook-type pre-push; then
  echo "warning: failed to install pre-push hook; continuing." >&2
  exit 0
fi

echo "dev hooks installed: pre-commit, commit-msg, pre-push"
