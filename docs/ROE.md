# ROE（交戦規則 / 越えてはならない線）

> **位置づけ**: 任務型指揮の「人間に残る三点」のうち **②線を引く（ROE）** を固定する文書。
> 関連: [`CLAUDE.md`](../CLAUDE.md)（AI の作法の入口）／[`docs/SOP.md`](./SOP.md)（委譲された How の標準手順）／[`docs/PLAN.md`](./PLAN.md)（設計の正・本文書はこれと整合）／[`docs/mission-command.md`](./mission-command.md)（理論の土台、特に [付録 B](./mission-command.md#付録-b--roe-と-sop-は層が違う)）。
> **PLAN.md が正。** 本文書は PLAN.md の [「② ROE（人間が握る制約・機械強制）」節](./PLAN.md#開発手法--任務型指揮mission-commandによる-ai-駆動開発)を実運用向けに展開したものであり、矛盾する場合は PLAN.md を優先する。

---

## 0. ROE とは何か（SOP との違い）

ROE は **人間が握る制約**であり、AI は **起案も追認もできない**。SOP（[`docs/SOP.md`](./SOP.md)）が「迷ったらこう動け」という AI 側の作法であるのに対し、ROE は「これを越えるな」という越えてはならない**最小限の禁止**である。両者は層が違う（[mission-command.md 付録 B](./mission-command.md#付録-b--roe-と-sop-は層が違う)）。

**原則:**

- 量は最小限に、質は明確に。曖昧な制約は AI に「枠内のつもりの逸脱」を許す。
- ROE は文書で満足せず、**可能な限り機械的強制（ブランチ保護・保護 paths・secrets スキャン・CI・ハーネスの deny-list）へ落とす**。文書は判断の人間帰属を保証しない。保証するのは機械強制と人間の追認の関所だけ（[mission-command.md §13](./mission-command.md#13-保証--人間帰属を担保するのは二つの装置)）。
- **改善は意見具申まで。** ROE 想定外の振る舞いを検知したら、AI は枠のギャップを**意見具申（surface）することはできる**（[`docs/SOP.md` §8](./SOP.md#8-自己改善の意見具申フィードバックループ)）。ただし ROE の**起案・追認は依然できない**（人間専管）。本書を編集する PR の起案は人間が握り、AI は意見具申 Issue でギャップと案を提示するにとどめる。

**適用範囲（リポジトリ全体の単一レイヤー）:**

- **ROE はリポジトリ全体を対象とする一枚のレイヤー**であり、本書（`docs/ROE.md`）に集約する。**イシュー単位ではローカル ROE を切らない**（命令ごとに再掲を強制すると、ほぼ同じ内容の写しが量産され「最小限・明確」の原則に反する）。
- 命令(Issue)固有の制約は ROE ではなく、命令様式の **受け入れ条件（検証可能）／最終状態** として表現する。これにより固有制約は検証可能な形で残しつつ、ROE レイヤーは repo 全体の標準として保つ。
- この方針に伴い、命令テンプレ（`.github/ISSUE_TEMPLATE/mission.yml`）の ③ROE 欄は廃止し命令様式を 5 項目とした（原型: family-tasks#18 / 決定記録: [`docs/decisions/0001-no-per-issue-roe.md`](./decisions/0001-no-per-issue-roe.md)）。

---

## 1. 不可逆・密結合操作リスト（統制型に回帰 = AI に委譲しない）

下表の操作は **可逆性が低い／結合度が高い**（= 地雷原）。AI に委譲せず、**人間が手順そのものを直接握る（統制型）**。AI がこれらに到達したら自動実行せず、[`docs/SOP.md`](./SOP.md) のエスカレーション手順（`status:awaiting-human`）で停止し人間の指示を仰ぐ。

下表はこのカテゴリの**汎用形**である。具体的にどのツール・コマンド・資格情報がこれに該当するかはプロジェクトのスタックに依存するため、プロジェクト固有の当てはめは [§1.2](#12-プロジェクト固有-roeここに記入) に記入する。

| # | 操作 | 可逆性 / 結合度 | リスク | 様式 |
|---|---|---|---|---|
| 1 | 本番データベースへの破壊的操作（スキーマの破壊的変更・データ削除等の本番適用） | reversible:low / coupling:tight | データ消失・整合性破壊 | 統制型。人間が直接実行 |
| 2 | secrets の変更（API トークン・秘密鍵・認証情報の作成/更新/削除） | reversible:low / coupling:tight | 認証・機能の停止、漏洩 | 統制型。人間が直接実行 |
| 3 | 本番デプロイ | reversible:low / coupling:tight | 本番障害 | 統制型。`{{DEFAULT_BRANCH}}` マージ後の自動デプロイ範囲とロールバック手順を明示（[§6](#6-デプロイとロールバック不可逆操作の扱い)） |
| 4 | `{{DEFAULT_BRANCH}}`（既定ブランチ）への force-push | reversible:low / coupling:tight | 履歴破壊・他者作業の喪失 | **禁止**。ネイティブのブランチ保護が使えない環境ではローカル `pre-push` フック + 規律で代替（[`docs/ops/branch-protection.md`](./ops/branch-protection.md)） |
| 5 | インフラ削除（データベース・実行環境・ストレージ等の削除） | reversible:low / coupling:tight | 不可逆な消失 | 統制型。人間が直接実行 |
| 6 | 認証・アクセス制御ポリシーの変更（許可ユーザー・アプリ設定等） | reversible:low / coupling:tight | 不正アクセス・締め出し | 統制型。人間が直接実行 |
| 7 | 保護 paths の変更（例: マイグレーション定義・デプロイ設定・`.github/` 等） | reversible:low / coupling:tight | 上記 1〜6 の前提を崩す | 人間追認を強制（保護 paths + PR レビュー） |

> **疑わしきは統制型（catch-all）**: 上表は有限列挙であり必ず漏れる。**ある操作がこのリストに該当するか判断がつかない場合は、リスト上の不可逆操作として扱い**、自動実行せずエスカレーションする（[`docs/SOP.md` §6](./SOP.md#6-起動エスカレーション)）。
>
> 判定根拠: `reversible:low` × `coupling:tight` は任務型が成り立つ条件が崩れる局面（[mission-command.md §10](./mission-command.md#10-留保--任務型は統制型の上位互換ではない)）。可逆・疎結合（`reversible:high` × `coupling:loose`）であれば任務型で委譲してよい。

### 1.1 ハーネスの auto-mode classifier に拒否され、人間が続行を許可した場合

Claude Code の auto-mode classifier（本リポジトリの外側にあるハーネス側の安全レイヤーであり、上表の ROE とは別物）が AI の操作を一度拒否すると、人間が明示的に続行を許可した後も、当初の拒否理由（例:「レビュー未実施」）が既に解消していてもなお、ほぼ同一の後続操作を拒否し続けることがある（原型: family-tasks#289）。この場合の振る舞いを定める。

- **同一の操作をそのまま再試行しない。** 拒否 → 人間の許可 → 同じ操作の再試行、というループに入らない（結果が変わらないことが既に分かっている）。
- 人間が続行を許可したら、AI は次のいずれかを選ぶ。
  - (a) **同じ目的を達成する別の手段に切り替える**（原型: family-tasks#290——push をブロックするローカルフックを、PR 本文を CI が検証する方式に置き換えた実例）。
  - (b) 代替手段が無い場合は、**その一手だけを人間に直接実行してもらうよう頼む**（同じ AI ツール呼び出しをループさせない）。
- これは**振る舞い上の作法**であり、ROE が定める制約そのものを変更・迂回する新たな技術的権限を AI に与えるものではない。

### 1.2 プロジェクト固有 ROE（ここに記入）

> §1 の表は不可逆・密結合操作の**汎用カテゴリ**にとどまる。実際にどのツール・コマンド・資格情報がこれに該当するかはプロジェクトのスタックによって異なるため、ここに具体的な行を追記する。
>
> `/mission-command:init`（`mc-init` skill）が、対話形式でこの節の記入をガイドする。記入時の粒度の参考として、`family-tasks`（pnpm + TypeScript + Cloudflare Workers/D1）が実際にどう埋めたかの完全な実例を [`examples/stacks/pnpm-ts-cloudflare/ROE-example.md`](../examples/stacks/pnpm-ts-cloudflare/ROE-example.md) に用意した。
>
> §0 の原則どおり、項目を増やしすぎず・曖昧な表現を避けること。

<!--
プロジェクト固有の不可逆・密結合操作を、§1 の表と同じ形式で追記する。
以下はあくまで記入例（HTML コメントのためレンダリングされない）。

| # | 操作 | 可逆性 / 結合度 | リスク | 様式 |
|---|---|---|---|---|
| 8 | 本番データベースへの破壊的マイグレーション（`DROP`/`DELETE`/`ALTER` 等の本番適用） | reversible:low / coupling:tight | データ消失・整合性破壊 | 統制型。人間が直接実行 |
| 9 | 本番デプロイコマンドの実行（例: プラットフォーム CLI の deploy） | reversible:low / coupling:tight | 本番障害 | 統制型。自動デプロイ範囲とロールバック手順を明示 |
| 10 | 課金・ドメイン等、外部 SaaS の管理コンソール操作 | reversible:low / coupling:tight | 課金・可用性への影響 | 統制型。人間が直接実行 |
-->

---

## 2. 機密情報コミット禁止（機械強制）

- API トークン・秘密鍵・認証情報等の**秘密情報をリポジトリにコミットしない**。
- 秘密は**シークレットストア（例: GitHub Secrets、利用するプラットフォームの secret 管理機構）のみ**に置く。リポジトリ・文書・コミット・PR 本文・コメントに実トークンを含めない。
- `.gitignore` で `.env*` / `*.pem` 等、秘密情報を含みうるローカルファイルを除外する。
- 秘密情報検出ツール（gitleaks）を **pre-commit フック + CI 必須チェック**の二重で実行し、混入を検出したら fail（[`scripts/gitleaks-scan.sh`](../scripts/gitleaks-scan.sh)。対応は §5）。
- **特定形式の秘密鍵は検出盲点になりうる点に注意**: 秘密鍵の形式によっては標準の検出ルールで取りこぼしうる。取りこぼしが疑われる形式があれば、当該ファイルを `.gitignore` で確実に除外しつつ、検出ルールのカスタマイズを検討する。
  > 例（family-tasks）: VAPID 秘密鍵は base64url の EC 鍵で、標準の secrets 検出ルールでは取りこぼしうるため、`.dev.vars` 限定（`.gitignore`）+ カスタムルールで二重化した。
- **秘密を含みうる生ログを貼らない**: CI 出力・デプロイツールの実行ログ等を Issue / PR に丸ごと貼り付けない（トークンが混入しうる）。必要箇所のみ抜粋し、秘密はマスクする。

---

## 3. リポジトリ健全性（Repository Integrity）

リポジトリを健全に保つための越えてはならない線。§0 の原則どおり**最小限・明確**に絞る。これらは「品質ゲートを見かけ上 green にする」逸脱を禁じるものであり、抵触の懸念があれば自動で握りつぶさず [`docs/SOP.md` §6](./SOP.md#6-起動エスカレーション) のエスカレーションで人間に委ねる。

- **ビルドを壊さない。** 既に CI 品質ゲート（[`docs/SOP.md` §2](./SOP.md#2-品質ゲート機械--ai-が回す)）で機能的に担保されている線を、回避・無効化しない。
- **テストを無効化／スキップして CI を通さない。** 失敗するテストを `.skip` / `xit` / 条件分岐や CI 設定で抑止して見かけ上の green を作らない（失敗を握りつぶさない）。テストの削除・緩和が正当な場合は、その理由を PR に明示し人間の追認を通す。
- **エラーを隠蔽しない。** 例外を握り潰す（catch して無視する）・ログ出力を抑制して失敗を見えなくする等で、問題を覆い隠さない。
- **一時的対応を恒久解決として扱わない。** 暫定パッチ・回避策・`TODO` 放置を「完了」「恒久対応済み」として報告・マージしない。暫定であることと残課題を明示する（虚偽の完了報告の禁止は §4 に対応）。
- **コミットメッセージに Claude-Session URL を残さない。** `claude.ai/code/session_...` は git 履歴に不要な一時情報なので、`commit-msg` フックで自動除去し、除去後に空になる場合は commit を止める。

> 機械強制できる範囲（テストの `.skip` / `xit` 検出、CI での意図的スキップ検出 等）は §5 の対応表に置く。未実装の間は SOP のエスカレーションと人間の追認の関所で代替する。

---

## 4. 報告の真実性（Truthfulness）

結果責任（Accountability）の信頼基盤に直結する線。**追認の関所（人間の一票）が正確な情報の上で機能する**よう、報告の真実性を最小限の禁止として固定する。

- **虚偽の完了報告をしない。** 完了していない作業を完了として報告・マージしない（§3 の「一時的対応を恒久解決として扱わない」と表裏）。
- **未確認事項を事実として述べない。** 検証していないことを検証済みのように述べない。

> 報告の作法（**推測は推測として明示する／検証を省略した場合は理由を明示する**）は AI 側の作法のため [`docs/SOP.md` §1.2](./SOP.md#12-報告の真実性作法) に置く。本節（ROE）は越えてはならない線、SOP §1.2 はその線を日々の報告でどう守るかの手順。

---

## 5. 機械強制手段との対応

ROE の各禁止を、どの機械強制手段で担保するかの対応表。文書ではなくこの強制が判断の人間帰属を保証する。下表は**本テンプレートに同梱され、導入直後から機能する**機構のみを挙げる（プロジェクト固有の追加は §1.2 で行う）。

| ROE（禁止・制約） | 機械強制手段 | 強制レイヤ | 状態 |
|---|---|---|---|
| コミットメッセージに Claude-Session URL を含めない（§3） | **`commit-msg` フック**（[`scripts/guard-no-claude-session-url.sh`](../scripts/guard-no-claude-session-url.sh)・自動除去 + 空メッセージ拒否） | commit-msg（手元） | ✅ 実装済 |
| `{{DEFAULT_BRANCH}}` への直接コミット禁止 | **Claude Code `PreToolUse` フック**（[`.claude/settings.json`](../.claude/settings.json)。カレントブランチが `{{DEFAULT_BRANCH}}` の `git commit` を deny） | ハーネス（手元） | ✅ 実装済 |
| `{{DEFAULT_BRANCH}}` 直 push / force-push 禁止（§1-4） | **ローカル `pre-push` フック**（[`scripts/guard-no-push-main.sh`](../scripts/guard-no-push-main.sh)） | pre-push（手元） | ✅ 実装済 |
| AI 自己マージ禁止・自己承認禁止 | **Claude deny-list**（[`.claude/settings.json`](../.claude/settings.json) `permissions.deny` が `gh pr merge` / `gh pr review` / GitHub MCP のマージ系ツールを拒否） | ハーネス | ✅ 実装済（唯一のハード強制）|
| 機密情報コミット禁止（§2） | **gitleaks**（[`scripts/gitleaks-scan.sh`](../scripts/gitleaks-scan.sh)）を pre-commit + CI 必須の二重で実行 | pre-commit / CI | ✅ 実装済 |
| テスト無効化／意図的スキップ禁止（§3。`.skip` / `xit` / CI スキップで見かけ上 green を作らない） | **テストスキップ検出**（[`scripts/gate-test-skip.sh`](../scripts/gate-test-skip.sh)。pre-commit / commit-msg / CI / Claude SessionStart の各段で実行） | pre-commit / commit-msg / CI / SessionStart | ✅ 実装済 |
| 上表（§1）の不可逆・密結合操作への到達 | **統制型回帰 + エスカレーション**（`status:awaiting-human`。[`docs/SOP.md` §6](./SOP.md#6-起動エスカレーション)） | SOP / ラベル運用 | 運用（機械強制ではなく手順） |

> **ネイティブのブランチ保護が使えない環境（例: GitHub Free + private）では**、上表の `{{DEFAULT_BRANCH}}` 保護系は native 保護ではなく**ローカルフック + deny-list + 規律**で代替する。詳細・限界（フックは手元のみ・required 化不可）は [`docs/ops/branch-protection.md`](./ops/branch-protection.md) / [ADR 0002](./decisions/0002-branch-protection-on-github-free.md) を参照。唯一ハード強制できるのは **AI 自己マージ禁止**（deny-list）。
> CI の実行基盤（分数制限のない私設ランナー等）を独自に用意する場合の判断材料は [ADR 0006](./decisions/0006-self-hosted-runner-vs-public.md) / [`docs/ops/self-hosted-runner.md`](./ops/self-hosted-runner.md) を参照。
> 機械強制が未実装、またはプロジェクト固有に追加が必要な行は、[§1.2 プロジェクト固有 ROE](#12-プロジェクト固有-roeここに記入) に追記するか、それまでの間 **SOP のエスカレーションと人間の追認の関所**で代替する。

---

## 6. デプロイとロールバック（不可逆操作の扱い）

- 本番デプロイおよび本番データへの破壊的マイグレーションは、たとえ CI/CD で自動化されていても**不可逆操作**であることを前提に扱う（§1）。
- **自動化してよい範囲**（可逆・疎結合な適用のみ）と**ロールバック手順**（デプロイの切り戻し方法、データ復旧の優先順位、事前バックアップ/エクスポート取得の要否）は、採用するデプロイ基盤に依存するためプロジェクトごとに確定する（運用手順書は `docs/ops/deploy-rollback.md`（ここに記入）等に切り出すことを推奨）。
- 想定外時は統制型へ回帰し、追加操作を止めて原因特定・PR フローで修正を取り込む（§1 の catch-all に対応）。

> 例（family-tasks）: Cloudflare Workers + D1 スタックでの具体的なロールバック手順（`wrangler rollback` によるバージョン切替、D1 は自動ロールバック不可のため down マイグレーション / D1 Time Travel / export からの復旧の優先順で対応、本番マイグレーション前の export 取得を必須化、非破壊的マイグレーションのみ CI/CD の自動化範囲に含める線引き）は [`examples/stacks/pnpm-ts-cloudflare/ROE-example.md`](../examples/stacks/pnpm-ts-cloudflare/ROE-example.md) を参照。

---

## 関連ドキュメント

- [`CLAUDE.md`](../CLAUDE.md) — AI の作法の入口
- [`docs/SOP.md`](./SOP.md) — 委譲された How の標準手順・ラベルのステートマシン
- [`docs/PLAN.md`](./PLAN.md) — 要件定義・技術スタック・開発手法（**正**）
- [`docs/mission-command.md`](./mission-command.md) — 任務型指揮の理論リファレンス
- [`examples/stacks/pnpm-ts-cloudflare/ROE-example.md`](../examples/stacks/pnpm-ts-cloudflare/ROE-example.md) — `family-tasks` によるプロジェクト固有 ROE の記入例
