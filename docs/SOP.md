# SOP（標準作戦手順 / 委譲された How の中身）

> **位置づけ**: 任務型指揮で AI に委譲された **How（実装・段取り・検証）** の標準手順を固定する文書。
> 関連: [`CLAUDE.md`](../CLAUDE.md)（AI の作法の入口）／[`docs/ROE.md`](./ROE.md)（人間が握る制約・越えてはならない線）／[`docs/PLAN.md`](./PLAN.md)（設計の正・本文書はこれと整合）／[`docs/mission-command.md`](./mission-command.md)（理論の土台、特に [付録 B](./mission-command.md#付録-b--roe-と-sop-は層が違う)）。
> **PLAN.md が正。** 本文書は PLAN.md の [「③ SOP」「④ 品質ゲート」「⑤ ラベルのステートマシン」「⑥ 起動・命令審査・エスカレーション」各節](./PLAN.md#開発手法--任務型指揮mission-commandによる-ai-駆動開発)を実運用向けに展開したものであり、矛盾する場合は PLAN.md を優先する。

---

## 0. SOP とは何か（ROE との違い）

SOP は **AI 側が持つ作法**であり、「迷ったらこう動け」という現場が自動で取る定型手順。AI 内部で完結する。これに対し ROE（[`docs/ROE.md`](./ROE.md)）は **人間が握る制約**で「これを越えるな」という越えてはならない最小限の禁止。両者は層が違う（[mission-command.md 付録 B](./mission-command.md#付録-b--roe-と-sop-は層が違う)）。

---

## 1. 標準手順（着手 → PR まで）

> **起動はルーチンの定期ディスパッチ、または人間の手動起動による。** ディスパッチルーチン（claude.ai の routine）が `status:ready` のイシューを選び Claude Code を起動する（[ADR 0005](./decisions/0005-claude-routine-auto-dispatch.md)）。人間が手動で起動してもよい。以下は起動後に AI が踏む手順。

1. **着手指示を受けた瞬間、最初の動作としてラベルを貼り替える。** 計画立案・worktree 作成・調査・コードのいずれにも触れる前に、該当 Issue へ `status:in-progress` を付与し `status:ready` を外す（着手の可視化。§5）。これは「着手したら直ちに」ではなく**着手の一番最初の操作**として行う — 後回しにすると `status:ready` のまま別エージェントに二重着手される窓が開くため、複数エージェントが非同期並列で動く前提では他の何より先に「対応中」を一覧へ出す。**続いて**実装計画を立てる（plan-first。命令審査（§4）は審査ルーチンが起票後に実施済みで、着手対象は原則 `status:ready`）。**例外**：手動起動で未審査（`status:triage`）のイシューに着手する場合のみ、ラベル貼り替えの前にその場で §4 の命令審査を踏む（合格 → `status:in-progress` を付与、不備 → `status:needs-clarification`）。続いて可逆性・結合度を判定し、不可逆・密結合なら **ROE に従い統制型へ回帰**して人間に委ねる（[`docs/ROE.md` §1](./ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない)）。続いて**直ちに §1.3 の着手時コメントを Issue に投稿する**（ラベル遷移と同時に省略しない）。
2. **worktree を作成し、依存関係をインストールする（必須）。** Issue 間を分離し並列稼働を可能にする。同一 paths の競合を避ける。worktree は依存関係ディレクトリ（例: `node_modules`）を共有しないため、作成直後に依存関係インストールコマンドを実行してから実装に入ること（未インストールのまま進むとコマンドが見つからずエラーになる）。

   > 例（family-tasks）: `pnpm install`。
3. **サブエージェント駆動で実装（必須・強制）。** 実装・段取り・検証は AI 本体が直接行わず、`superpowers` のサブエージェント駆動開発に委譲する。サブエージェントへ割り当てるモデルは [§1.1](#11-サブエージェントのモデル選択トークン節制) の基準で選び、トークン消費を節制する。
4. **UI 実装は `frontend-design`** を使用し、**モックアップ or スクリーンショットの人間承認を得てから本実装**に進む（= 前倒し追認ゲート。§3）。UI にボタン・フォーム・インタラクション要素を追加・変更した場合は、**同一 PR で対応する E2E テストを必ず追加する**（§2 E2E ゲート）。E2E テストが無い UI 変更は品質ゲートを通過しない。プッシュ前に `scripts/gate-e2e.sh` でローカル実行して確認すること。
5. **レビュー前に `code-simplifier` をサブエージェント実行**し、簡素化を反映する。
6. **レビュー前にテストカバレッジを取得し妥当性を検証する。** `scripts/gate-test.sh` で実測を取り、**未検証の分岐が残っていないか**等の観点で点検する。**数値%目標（ハード閾値）は持たせない** — 実測カバレッジはあくまで参考指標であり、判断は AI が行う。E2E については **ユーザーの主要な操作を網羅しているか**、**動作確認していない UI が無いか**を点検する。
7. **コミット前に `gitleaks` で機密情報スキャン**（pre-commit。`scripts/gitleaks-scan.sh staged`）。Conventional Commits で記述。テスト必須。**コミットメッセージに `Claude-Session:` URL（`claude.ai/code/session_...`）を含めない**。もし混入しても `commit-msg` フックが機械的に除去し、除去後に空になる場合だけ commit を止める（セッション URL を git 履歴に残さない）。
8. **プッシュ前にレビューエージェント（superpowers `code-review`）とセキュリティレビュー（`security-review` スキル）をローカル実行**し、指摘を反映してからプッシュ／PR に進む。両者は AI サブエージェントのため **CI では動かない**（`code-simplifier`（§1-5）と同じく手元のプッシュ前ステップで担保する）。**`code-review` の判定が CONFIRMED または PLAUSIBLE の指摘はすべてコード修正を適用してからプッシュすること**。REFUTED のみ対応不要。指摘を一部対応で PR に進まない（残課題を「後で直す」と先送りにしない）。**既存コードの不具合がレビューで発見された場合もスルー禁止**——修正範囲が小さければ今回の PR 内でその場で修正し、修正範囲が大きければ今回の修正は見送って別 Issue を起票して追跡する（`status:triage` で命令審査ゲートを通す）。いずれにせよ「何も対応しない」は認めない。
   > **push 自体はブロックしない。** 以前はローカルフック（`.claude/hooks/review-gate.sh`。git push を含むコマンドをフラグファイル `.claude/review-complete` の有無で deny する PreToolUse hook）でレビュー未実施の push を機械的にブロックしていたが、（原型: family-tasks#290）で撤去した。ハーネスの auto-mode classifier（本リポジトリ外の安全レイヤー）が「フラグファイル書き込み」を過去にブロックしたパターンの再試行とみなし、人間が明示的に許可した後もブロックし続ける事象が起き、AI 自身が「unlock 操作」を行う設計が auto-mode classifier と構造的に相性が悪いと判明したため。代わりに、**レビューが実際に行われた記録は PR 本文の「レビューレポート」節に残し、CI の `gate-review-report`（§2.1）が事後的に検証する**方式に変更した。**レビューを実際に実行してからプッシュする**という期待自体は変わらない——変わったのは「push を止める手元の仕組み」であり、「レビューを省いてよい」わけではない。
9. **最新 `main` を取り込み、コンフリクトが無いことを確認してから品質ゲートを通す**（§2）。**PR 作成前に毎回**、`git fetch origin main` → `git rebase origin/main`（必要に応じ merge でも可）で最新 `main` に追従し、コンフリクトはローカルで解消する。これにより PR 作成後のコンフリクト発覚を防ぎ、品質ゲートを**マージ後の状態**で緑にする（rebase でコンフリクトを解消したら、その状態で再度ゲートを回す）。緑でなければ PR レビューへ回さない。**品質ゲートは §2.3 の一覧で local ✅ の全コマンドを実行する**。特に `scripts/gate-dep-scan.sh`（および該当する場合はドメイン固有の追加ガード）は自動 hook に入っておらず見落としやすいため意識して実行する（§2.3 の表を確認源とする）。

   > 例（family-tasks）: `bash scripts/gate-sql-guard.sh`（`migrations/` の破壊的 SQL 検出）と `pnpm run dep-scan`。
10. **PR を作成**（承認者記録）。**PR 本文（コメント）に対応 Issue をクローズする記述を必ず書く**（例: `Closes #<番号>`。複数なら各 Issue に `Closes #` を列挙）。マージ時に Issue が自動クローズされる状態を担保する（§5）。**ドメイン概念を新設・改称・意味変更したり、テーブル/カラムを追加した場合は、同一 PR の中でユビキタス言語文書（例: `docs/ubiquitous-language.md`）を更新する**（§9）。**§1-5・§1-8 の 3 レビュー（`code-simplifier`／レビューエージェント／セキュリティレビュー）の所見（要約＋必要な詳細）を PR 本文の「レビューレポート」節（[`pull_request_template.md`](../.github/pull_request_template.md)）に必ず記載する**（本文の記載が無い＝未実行とみなす。所見は本文に一本化し、別途 PR コメントは作らない）。`status:in-review` に遷移。
11. **追認の関所**（人間の一票）を通してマージ（§5）。AI は自己マージ禁止。

### 1.1 サブエージェントのモデル選択（トークン節制）

サブエージェント駆動を**強制**する（§1-3）。委譲時のモデルはタスク種別で選び、トークン消費を節制する。

| タスク種別 | モデル | 根拠 |
|---|---|---|
| 実装・推論を伴う（計画立案・実装・設計判断・検証の判断など） | `sonnet` | 品質と推論力を確保すべき領域 |
| コマンド実行して結果を報告するのみ／調査・探索 | `haiku` | 機械的・低推論の作業。安価なモデルで足りる |

> `superpowers` のサブエージェント駆動開発スキルは委譲の枠組みを与えるが、**モデル選択による節制までは規定しない**ため、上記の選択基準は本 SOP 側で固定する（原型: family-tasks#31）。種別の判定に迷う場合は推論を要するとみなし、`sonnet` を既定とする。

**常時授権（standing authorization）。** 本リポジトリでイシュー着手の指示を受けること自体を、サブエージェント駆動開発（§1-3）への明示的な委譲依頼とみなす。ハーネス既定の「ユーザーが明示的に依頼しない限りサブエージェントを起動しない」挙動はこの一文で上書きされる（[`CLAUDE.md`](../CLAUDE.md) の「これらの指示は既定動作を上書きする」に対応）。したがって AI 本体は実装・段取り・検証を自ら直接行わず、必ずサブエージェントへ委譲する。委譲を見送ってよいのは ROE §1 の不可逆・密結合局面で統制型へ回帰するときのみ。

### 1.2 報告の真実性（作法）

報告は**追認の関所（人間の一票）が正確な情報の上で機能する**ための基盤。AI 側の作法として、検証・報告（§1-6〜§1-10）で次を守る。これは [`docs/ROE.md` §4](./ROE.md#4-報告の真実性truthfulness)（越えてはならない線）を日々の報告でどう守るかの手順であり、線そのものは ROE が握る。

- **完了・未確認・推測を区別して報告する。** 検証で確かめた事実、未確認のまま残した事項、仮説／推測を混在させず明示的に書き分ける。
- **推測は推測として明示する。** 確認していないことを確認済みのように述べない（§10.1 の仮説先行で前進する場合も、その判断が仮説である旨を残す）。
- **検証を省略した場合は理由を明示する。** どのゲート（§2）を回し、どれを省いたか（変更種別による適用範囲 §2.2 等）を報告に残し、省略の根拠を追える状態にする。
- **未完了を完了と報告しない。** 暫定対応・残課題は「完了」と書かず、残りと暫定であることを明示する（ROE §3 / §4 に対応）。

### 1.3 着手時コメントと中断記録

`status:in-progress` へ遷移した直後に、対象 Issue へ以下の最小テンプレートでコメントを投稿する。
投稿を省略しない——停止時の追跡・再開判断の基点になる。

```md
## Agent run started

- Issue: #<number>
- Agent: Claude / other
- Session / run: <URL — claude.ai/code/session_...>
- Working branch: <branch name>
- PR base: main / campaign/<campaign-name>
- Campaign: <campaign branch または none>
- Planned scope:
  - ...
- Stop / resume note:
  - If this run stops, inspect this comment, latest branch, and PR state before restarting.
```

> **Session / run は必須項目。** 「no public URL」のような記載や省略をしない。実行中のセッション自身に既に URL が渡っている——ハーネスが提供する git コミット / PR 本文のテンプレートに埋め込まれた `Claude-Session: https://claude.ai/code/session_...`（フッタ）がそれで、そこから URL を抜き出してこのフィールドに転記する。これはコミットメッセージ本文に URL を残さないというルール（§1-7 / [`docs/ROE.md` §2](./ROE.md#2-機密情報コミット禁止機械強制)）とは別の話——Issue コメントには URL を書いてよい、というよりむしろ書く。

PR を作成した場合、上記コメントまたは PR 本文から以下が追えるようにする。

```md
- PR: #<number>
- Head: <branch name>
- Base: main / campaign/<campaign-name>
- Claude session / run: <URL — claude.ai/code/session_...>
- Review status: local review done / CI pending
```

> こちらも Session / run は必須項目。取得元は上記と同じ（ハーネス提供の Claude-Session フッタから転記する）。

**campaign 配下 Issue の場合** は、`PR base` と `Campaign` フィールドに campaign branch 名を必ず記入する（`campaign-automerge.yml` での追跡基点）。

---

## 2. 品質ゲート（機械 / AI が回す）

PR 時に**適用対象のゲートをすべて緑**にする。緑でなければマージ不可。

### 2.1 ゲート一覧

スタック依存のゲート（lint / 型 / test / E2E / 依存スキャン）は、`.mc/stack.conf` に設定した
コマンド（`LINT_CMD` / `TYPECHECK_CMD` / `TEST_CMD` / `E2E_CMD` / `DEP_SCAN_CMD`）を実行する
**薄いディスパッチャ**（`scripts/gate-*.sh`）を唯一の入口とする。未設定の変数は
「not configured — skipped」で exit 0（grace no-op）。手元・CI が同じスクリプトを呼ぶことで
三者一致を担保する（§2.3）。

- **gitleaks**（機密情報スキャン。`scripts/gitleaks-scan.sh`）
- **lint**（`scripts/gate-lint.sh` → `LINT_CMD`）

  > 例（family-tasks）: ESLint + Prettier。

- **型**（`scripts/gate-typecheck.sh` → `TYPECHECK_CMD`）

  > 例（family-tasks）: `vue-tsc --noEmit`。

- **test**（`scripts/gate-test.sh` → `TEST_CMD`）

  > 例（family-tasks）: Vitest。

- **E2E**（`scripts/gate-e2e.sh` → `E2E_CMD`。**手元 + CI 両方**で実行。ユーザーの主要操作・未確認 UI の網羅を点検。**UI にボタン・フォーム・インタラクション要素を追加・変更した場合は、対応する E2E テストを同一 PR に含めること**（§1-4）。）

  > 例（family-tasks）: Playwright。

- **テストカバレッジ**（`TEST_CMD` 側の実装で収集する。妥当性検証は §1-6 の AI ステップ。**ハード%閾値は課さない** — 実測は参考指標）
- **link-check / markdownlint**（markdown のリンク切れ・体裁検査。ドキュメント変更で必須。CI `docs` ジョブ内のステップ（lychee / markdownlint-cli2）。相対リンク・アンカー切れは厳格に fail、外部 URL は許容寄り。スタックに依存せず標準ツールチェーンで動作する）
- **`code-simplifier`**（レビュー前に実行。**AI サブエージェントのため CI ジョブにはせず**、§1-5 で担保）
- **レビューエージェント**（superpowers `code-review`。差分の正しさ・再利用・簡素化観点の指摘。**AI サブエージェントのため CI では動かさず**、§1-8 のプッシュ前ローカル実行で担保。所見は PR 本文のレビューレポート節に記載する（§1-10））
- **セキュリティレビュー**（`security-review` スキル。ブランチの変更へのセキュリティ観点レビュー（`gitleaks` の機密情報スキャンとは別レイヤー）。**AI サブエージェントのため CI では動かさず**、§1-8 で担保。所見は PR 本文のレビューレポート節に記載する（§1-10））
- **依存スキャン**（`scripts/gate-dep-scan.sh` → `DEP_SCAN_CMD`。PLAN の「依存追加は最小限」に対応。CI `ci` ジョブ内のステップ）

  > 例（family-tasks）: `pnpm audit` + lockfile コミット必須。脆弱性は high 以上で fail、lockfile 未コミット/未更新でも fail。

- **`gate-review-report`**（PR 本文の「レビューレポート」節（§1-10 / [`pull_request_template.md`](../.github/pull_request_template.md)）に code-simplifier / レビューエージェント / セキュリティレビューの各見出しと実質的な記載があるかを検査する。**CI 側のみ**の PR コンテキスト依存ゲート（[`scripts/gate-review-report.sh`](../scripts/gate-review-report.sh)。CI `ci` ジョブ内のステップ、`pull_request` イベントかつ code 変更時のみ実行）。§1-8 で置き換えた push ブロック hook の代替（原型: family-tasks#290）。テンプレのプレースホルダ（HTML コメントのみ）は「未実行」として fail 扱い）

> ドメイン固有の高リスク操作（例: 破壊的スキーマ変更）に対しては、上記の標準ゲートに加えて
> プロジェクト固有の追加ガードを設けてよい。
>
> 例（family-tasks）: `migrations/` を走査し、ガード無しの `DROP` / `DELETE` / `ALTER` を検出したら
> fail する `scripts/gate-sql-guard.sh`。`-- roe-allow:<KEYWORD>` で意図的に許可した場合も
> `migrations/` は保護 paths のため人間追認を要求していた（[`docs/ROE.md` §1](./ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない) の不可逆操作と連動）。

### 2.2 適用範囲（変更種別ごと）

全ゲートを常に回すのではなく、変更種別で対象を絞る。

| 変更種別 | 走らせるゲート |
|---|---|
| ドキュメントのみ（`*.md`） | gitleaks / markdownlint / link-check |
| コード | gitleaks / lint / 型 / test / 依存スキャン / `code-simplifier` / レビューエージェント / セキュリティレビュー |
| 高リスクなパスを含む（ドメイン固有の追加ガード対象） | 上記コード一式 + プロジェクト固有の追加ガード（+ 保護 paths による人間追認、[`docs/ROE.md` §5](./ROE.md#5-機械強制手段との対応)）|

> 例（family-tasks）: `migrations/` を含む変更では上記コード一式に加えて破壊的 SQL 検出を追加していた（§2.1 の callout 参照）。
>
> テストが未整備の段階（Phase MC/0）でも、対象のゲート（docs なら link-check 等）は適用する。「test 必須」はコードを含む変更にのみ係る。

### 2.3 実行場所（local / CI の一致）

PLAN の狙い「local・CI の結果一致」のため、**CI ワークフローが実行する全コマンドをローカルでも実行する**のが原則。これにより CI で初めて判明する失敗を構造的に排除する。ただし AI サブエージェント系ゲート（`code-simplifier` / レビューエージェント / セキュリティレビュー）は **CI に実行系が無いため CI では再現せず、手元のプッシュ前ステップ（§1）で担保**する。

| ゲート | pre-commit / 手元 | CI |
|---|---|---|
| gitleaks | ✅ | ✅ |
| lint（`scripts/gate-lint.sh`） | ✅ | ✅ |
| 型（`scripts/gate-typecheck.sh`） | ✅ | ✅ |
| test（`scripts/gate-test.sh`） | ✅ | ✅ |
| E2E（`scripts/gate-e2e.sh`） | 手元（pre-commit は重いため手動） | ✅ |
| カバレッジ収集 | 手元 `scripts/gate-test.sh`（`TEST_CMD` 側で収集する場合。妥当性検証は §1-6） | ✅（収集・アーティファクト化。閾値なし）|
| link-check / markdownlint | ✅ | ✅ |
| 依存スキャン（`scripts/gate-dep-scan.sh`） | ✅（プッシュ前） | ✅ |
| レビューエージェント（`code-review`） | ✅（プッシュ前） | —（CI では動かさない。所見は PR 本文のレビューレポート節に記載）|
| セキュリティレビュー（`security-review`） | ✅（プッシュ前） | —（CI では動かさない。所見は PR 本文のレビューレポート節に記載）|
| `gate-review-report`（PR 本文のレビューレポート節検証） | —（ローカルには PR コンテキストが無いため実行不可） | ✅（`pull_request` イベントかつ code 変更時） |

> 例（family-tasks）: `migrations/` 変更時に破壊的 SQL 検出（`bash scripts/gate-sql-guard.sh`）をプッシュ前ローカル + CI の両方で実行していた（grace no-op で常時実行可）。
>
> 品質ゲート（SOP 側 = 機械/AI が回す）と、後述の**追認の関所**（人間の一票 = 結果責任）は**別物**。品質ゲートが緑でも、取り込みの最終判断は人間（§5）。

---

## 3. 前倒し追認ゲート

可逆性が低い／主観が入る領域（`reversible:low`）は、最終マージを待たず**手順の途中に人間追認を挿入**する。UI 変更が代表例だが、対象はそれに限らない。

- **UI 変更** — `frontend-design` のモックアップ / スクリーンショットを人間が承認 → 承認後に本実装（§1-4）。
- **データモデル / スキーマ設計** — テーブル構成・マイグレーション方針を実装前に人間承認（不可逆になりやすい）。
- **API 契約**（公開 API のスキーマ/インターフェース形） — 後方互換に影響するため実装前に承認。

  > 例（family-tasks）: Hono RPC の型 / Zod スキーマの公開形。

- **通知文面・コピー** — 主観が入るため案を提示して承認。

これは SOP とマージゲートの交差点。SOP の中に人間の追認が埋め込まれる形（[mission-command.md 付録 B](./mission-command.md#付録-b--roe-と-sop-は層が違う)）。

---

## 4. 命令審査ゲート（ルーチン）

Issue（命令 / Auftrag）は5項目が揃って初めて「有効な命令」。命令審査は**審査ルーチン（claude.ai の routine）が起票後に回す手順**（[ADR 0005](./decisions/0005-claude-routine-auto-dispatch.md)。プロンプトは [`docs/routines/command-review.md`](./routines/command-review.md)）。新規 Issue はテンプレ既定で `status:triage`（命令審査待ち）として起票される。

1. 意図（Intent / What・Why）
2. 最終状態（End State / Definition of Done）
3. 受け入れ条件（検証可能）
4. 指揮様式（`control-mode:mission` / `directive`）— **可逆性 × 結合度**で判定する（不可逆・密結合 = 地雷原 → `directive`）。命令に渡るのはこの判定結果のみ。可逆性・結合度は判定の根拠であり、命令の出力として別個に持たせない（[ADR 0004](./decisions/0004-drop-reversibility-coupling-from-template.md)）。
5. 依存（Depends on #）/ 領域・Phase

> **ROE はイシュー単位では切らない。** ROE はリポジトリ全体を対象とする単一レイヤー（[`docs/ROE.md`](./ROE.md)）であり、命令ごとに再掲しない。命令固有の制約は ROE ではなく **③受け入れ条件（検証可能）／②最終状態** として表現する（決定: [`docs/decisions/0001-no-per-issue-roe.md`](./decisions/0001-no-per-issue-roe.md)）。

- 審査ルーチンが `status:triage` のオープン Issue を検出し、AI が5項目の充足を判定する。
- **合格** → `status:triage` を外し `status:ready`（自動ディスパッチ待ちの在庫）を付与（§5）。以降はディスパッチルーチン（または人間）が着手を起こす。
- **不備** → `status:needs-clarification` + 不足点を Issue にコメントし**追加確認を要求**して停止（人間が補完すると `status:triage` へ戻し再審査）。
- 人間が手動で `status:triage` のイシューに直接着手する場合は、ルーチンを待たず着手時に AI がこの審査を踏む（§1-1）。

---

## 5. ラベルのステートマシン（誰が遷移させるか）

タスクの状態と**遷移主体**を以下に固定する。遷移主体が「人間」の行は AI が勝手に遷移させない。

| ラベル | 意味 | 遷移主体 |
|---|---|---|
| `status:triage` | 起票直後・命令審査待ち | 起票で自動付与（テンプレ既定ラベル）→ 審査ルーチン（AI）が審査 |
| `status:needs-clarification` | 命令の5項目に不備 → 追加確認待ち | 審査ルーチン（AI）→ 人間が補完 |
| `status:ready` | 命令審査合格・自動ディスパッチ待ちの在庫 | 審査ルーチン（AI）／**campaign 配下の子イシューに限り** `campaign-automerge` workflow の cascade（機械。§11.6） |
| `status:backlog` | 保留（自動ディスパッチ対象外へ人間が退避。任意） | 人間 |
| `status:in-progress` | エージェント実行中 | ディスパッチで付与（ルーチン or 人間起動・AI） |
| `status:in-review` | PR 提出・品質ゲート検証中 | PR 作成（AI） |
| `status:awaiting-human` | 人間の追認 or 例外指示待ち | AI（エスカレーション / マージ前） |
| `status:blocked` | 依存未完 or 停止条件 | AI / 人間 |
| `status:done` | マージ完了 | **マージ（人間）** |

> **ステートマシンの変遷。** [ADR 0003](./decisions/0003-manual-invocation-no-auto-trigger.md) で命令審査を着手時へ移した結果、`status:ready` は滞留時間ゼロの空状態となり（原型: family-tasks#52）**廃止**、`status:triage`（審査待ち）は `status:backlog` へ**改称**された。その後 [ADR 0005](./decisions/0005-claude-routine-auto-dispatch.md) で claude.ai のルーチンによる自動審査・定期ディスパッチを採用し、`status:triage`（命令審査待ち）と `status:ready`（審査済み・ディスパッチ待ちの在庫）を**再導入**。`status:backlog` は自動フロー外の任意の保留（人間が退避）へ役割を変えた。

**主要な遷移（エッジ）:** ラベルは上表の順送りだけでなく、差し戻し・依存待ちの逆流もある。許可する遷移:

- `triage` → `ready`（審査合格 / **campaign 配下の子イシューは cascade による機械遷移も可、§11.6**）/
  `needs-clarification`（不備）/ `in-progress`（人間が未審査のまま手動着手し合格）
- `needs-clarification` → `triage`（人間が補完し再審査へ戻す）
- `ready` → `in-progress`（ディスパッチ着手）/ `backlog`（人間が自動ディスパッチ対象外へ退避）/ `blocked`（依存未完が判明）
- `backlog` → `ready`（人間が自動フローへ再投入）/ `in-progress`（人間が直接着手）
- `in-progress` → `in-review`（PR 提出）/ `awaiting-human`（エスカレーション）/ `blocked`
- `in-review` → `awaiting-human`（マージ前の追認待ち）/ `in-progress`（レビュー指摘で差し戻し）
- `awaiting-human` → `in-progress`（人間の回答・例外指示で再開）/ `done`（承認しマージ）
- `blocked` → `ready`（依存解消・ディスパッチ待ちへ）/ `in-progress`（稼働継続中なら直接）

**追認の関所（人間の一票 = 結果責任）:** AI は**自己マージ禁止**。本リポジトリは GitHub Free + private で native なブランチ保護が使えないため、AI のマージ・自己承認は **Claude deny-list（[`.claude/settings.json`](../.claude/settings.json) `permissions.deny`）でハーネス層から遮断**し、マージは人間が手動で行う（[`docs/ops/branch-protection.md`](./ops/branch-protection.md)）。品質ゲートが緑でも、取り込みの最終判断は人間。PR 本文（コメント）には対応 Issue をクローズする記述（`Closes #`）を必ず書き、承認者を記録（帰責の監査証跡）。マージは **squash merge に固定**する（`main` は常にデプロイ可能・履歴を線形に保つ）。これらの機械強制は [`docs/ROE.md` §5](./ROE.md#5-機械強制手段との対応) に対応する。

- 補助ラベル: `area:*`（プロジェクト固有の領域区分。`mc-init` でカスタマイズする）、`type:*`（feat/chore）、`control-mode:mission|directive`（任務型/統制型）、`reversible:low`。

  > 例（family-tasks）: `area:*` は `tasks`/`meal`/`notify`/`infra`。

- Milestone = Phase。GitHub Projects のボードを上記 status で構成。
- **実体と運用**: ラベル・Milestone は宣言的に保持し同期 workflow（[`.github/workflows/sync-labels.yml`](../.github/workflows/sync-labels.yml) / [`.github/workflows/sync-milestones.yml`](../.github/workflows/sync-milestones.yml)）で冪等反映、Projects ボードは手順化（人間操作）。正本は [`.github/labels.yml`](../.github/labels.yml) / [`.github/milestones.yml`](../.github/milestones.yml)。

---

## 6. 起動・エスカレーション

- **ルーチンによる自動化 ＋ 手動起動の併用**: claude.ai のルーチンが ①`status:triage` の命令審査（§4）と ②`status:ready` の定期ディスパッチ（着手起動）を回す（[ADR 0005](./decisions/0005-claude-routine-auto-dispatch.md)。プロンプト・設定ガイドは [`docs/routines/`](./routines/)）。人間が手動でイシューを選び Claude Code を起動してもよい。**GitHub のイシューイベントや API で Claude を自動起動する配線は引き続き設けない**（GH Actions の時間を消費せず、ADR 0003 の懸念を再導入しない）。起動後は §1 の標準手順に入る。
- **並列制御**: worktree 分離 + 依存（`Depends on`）順序。同一 paths 競合を避ける。複数イシューを並列に動かすかは人間が起動時に判断する（WIP の機械的上限は設けない）。
- **エスカレーション（例外指示を仰ぐ）** — 発火条件:
  1. **ROE 抵触 / 不可逆操作に到達**（[`docs/ROE.md` §1](./ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない)）
  2. 命令不備・意図が曖昧
  3. CI 連続失敗・ループ / 予算上限
  4. 価値判断が必要（指標が同点）— 理論上の非委譲事項として必ず人間に選ばせる（[mission-command.md §11–12](./mission-command.md#11-残るもの--三層で絞り込む消去法)）
- **様式**: `status:awaiting-human` 付与 + Issue/PR に**構造化された問い**（選択肢と既定案）を投稿して停止。人間の回答で再開。
- **ガードレール**: 1 Issue あたり **最大試行 5 回**、**CI 連続失敗 3 回**で打ち切り → エスカレーション。実行予算は当面設けず手動監視。停止条件超過でエスカレーション。

### 6.1 stale in-progress の扱い（停止疑いの Issue）

**検知基準（候補）:**

`status:in-progress` のまま以下のいずれかに当てはまる Issue を stale in-progress と見なす。

- 24 時間以上 Issue コメント・branch push・PR 更新のいずれも行われていない
- PR が存在しない（branch すら push されていない）
- Claude の token / usage limit 到達が疑われる（run が途中で終了）

> 自動検知機構は初期スコープ外。判断は人間が目視またはディスパッチルーチンの報告から行う。

**処理フロー:**

1. Issue に stale 疑いコメントを残す（[§1.3](#13-着手時コメントと中断記録) の着手コメントを参照し session / branch / PR を列挙）。
2. `status:in-progress` を外し `status:awaiting-human` または `status:blocked` に遷移させる。
3. 人間が再開・破棄・別エージェントへの引き継ぎを判断する。

**自動再開は非スコープ:**

初期運用では停止検知後に自動再開しない。自動再開が必要であれば後続 Issue として切り出す。

**token / usage limit は通常障害として扱う:**

Claude の token / usage limit 到達・実行エラーによる停止は、通常の障害（例外ではない）として扱う。
同じ run が自動で続きから再開するとは前提にしない。次回ディスパッチで `status:in-progress` の Issue が
残っていた場合、ディスパッチルーチンはそれを拾わない（[`docs/routines/dispatch.md`](./routines/dispatch.md) 参照）。

- **枠（ROE/SOP）の不備に起因する場合**: その場ではエスカレーションで本筋を止めて指示を仰ぎ、当該タスク解決後に[§8 自己改善の意見具申](#8-自己改善の意見具申フィードバックループ)で枠の改善を後追いで具申する（「いまの解決」と「枠の改善」を分離する）。

---

## 7. 標準ツールチェーン

| ツール | 用途 | SOP での位置 |
|---|---|---|
| `superpowers` | サブエージェント駆動の計画・実装・検証 | §1-3（実装の基盤・**駆動を強制**）／§1.1（モデル選択でトークン節制）|
| `frontend-design` | UI 実装・モック承認 | §1-4 / §3（前倒し追認ゲート）|
| `code-simplifier` | レビュー前の簡素化 | §1-5 / §2 |
| `code-review`（superpowers） | レビューエージェント（差分の正しさ・再利用・簡素化観点）。プッシュ前ローカル実行・所見を PR 本文のレビューレポート節に記載 | §1-8 / §1-10 / §2 |
| `security-review` | セキュリティ観点のレビュー。プッシュ前ローカル実行・所見を PR 本文のレビューレポート節に記載 | §1-8 / §1-10 / §2 |
| `gitleaks` | 機密情報スキャン | §1-6 / §2、ROE による機密コミット禁止の機械強制 |
| Lizard（`uvx lizard@1.23.0`） | 複雑度計測（`scripts/complexity-report.sh`。ブロッキングゲートではない補助シグナル。要否判断は複雑度リファクタリングルーチンの AI が行う） | [ADR 0013](./decisions/0013-complexity-refactor-routine.md) |
| `serena` | セマンティックなコード検索・シンボル単位の編集を MCP 経由でサブエージェントに提供するコードインテリジェンスツール | §1-3（サブエージェントの実装基盤に付随する MCP ツール）|

調達方式・両環境（リモート/ローカル/CI）での同一動作は [`CLAUDE.md`](../CLAUDE.md) と [`docs/PLAN.md`](./PLAN.md#開発手法--任務型指揮mission-commandによる-ai-駆動開発) を参照。

---

## 8. 自己改善の意見具申（フィードバックループ）

任務型指揮では、委譲された現場は与えられた枠の中で動くだけでなく、**枠そのものの不備を指揮官に具申する（意見具申 / feedback）**経路を持つ。この経路が無いと、現場が気づいた枠（ROE/SOP）のギャップが取りこぼされ、同じ例外が再発する。本節はその経路を固定する。

> **AI が起案できる範囲の非対称性に注意。** AI は枠のギャップを **surface（具申）することはできる**が、枠を確定する権限は層によって異なる。**SOP は AI 自身の作法**なので具申先の改善 PR を AI が起案してよい。**ROE は人間が握る制約**であり、AI は **意見具申（advisory）のみ**——`docs/ROE.md` 本文を編集する PR の**起案は人間が握る**（[`docs/ROE.md` §0](./ROE.md#0-roe-とは何かsop-との違い)／[mission-command.md §13](./mission-command.md#13-保証--人間帰属を担保するのは二つの装置)：AI は ROE を起案も追認もできない）。

### 8.1 トリガ（2 つ）

1. **SOP ギャップ** — 既存 SOP で対処できなかった例外に遭遇した。
2. **ROE ギャップ** — ROE でカバーできなかった、**ユーザー想定の範囲外の振る舞い**が確認された。

### 8.2 発火と運用（エスカレーション拡張 ＋ 後追い具申）

トリガを検知しても、その場で改善作業に逸れて本筋を止めない。順序を固定する。

1. **まず [§6 のエスカレーション](#6-起動エスカレーション)**で停止/記録（`status:awaiting-human`）し、いま直面している問題の指示を仰ぐ。
2. **当該タスク（またはエスカレーション）の解決後**に、検知したギャップを**意見具申 Issue として起票**する。

「いまの解決」と「枠の改善具申」を**分離**するのが要点。改善具申は本筋の完了を妨げない。

### 8.3 入口（Issue 先行）

意見具申は専用テンプレ [`.github/ISSUE_TEMPLATE/improvement.yml`](../.github/ISSUE_TEMPLATE/improvement.yml) で起票し、通常の命令と同じく[**命令審査ゲート（§4）**](#4-命令審査ゲートルーチン)を通す。起票で `type:improvement` + `status:triage` が自動付与される。人間が意図を握って命令化し、以降は[標準手順（§1）](#1-標準手順着手--pr-まで)で PR に進む。

> PR 直行ではなく Issue 先行とするのは、枠の改善という重い変更こそ人間が意図を握る（命令審査を通す）必要があるため。

### 8.4 具申の内容（型）

意見具申 Issue は次を含む（テンプレの各欄に対応）。

- **背景** — 対象文書（SOP / ROE / 両方）と該当節。
- **経緯** — どのタスク・Issue・PR で、どんな例外（SOP ギャップ）／想定外の振る舞い（ROE ギャップ）が起きたか。再現の手がかり。
- **ギャップ分類** — SOP ギャップ / ROE ギャップ。
- **必要な変更点（案）** — どこをどう変えるか。
- **変更後の振る舞いの変化** — その変更で AI の動きがどう変わるか（期待効果）。
- **指揮様式** — SOP 改善は `mission` / ROE 改善は `directive`。対象文書から決まる（§8.5。可逆性 × 結合度はこの判定の根拠）。

### 8.5 SOP 改善と ROE 改善で経路を分ける（核心）

| 対象 | 起案 | 指揮様式 | 根拠 |
|---|---|---|---|
| **SOP 改善** | AI が改善 PR を起案してよい | `control-mode:mission` | SOP は AI 側の作法・可逆寄り（[付録 B](./mission-command.md#付録-b--roe-と-sop-は層が違う)）|
| **ROE 改善** | **意見具申のみ**。`docs/ROE.md` を編集する PR の起案は**人間**が握る（AI は人間の明示指示が無い限り ROE 編集 PR を開かない） | `control-mode:directive` | [`docs/ROE.md` §0](./ROE.md#0-roe-とは何かsop-との違い)／[mission-command.md §13](./mission-command.md#13-保証--人間帰属を担保するのは二つの装置)（AI は ROE を起案/追認できない）|

### 8.6 何でないか（線引き）

- 意見具申は**枠の自己改変ではない**。AI が自分で ROE/SOP を緩めて自走することを許す仕組みではない。最終追認は人間（[§5 追認の関所](#5-ラベルのステートマシン誰が遷移させるか)）。
- **乱発しない（ノイズ防止）**。一度きりの偶発ではなく、**再発性がある／重要なギャップ**に限って具申する。

---

## 9. ユビキタス言語の保守

ドメインを持つプロジェクトでは、ドメイン語彙を一箇所に集約したユビキタス言語文書（例:
`docs/ubiquitous-language.md`）を**アダプタ側で作成・保守**し、人間・AI・コードが**同じ語を同じ意味で使う**状態を保つ。本フレームワークはこの文書自体は同梱しない——プロジェクトごとにドメインが異なるため、ファイルは `mc-init`（§7）でスキャフォールドするか、着手時に AI 自身が新設する。語義の正は [`docs/PLAN.md`](./PLAN.md) であり、用語集はそれを反映する**従属文書**として扱う（矛盾時は PLAN.md を優先）。維持は次の 2 つの契機で行う。

### 9.1 随時更新（実装と同じ PR で）

実装/PR の中で**ドメイン概念を新設・改称・意味変更**したり、**テーブル/カラムを追加**した場合は、**同一 PR の中で**ユビキタス言語文書を更新する（文書が未作成なら同一 PR 内で新設する）。語彙の更新を後続 Issue に先送りせず、ドメイン変更の**不可分な一部**として扱う（§1-10 のフックに対応）。収録対象は**ドメイン用語のみ**——開発手法・プロセスの語（任務型指揮・ROE・SOP・命令審査・品質ゲート等）は載せない。

### 9.2 定期点検（Phase の区切りで）

各 **Phase（Milestone）完了の区切り**で語彙の棚卸しを行う。`docs/PLAN.md` のデータモデル／機能要件・実際のスキーマ（コード上のドメインモデル定義）と突き合わせ、**未収録語・陳腐化した定義・識別子（テーブル/カラム）の変更**を反映する。差分があれば §1 の標準手順に従って PR を起こす（SOP は AI 側の作法のため AI が改善 PR を起案してよい。§8.5）。

> 乱発は避ける。随時更新で拾い切るのが基本で、定期点検は取りこぼしの是正に充てる。
>
> 例（family-tasks）: ユビキタス言語文書は `docs/ubiquitous-language.md` に集約し、実際のスキーマ（`src/db/schema.ts`）と突き合わせていた。

---

## 10. 自律の作法（Initiative・仮説先行・成功の定義）

委譲された How を AI が自律的に回すうえでの行動原則。いずれも **ROE（[`docs/ROE.md`](./ROE.md)）を超えない範囲**で働き、超えうる局面は [§6 エスカレーション](#6-起動エスカレーション)へ回す。

### 10.1 仮説先行（即座に質問へ戻さない）

実行中に不明点・曖昧さに遭遇したら、**まず仮説を立てて前進する**。即座に人間への質問／エスカレーションへ戻さない。これは「委譲の最大化」（[mission-command.md §6](./mission-command.md#6-設計--委譲の最大化と制約の最小化)）の現場側の作法であり、人間の認知をボトルネックにしないための既定挙動。

- 質問・エスカレーションへ戻すのは [§6 の発火条件](#6-起動エスカレーション)に該当するとき（仮説すら立たないほど意図が曖昧／価値判断が必要／ROE 抵触・不可逆／CI 連続失敗・予算超過）に限る。
- これは命令審査ゲート（[§4](#4-命令審査ゲートルーチン)）の「5項目不備 → `needs-clarification`」とは別レイヤー。§4 は**着手前の命令の有効性判定**、本項は**着手後の実行中の曖昧さの捌き方**。

### 10.2 Initiative（上位意図の範囲での自発行動）

上位意図（Commander's Intent）を理解した場合、**明示的に命令されていなくても任務達成に必要な行動を取る**。例:

- 関連するバグ修正、明らかな設計不整合の解消、ドキュメント更新、テスト追加。
- 同一 PR 内でのユビキタス言語更新（[§9.1](#91-随時更新実装と同じ-pr-で)）は本項の具体例。

ただし **ROE を超えてはならない**（超える局面は §6 でエスカレーション）。枠（ROE/SOP）自体の不備を発見した場合は、本筋を止めずに [§8 自己改善の意見具申](#8-自己改善の意見具申フィードバックループ)で後追い具申する。

### 10.3 成功の定義と優先順位

**成功とはコードを書くことではなく、任務の達成である。** 判断が競合したときは次の優先順位で解決する（実装は目的ではなく手段）。

1. 指揮官の意図（Commander's Intent）
2. 制約遵守（ROE）
3. 任務達成（End State）
4. 実装品質
5. 実装速度

---

## 11. campaign ブランチ運用（AI エージェント向け）

campaign ブランチは、依存関係のある複数 Issue を連続処理するための中間ブランチである。
`campaign/<campaign-name>` の形式で作成し、issue branch をここに集約してから `main` へ取り込む。

### 11.1 ブランチ構成

```txt
main
  └─ campaign/<campaign-name>
       └─ issue/<issue-number>-<short-name>
            → PR to campaign/<campaign-name>
            → CI
            → 自動マージ（CI green + ラベル条件を満たした場合）
```

### 11.2 自動マージの条件

`.github/workflows/campaign-automerge.yml` が以下の条件をすべて満たした PR を squash merge する。

**必須条件（すべて満たすこと）**:

- PR の base が `campaign/*` である
- PR の head が `issue/*` または `claude/*`（`claude/campaign*` を除く）である
  （[ADR 0009](./decisions/0009-campaign-automerge-exception.md) の 2026-07-11 更新 /
  原型: family-tasks#296）
- `automerge:campaign` ラベルが付いている
- PR が draft ではない
- merge conflict がない
- CI（`ci` / `test` / `e2e` / `docs`）が完了し、failure / error がない

**停止条件（1つでも付いていればマージしない）**:

- `status:blocked`
- `needs:human-review`
- `risk:db-migration`
- `risk:release`

**非対象**（workflow は何もしない）:

- `main` 宛 PR
- `release` / `release/*` 宛 PR

squash merge が成功すると、workflow は `gh pr view --json closingIssuesReferences` で
PR がクローズ参照する issue（`Closes`/`Fixes`/`Resolves` #NN、大小無視。カンマ区切りや
複数行の列挙も含め GitHub 自身が解決する）を取得し、該当する各 issue に対して automerge 先の
campaign branch 名と「`campaign → main` は人間の追認待ち」（[ADR 0009](./decisions/0009-campaign-automerge-exception.md)）
である旨のコメントを投稿したうえでクローズする。これにより、base が `campaign/*` のため
GitHub 標準の auto-close-on-merge が発火しない campaign 配下の issue が、automerge 後も
`status:in-progress` のまま「稼働中」に見え続ける状態を防ぐ（詳細設計は
[ADR 0008](./decisions/0008-campaign-automerge-workflow.md) の追記を参照）。

詳細設計は [ADR 0008](./decisions/0008-campaign-automerge-workflow.md) を参照。

### 11.3 campaign branch への直接操作禁止

`campaign/*` への直接 push・手動 merge は行わない。取り込みはすべて
`campaign-automerge` workflow 経由に限定する（GitHub Free のため強制ではなく**運用ルール**）。

AI エージェントが campaign branch を操作できる範囲:

- issue branch の作成・push
- `campaign/*` 宛 PR の作成（`automerge:campaign` ラベルを付与して作成）
- `campaign/*` への直接 push は行わない

### 11.4 campaign → main の取り込み

`campaign/*` → `main` へのマージは**人間が明示判断**して手動で行う。
自動マージ対象は issue branch → campaign branch に限定され、campaign → main は対象外。

**PR の作成のみ**は、キャンペーンの最後の子イシューがマージされた時点で `campaign-automerge`
workflow が自動生成する（§11.8 / [ADR 0012](./decisions/0012-campaign-to-main-pr-autocreate.md)）。
これは「マージ待ちの PR を人間の前に用意する」工程の機械化であり、**マージそのものは従来どおり
人間の明示判断**のまま変わらない（追認の関所は不変）。

### 11.5 rebase 追従先

| PR の base | rebase コマンド |
|---|---|
| `main` | `git fetch origin main && git rebase origin/main` |
| `campaign/<name>` | `git fetch origin campaign/<name> && git rebase origin/campaign/<name>` |

### 11.6 マージ後の次イシュー自動 status:ready 遷移（cascade）

`issue/* → campaign/*` の PR がマージされた直後、`campaign-automerge` workflow 内の
追加ステップ（`Cascade next issue to status:ready`）が
**キャンペーン内の次イシューを自動的に `status:ready` へ遷移**させる。
これにより、ディスパッチルーチンが人間の手作業を待たずに推奨順で連鎖着手できる（原型: family-tasks#277）。

**トリガー**: `campaign-automerge` workflow が自動マージした場合に加え、**人間が
`issue/* → campaign/*` の PR を手動マージした場合**も同じ後処理（子イシューのクローズ +
次イシューの `status:ready` cascade）が動く（2026-07-11 拡張。[ADR 0010](./decisions/0010-campaign-automerge-cascade-ready.md) の
手動マージ経路節）。§11.3 のとおり campaign への手動マージは運用上避けるルールだが、
GitHub Free では機械強制できないため、手動マージが起きても cascade が滞留しない安全網とする。
`main` / `release` 宛 PR や campaign→campaign マージは対象外（共通の `Classify merge` ステップが
base が `campaign/*` かつ head が `issue/*`・`claude/*`（`claude/campaign*` を除く）であることを
判定してから後処理を起動する）。自動マージ経路と手動マージ経路が二重発火しないのは、
workflow 自身の `GITHUB_TOKEN` によるマージが `pull_request` イベントを再発火しない
GitHub Actions の仕様による（automerge はインライン実行、手動マージのみ `closed` イベント経由）。

**手順**:

1. どの子イシューをこのマージが「対応した」ものとして扱うかは、**マージした PR の head ブランチ名**
   （`issue/<N>-<slug>` または `claude/issue-<N>-<slug>`、直前の `Check conditions and merge`
   ステップの Condition 1b が `issue/*` または `claude/*`（`claude/campaign*` を除く）で
   あることをすでに強制している）から抽出した番号を優先する。PR 本文の closing
   keyword（`close(s/d)` / `fix(es/ed)` / `resolve(s/d)`、大小文字不問。GitHub が自動クローズと
   認識する語彙一式に合わせる）+ `#N` は、ブランチ名から番号が取れなかった場合のみのフォールバック
   として使う——本文はマージする側が自由に書ける地の文であり、ここだけを信頼すると
   無関係な作業の PR 本文に `Fixes #219` と書くだけで無関係な #219 側の cascade を誘発できてしまう
   （セキュリティレビューで指摘された confused-deputy パターン。[ADR 0010](./decisions/0010-campaign-automerge-cascade-ready.md) 参照）。
   「unresolved #219」「disclosed #218」のような地の文への誤爆を避けるため、
   closing keyword は単語境界で照合する。
2. 子イシュー本体の `Parent: #N` フィールド（命令テンプレの「⑤-a 依存 (Depends on #)」節に
   実際に使われている記法。例: #219/#220 → `Parent: #217`）を優先して親 epic を特定する。
   このフィールドは、対象 epic 自身の推奨順リストに子イシュー番号が実在するかを
   **必ず突き合わせて検証**する——`Parent:` が古い/誤った値を指していても黙って
   誤った親に乗せない。フィールドが無い・突き合わせが一致しない場合は、
   `type:epic` ラベル付き・open な Issue を列挙し推奨順リストに子イシュー番号が
   含まれるものを親 epic とみなす reverse-scan にフォールバックする
   （**キャンペーンブランチ名の文字列一致には依存しない**——epic body の
   「Campaign branch:」表記と実ブランチ名は乖離しうるため。
   [ADR 0010](./decisions/0010-campaign-automerge-cascade-ready.md) 参照）。
   reverse-scan で複数の open epic の推奨順リストに同じ子イシューが含まれる場合は
   **どちらか一方を推測せず**、マージされた PR にコメントを投稿して人間の確認を仰ぐ
   （Actions log は期限切れで消えるため、恒久的な記録として PR コメントを使う）。
3. 親 epic body から推奨順リストを抽出する。`### 実行順序` 見出し配下の番号付きリスト
   （例: `1. #218 完了確認`）を優先し、無ければ `### 対象 Issue` 見出し配下の `#NNN` 箇条書きに
   フォールバックする。epic 自身の番号（例: 末尾の `N. #<epic> QA`）は除外する。
4. 閉じた子イシューの直後のイシュー番号を特定する。
5. 次イシューが **open かつ `status:triage`** の場合のみ、`status:triage` を外し `status:ready` を付与し、
   遷移した旨をそのイシューへのコメントとして残す（Actions log より恒久的な監査証跡）。

**意図的にやらないこと**:

- `status:blocked` のイシューには一切触れない（次に進めない停止条件として維持する）。
- `status:ready` 以降（`status:in-progress` / `status:in-review` / `status:done` など）のイシューは
  スキップする——非 `status:triage` は「すでに人間または他のプロセスが状態を進めている」とみなし、追い越さない。
- 次イシューが見つからない（推奨順の末尾、または見つからない）・closed・親 epic が見つからない、
  いずれの場合も何もせず Actions log に理由を `echo` するのみ（fail-open）。**ただし** `gh` API
  呼び出し自体が失敗した場合（レート制限・認証・ネットワーク障害など）は「見つからない」と
  区別してジョブを失敗させ、Actions 上で可視化する（§ fail-open / ログ方式は
  [ADR 0010](./decisions/0010-campaign-automerge-cascade-ready.md) 参照）。

**この cascade がなぜ §4 の命令審査ゲートを経由しないか**: campaign 配下の子イシューは、
親 epic 自体が `control-mode:directive` として人間がレビュー・承認した時点で、各子イシューの
5項目相当の内容（何を・どの順で・なぜ）が epic body にすでに記載され、審査済みの意図の一部と
みなす（原型: family-tasks#277 起票時点の
前提）。cascade は「epic 承認時にすでに人間が決めた順序」を機械的に反映するだけであり、
新しい意図を審査なしに承認しているわけではない。ただし現状 [`command-review.md`](./routines/command-review.md)
は `status:triage` の Issue のみを走査するため、cascade で直接 `status:ready` に遷移した子イシューは
審査ルーチンの対象から外れる（§5 のステートマシンに third actor として追記済み）。
epic 起票後に子イシューの内容を差し替えるなど、epic レビュー時点の前提が崩れる運用をする場合は、
その子イシューに `status:blocked` を付けて cascade の対象から外し、人間が個別に確認すること。

**epic body の推奨順記法（今後の標準・既存 epic の書き換えは不要）**:

新規 epic を起票する際は、パーサが確実に拾えるよう次のいずれかの形式で書くことを推奨する。

> 例（family-tasks）: 既存の #217 / #230 はこの形式に合致しており、書き換え不要だった。

```md
### 実行順序

1. #218 完了確認
2. #219
3. #220
4. #261
5. #217 QA
```

番号付き `実行順序` が無い場合のみ、以下の `対象 Issue` 箇条書きにフォールバックする:

```md
### 対象 Issue

- #218: ...
- #219: ...
```

### 11.7 新規キャンペーンの抑制（ディスパッチ優先度）

ディスパッチルーチンは、着手済みの campaign が既にある間は**未着手の新しい campaign を起こさない**。
その代わりに、着手済み campaign の次 Issue を優先して着手する。`Parent:` を持たない単独 Issue は
この抑制の対象外であり、campaign の有無に関わらず通常どおり並行してディスパッチしてよい。

判定基準・優先順位アルゴリズムの詳細は本書では重複させず、
[`docs/routines/dispatch.md` ステップ 3-1](./routines/dispatch.md#3-1-campaign-優先度によるフィルタ新規-campaign-の抑制) を正とする。

### 11.8 campaign → main PR の自動生成（キャンペーン完了時）

§11.6 の cascade が「次イシューが epic の推奨順リストに存在しない」（＝マージされた子イシューが
推奨順の最後）と判定した地点で、`campaign-automerge` workflow は追加で
`campaign/* → main` の統合 PR を自動生成する（[ADR 0012](./decisions/0012-campaign-to-main-pr-autocreate.md)）。

**トリガー**: cascade の最終地点。ただし推奨順の末尾に到達したことだけでは完了とみなさない——
epic の推奨順リストに含まれる**全イシューが `CLOSED`** であることを改めて検証し、1件でも
未 close（open・存在しない）が残っていれば PR を作成せず理由を `echo` して正常終了する
（並び替え・スキップによる誤検知を避けるため。fail-open）。

**本文テンプレート**: 新規 `.github/PULL_REQUEST_TEMPLATE/campaign.md` を使う。
`campaign-automerge.yml` は checkout ステップを持たない設計（[ADR 0008](./decisions/0008-campaign-automerge-workflow.md)）
のため、テンプレートは GitHub contents API（`?ref=main`）で `main` 上の版を取得し、
`__EPIC_NUMBER__` / `__CAMPAIGN_BRANCH__` / `__CHILD_ISSUES__` の3プレースホルダを
bash のパラメータ展開のみで置換する（PR ブランチ側のコードは実行しない）。

**冪等性**: 同一 campaign ブランチに対して open な `campaign → main` PR が既にあれば、
新規作成しない（`gh pr list --base main --head <branch> --state open` で確認）。

**`automerge:campaign` を付けない理由**: base が `campaign/*` であることを要求する既存の
自動マージガードにより base=`main` では無効であり、加えて
[ADR 0009](./decisions/0009-campaign-automerge-exception.md) の主体区別
（自動マージ対象は `issue → campaign` のみ）に抵触しないためあえて付与しない。
base=`main` の PR は pr-review ルーチン（Opus、[ADR 0011](./decisions/0011-pr-review-routine.md)）の
自動レビュー対象に自然に入る。

**マージは人間**: 本節が自動化するのは PR の作成のみ。`campaign → main` のマージは
引き続き人間の明示判断であり、追認の関所（§5）は不変。詳細な設計判断・却下した代替案は
[ADR 0012](./decisions/0012-campaign-to-main-pr-autocreate.md) を正とする。

### 11.9 campaign ブランチの main 追従同期

**トリガー**: §11.6 の cascade と同じ eligibility。`issue/* → campaign/*` のマージ成功後
（automerge / 手動マージの両方）、cascade・close-child-issue の後続ステップとして走る
（原型: family-tasks#331）。

**仕組み**: GitHub の "Merge a branch" API（`POST /repos/{repo}/merges`）で `main` を
campaign ブランチへ**サーバサイドでマージ**する。`campaign-automerge.yml` は checkout
ステップを持たない設計（[ADR 0008](./decisions/0008-campaign-automerge-workflow.md) /
[ADR 0012](./decisions/0012-campaign-to-main-pr-autocreate.md)）のため、この API 呼び出しも
PR ブランチのコードを一切 checkout・実行せず、名前付き ref 同士のマージを GitHub 側に
依頼するのみで no-checkout 安全設計を維持する。

**結果分岐**: レスポンスの HTTP ステータスコードに応じて分岐する
（正典: `scripts/campaign-automerge-sync.sh` の `campaign_merge_status_action`）。

- **201（clean マージ）** → campaign ブランチが main 追従状態に更新される。
- **204（up-to-date）** → no-op。
- **409（コンフリクト）** → 自動解消せず、`main → campaign/<name>` の同期 PR を
  （`gh pr list` で既存 open PR を確認したうえで）冪等に起票し、人間が解消する
  （コンフリクトは人間が解消する運用）。
- その他のステータス → 大声で fail（Actions ログに可視化）。直前に完了している
  `issue → campaign` のマージ自体はこのステップより前に既遂であり、ロールバックしない。

**ADR 0009 の境界は不変**: これは `campaign → main` の統合ではない。ここで `main` は
常に campaign へ**マージされる側（head）**であり、`main` へ何かがマージされることはない。
`campaign → main` のマージが人間の明示判断であるという [ADR 0009](./decisions/0009-campaign-automerge-exception.md)
の主体区別に、本節は一切抵触しない。詳細な設計判断・却下した代替案は
[ADR 0014](./decisions/0014-campaign-main-sync.md) を正とする。

---

## 関連ドキュメント

- [`CLAUDE.md`](../CLAUDE.md) — AI の作法の入口
- [`docs/ROE.md`](./ROE.md) — 越えてはならない線・不可逆操作リスト・機械強制対応
- [`docs/PLAN.md`](./PLAN.md) — 要件定義・技術スタック・開発手法（**正**）
- ユビキタス言語文書（例: `docs/ubiquitous-language.md`。アダプタ側で作成・保守。§9） — ドメイン語彙の単一参照（随時更新）
- [`docs/mission-command.md`](./mission-command.md) — 任務型指揮の理論リファレンス
