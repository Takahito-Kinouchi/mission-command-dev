#!/usr/bin/env node
// dep-scan ゲート（scripts/gate-dep-scan.sh）から呼ばれる実行部（fs + fetch + process.exit）。
//
// pnpm audit が使う legacy audit endpoints は npm 側で廃止済み（常に HTTP 410）で、pnpm を
// アップグレードしても解消しない。代わりに npm 公式が推奨する bulk advisory endpoint
// (`POST /-/npm/v1/security/advisories/bulk`) を自前で叩く。純粋ロジック（lockfile パース・
// 判定）は src/lib/depScan.ts に置き、このファイルは I/O のみを担当する。
//
// Fail-closed: advisory endpoint に到達できない場合も exit 1 とする
// （pnpm audit 時代からの厳格な姿勢を踏襲し、サイレントに pass させない）。
//
// Node v22 系はビルトインの type stripping で .ts を直接実行できる。ESM の相対 import は
// 拡張子必須のため `../src/lib/depScan.ts` と明示する（tsx 等の追加依存は入れない）。

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  buildBulkRequestBody,
  parseLockfilePackages,
  selectBlockingAdvisories,
  type BulkAdvisoryResponse,
} from '../src/lib/depScan.ts';

const __dirname = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = join(__dirname, '..');
const LOCKFILE_PATH = join(REPO_ROOT, 'pnpm-lock.yaml');

const DEFAULT_REGISTRY = 'https://registry.npmjs.org';
const BULK_ADVISORY_PATH = '/-/npm/v1/security/advisories/bulk';
const MAX_ATTEMPTS = 4;
const BASE_DELAY_MS = 500;

// 4xx（クライアント起因のエラー）はリトライしても解決しないため、この Error を投げて
// fetchBulkAdvisories の catch で即座に再送出させ、リトライループから抜ける。
class NonRetryableError extends Error {}

function resolveBulkAdvisoryUrl(): string {
  const configuredRegistry = process.env.npm_config_registry?.trim();
  const base = configuredRegistry ? configuredRegistry : DEFAULT_REGISTRY;
  const normalizedBase = base.endsWith('/') ? base : `${base}/`;
  return new URL(BULK_ADVISORY_PATH.slice(1), normalizedBase).toString();
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

// 一時的なネットワーク断・5xx は指数バックオフでリトライする。4xx はリトライしても
// 解決しないため即座に投げる。最終試行まで失敗したら最後のエラーを投げる。
async function fetchBulkAdvisories(
  url: string,
  body: Record<string, string[]>,
): Promise<BulkAdvisoryResponse> {
  let lastError: unknown;
  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      });
      if (response.ok) {
        return (await response.json()) as BulkAdvisoryResponse;
      }
      if (response.status >= 400 && response.status < 500) {
        throw new NonRetryableError(
          `bulk advisory endpoint returned HTTP ${response.status} (non-retryable)`,
        );
      }
      lastError = new Error(`bulk advisory endpoint returned HTTP ${response.status}`);
    } catch (error) {
      if (error instanceof NonRetryableError) throw error;
      lastError = error;
    }

    if (attempt < MAX_ATTEMPTS) {
      await sleep(BASE_DELAY_MS * 2 ** (attempt - 1));
    }
  }
  throw lastError instanceof Error ? lastError : new Error(String(lastError));
}

function formatFinding(finding: {
  packageName: string;
  id: number;
  severity: string;
  title: string;
  url: string;
  vulnerableVersions: string;
}): string {
  return `  - [${finding.severity}] ${finding.packageName}: ${finding.title} (advisory #${finding.id}, vulnerable: ${finding.vulnerableVersions}) ${finding.url}`;
}

async function main(): Promise<void> {
  const lockfileText = readFileSync(LOCKFILE_PATH, 'utf-8');
  const pkgs = parseLockfilePackages(lockfileText);

  if (pkgs.size === 0) {
    console.error(
      'dep-scan: no packages could be parsed from pnpm-lock.yaml — this repo always has ' +
        'dependencies, so an empty result indicates a lockfile format/parse problem rather ' +
        'than "no dependencies". Failing closed instead of silently passing.',
    );
    process.exitCode = 1;
    return;
  }

  const requestBody = buildBulkRequestBody(pkgs);
  const url = resolveBulkAdvisoryUrl();

  let response: BulkAdvisoryResponse;
  try {
    response = await fetchBulkAdvisories(url, requestBody);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error(
      `dep-scan: could not reach the advisory service (${url}) after ${MAX_ATTEMPTS} attempt(s): ${message}`,
    );
    console.error('dep-scan: fail-closed — treating unreachable advisory service as a failure.');
    process.exitCode = 1;
    return;
  }

  const findings = selectBlockingAdvisories(response);
  if (findings.length > 0) {
    console.error(`dep-scan: found ${findings.length} high/critical advisory finding(s):`);
    for (const finding of findings) {
      console.error(formatFinding(finding));
    }
    process.exitCode = 1;
    return;
  }

  console.log(
    `dep-scan: checked ${pkgs.size} package(s) against the bulk advisory endpoint — no high/critical findings (pass)`,
  );
}

main().catch((error: unknown) => {
  console.error('dep-scan: unexpected error:', error);
  process.exitCode = 1;
});
