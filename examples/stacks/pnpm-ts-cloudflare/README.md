# pnpm-ts-cloudflare スタック例

このディレクトリのスクリプト（`gate-lint.sh` / `gate-typecheck.sh` /
`gate-e2e.sh` / `gate-dep-scan.sh` / `gate-sql-guard.sh` /
`gate-type-escape.sh` / `dep-scan.ts`）は、pnpm + TypeScript + Vue +
Cloudflare Workers スタック（family-tasks リポジトリ）のオリジナルを
そのまま持ち込んだものです。汎用のプラガブル品質ゲート層
（`scripts/gate-lint.sh` 等）とは別物で、**このディレクトリの中身は
編集せず参考実装として保持**します。

## 位置づけ

- `scripts/gate-lint.sh` 等（リポジトリ直下）は `.mc/stack.conf` の
  `*_CMD` 変数が空なら skip する薄いディスパッチャです。
- このディレクトリのスクリプトは、その `*_CMD` に何を書けばよいかの
  「実例」です。src/web 決め打ちなどスタック固有の実装をそのまま含みます。

## stack.conf 記入例

pnpm + TypeScript + Cloudflare Workers スタックで `.mc/stack.conf` を
書く場合、最小構成なら以下のように直接コマンドを書けます。

```bash
LINT_CMD="pnpm lint"
TYPECHECK_CMD="pnpm typecheck"
TEST_CMD="pnpm test"
E2E_CMD="pnpm test:e2e"
DEP_SCAN_CMD="pnpm audit --audit-level=high"
```

このディレクトリのスクリプト（`gate-sql-guard.sh` / `gate-type-escape.sh`
など、汎用ディスパッチャに対応物が無い family-tasks 固有ゲート）を
そのまま使いたい場合は、導入先リポジトリの `scripts/` にコピーしてから
`.mc/stack.conf` で呼び出す形にしてください（例:
`LINT_CMD="scripts/gate-lint.sh"` のように、コピーしたスクリプトを
`*_CMD` から直接叩く運用も可能です）。
