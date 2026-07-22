# ROE 記入例: family-tasks（pnpm + TypeScript + Cloudflare Workers/D1）

> **位置づけ**: [`docs/ROE.md`](../../../docs/ROE.md) は汎用コアであり、[§1.2 プロジェクト固有 ROE](../../../docs/ROE.md#12-プロジェクト固有-roeここに記入)（不可逆・密結合操作の具体的な当てはめ）と [§6 デプロイとロールバック](../../../docs/ROE.md#6-デプロイとロールバック不可逆操作の扱い)（自動化範囲・ロールバック手順）は「（ここに記入）」の記入式のままになっている。
>
> 本書はその**記入例**として、原型プロジェクトである `family-tasks`（pnpm + TypeScript + Vue + Cloudflare Workers/D1 スタック）が実際にどう埋めたかをそのまま持ち込んだものである。**このディレクトリの中身は編集せず参考実装として保持する**（`/mission-command:init` のプレースホルダ置換対象からも除外される）。
>
> 導入者は本書をテンプレートとしてコピーするのではなく、**自分のスタック・自分の不可逆操作に即した同等物を `docs/ROE.md` §1.2 / §6 に自分で書く**こと。`/mission-command:init`（`mc-init` skill）が記入作業をガイドする。

---

## 1. プロジェクト固有の不可逆・密結合操作リスト（family-tasks の実例）

[`docs/ROE.md` §1](../../../docs/ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない) の汎用カテゴリを、family-tasks が実際に使っていたツール・資格情報の名前で当てはめた例。番号は汎用表の該当行に対応する。

| 汎用表の# | 操作（family-tasks での実体） | 可逆性 / 結合度 | リスク | 様式 |
|---|---|---|---|---|
| 1 | 本番 D1 マイグレーション / 破壊的 SQL（`DROP`・`DELETE`・`ALTER` 等の本番適用） | reversible:low / coupling:tight | データ消失・整合性破壊 | 統制型。人間が直接実行 |
| 2 | secrets の変更（VAPID 秘密鍵・`CLOUDFLARE_API_TOKEN`・Cloudflare Access 資格情報の作成/更新/削除） | reversible:low / coupling:tight | 認証・通知の停止、漏洩 | 統制型。人間が直接実行 |
| 3 | 本番 `wrangler deploy` | reversible:low / coupling:tight | 本番障害 | 統制型。`main` マージ後の自動デプロイ範囲とロールバック手順を明示（下記§2） |
| 5 | インフラ削除（D1 データベース・Worker・KV/R2 等の削除） | reversible:low / coupling:tight | 不可逆な消失 | 統制型。人間が直接実行 |
| 6 | Cloudflare Access ポリシー変更（許可メール・アプリ設定） | reversible:low / coupling:tight | 不正アクセス・締め出し | 統制型。人間が直接実行 |

> 汎用表の #4（`main` への force-push 禁止）・#7（保護 paths の変更）は family-tasks でも汎用表のままの粒度で運用しており、family-tasks 固有の当てはめは無い。

### 1.1 機械強制の実例（family-tasks 固有）

family-tasks は GitHub Free + private のためネイティブなブランチ保護 / Ruleset が使えず、以下で代替した（詳細な設計判断は原型リポジトリの ADR を参照。本テンプレートには [`docs/ops/branch-protection.md`](../../../docs/ops/branch-protection.md) として汎用形を持ち込み済み）。

| 担保したいこと | family-tasks での実現手段 |
|---|---|
| 破壊的コマンド（破壊的 SQL: `migrations/` のガード無し `DROP`/`DELETE`/`ALTER`）検出 | CI の禁止操作ガード `sql-guard`（[`gate-sql-guard.sh`](./gate-sql-guard.sh)。検出で fail。`-- roe-allow:` 許可時も `migrations/` は保護 paths のため人間追認） |
| 依存追加は最小限（脆弱性・lockfile 未コミット検出） | CI の `dep-scan`（[`gate-dep-scan.sh`](./gate-dep-scan.sh) / [`dep-scan.ts`](./dep-scan.ts)。`pnpm audit` 相当の脆弱性チェック + lockfile 必須で fail） |

> 上記2つは family-tasks の DB/依存管理ツールチェーン（D1・pnpm）に強く結びついた実装であり、汎用ディスパッチャ（`scripts/gate-*.sh`）には対応物を置いていない。使いたい場合は `scripts/` にコピーし、`.mc/stack.conf` の `*_CMD` から呼び出す（詳細は [`examples/stacks/pnpm-ts-cloudflare/README.md`](./README.md)）。

---

## 2. デプロイとロールバック（family-tasks の実例）

[`docs/ROE.md` §6](../../../docs/ROE.md#6-デプロイとロールバック不可逆操作の扱い) の「（ここに記入）」に対応する、family-tasks が実際に確定した運用。

- `main` マージ時の `wrangler deploy` + D1 マイグレーションは CI/CD で自動化されるが、**不可逆操作**であることを前提に扱う。
- 自動化の範囲・ロールバック手順・本番マイグレーション前の export 取得は、原型リポジトリの `docs/deploy-rollback.md` に確定済み（本テンプレートには持ち込んでいない。同等の運用手順書を自分のプロジェクト用に別途作成することを推奨）。
  - **Workers**: `wrangler rollback`（バージョン切替）でロールバック。
  - **D1**: 自動ロールバック不可。down マイグレーション / D1 Time Travel（30 日以内）/ export からの復旧の優先順で対応。本番マイグレーション前に export を取得（必須）。
  - **自動化範囲**: `wrangler deploy` と非破壊的 D1 マイグレーション（`CREATE TABLE` / `ADD COLUMN … DEFAULT` 等）は CI/CD に委ねる。破壊的マイグレーション（`DROP`・`DELETE`・`ALTER`）は人間が直接実行（上記§1の#1）。
- 想定外時は統制型へ回帰し、追加操作を止めて原因特定・PR フローで修正を取り込む。

---

## 関連ドキュメント

- [`docs/ROE.md`](../../../docs/ROE.md) — 汎用コア（本書はその §1.2 / §6 の記入例）
- [`examples/stacks/pnpm-ts-cloudflare/README.md`](./README.md) — このディレクトリ全体の位置づけ（品質ゲートスクリプトの実例）
- [`docs/ops/branch-protection.md`](../../../docs/ops/branch-protection.md) — ブランチ保護の汎用形（GitHub Free 前提の擬似強制スキーム）
