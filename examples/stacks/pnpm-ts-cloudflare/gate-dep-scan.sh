#!/bin/bash
set -euo pipefail

# 依存スキャンゲートの唯一の入口（bulk advisory endpoint 直叩き + lockfile 必須）。CI で実行する。
# PLAN の「依存追加は最小限」に対応し、サプライチェーンを機械で担保する。
#
# 1) lockfile（pnpm-lock.yaml）のコミットを必須とする。無ければ fail。
#    package.json と lockfile の整合（未更新検出）は CI の
#    `pnpm install --frozen-lockfile` が担保する（lockfile が古いと install が fail）。
# 2) `pnpm audit` が使う legacy audit endpoints
#    (`/-/npm/v1/security/audits/quick` / `/-/npm/v1/security/audits`) は npm 側で廃止済み
#    （常に HTTP 410 を返す。pnpm をアップグレードしても解消しない）ため、npm 公式が推奨する
#    bulk advisory endpoint (`POST /-/npm/v1/security/advisories/bulk`) を自前スクリプト
#    （scripts/dep-scan.ts、純粋ロジックは src/lib/depScan.ts）で叩き、既知脆弱性を検査する。
#    high 以上を検出したら fail（low/moderate は無視し CI が過敏に赤くなるのを避けつつ
#    重大なものは止める）。advisory endpoint に到達できない場合も fail-closed で fail させる。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

if [ ! -f "$REPO_ROOT/pnpm-lock.yaml" ]; then
  echo "error: pnpm-lock.yaml is missing — lockfile must be committed (PLAN: 依存追加は最小限)." >&2
  exit 1
fi

echo "dep-scan: lockfile present — querying bulk advisory endpoint (fail on high or above)"
node "$REPO_ROOT/scripts/dep-scan.ts"
