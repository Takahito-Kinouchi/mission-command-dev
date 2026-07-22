#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

fakebin="$tmpdir/bin"
mkdir -p "$fakebin"

cat >"$fakebin/pre-commit" <<'EOF'
#!/bin/bash
set -euo pipefail
printf '%s\t%s\n' "$(pwd)" "$*" >> "$PRE_COMMIT_LOG"
EOF
chmod +x "$fakebin/pre-commit"

git_repo="$tmpdir/repo"
mkdir -p "$git_repo"
git -C "$git_repo" init -q

PRE_COMMIT_LOG="$tmpdir/pre-commit.log" PATH="$fakebin:$PATH" \
  "$REPO_ROOT/scripts/bootstrap-dev-hooks.sh" --no-install --repo "$git_repo"

expected="$tmpdir/expected.log"
cat >"$expected" <<EOF
$git_repo	install --install-hooks
$git_repo	install --hook-type commit-msg
$git_repo	install --hook-type pre-push
EOF

if ! diff -u "$expected" "$tmpdir/pre-commit.log"; then
  echo "error: bootstrap-dev-hooks did not install the expected hook set" >&2
  exit 1
fi

empty_path="$tmpdir/empty-bin"
mkdir -p "$empty_path"

if ! output="$(PATH="$empty_path" "$REPO_ROOT/scripts/bootstrap-dev-hooks.sh" --no-install --repo "$git_repo" 2>&1)"; then
  echo "$output" >&2
  echo "error: missing pre-commit should be a non-fatal bootstrap warning" >&2
  exit 1
fi

if ! printf '%s\n' "$output" | grep -q "pre-commit not found"; then
  echo "$output" >&2
  echo "error: missing pre-commit warning was not emitted" >&2
  exit 1
fi

echo "bootstrap-dev-hooks test: ok"
