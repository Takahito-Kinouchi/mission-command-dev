# {{PROJECT_NAME}} — 要件定義 & 開発手法設計（テンプレート）

> **これは記入式のテンプレートです。** 「開発手法 — 任務型指揮(Mission Command)による AI 駆動開発」節はこのフレームワークの標準機構としてほぼそのまま使えます。それ以外の節（プロダクト概要・Commander's Intent・技術スタック・機能要件・ロードマップ）は空欄になっているので、導入するプロジェクトの内容で埋めてください。
>
> **`/mission-command:init`** を実行すると、対話形式でこのテンプレートの空欄を埋める作業をガイドします。手動で埋める場合は、各節の「（ここに記入）」を該当プロジェクトの内容に置き換えてください。
>
> 本書は例として `family-tasks`(個人の家族向けタスク管理アプリ)という具体プロジェクトでの適用を `> 例（family-tasks）: …` の形で随所に添えています。これは理解の助けであり、テンプレートとしての本文ではありません。

---

## プロダクト概要（ここに記入）

> 何を・誰のために作るか、現状の課題、ゴールを記述する節。Context（背景・目的）・確定済みの方針（ユーザー/ステークホルダーの回答）を含める。

- **Context(背景・目的)**: （このプロダクトが解決する課題・現状の不便を記入）
- **ゴール**: （何を実現するか。範囲・非範囲を明記）
- **確定済みの方針**: （すでに合意済みの重要な意思決定を箇条書きで）

> 例（family-tasks）: Notion で運用していた家族のタスク管理（毎日の家事チェック・子どもの幼稚園準備・献立と買い物）を、Cloudflare Workers 上の 1 Web アプリに統合し、毎日タスクの自動リセット・プッシュ通知・買い物リスト自動集計を実現する、家族限定（Cloudflare Access）の非公開アプリ。

---

## Commander's Intent（ここに記入）

> 任務型指揮の①「意図を発する」に対応する節。AI が自律判断する際の拠り所となる、What/Why の価値判断基準を言語化する（[`docs/mission-command.md` §7①](./mission-command.md#7-理論の中核--人間の関与は三点に収斂する)）。実装の詳細ではなく「何を良しとするか」を書く。

- **What**: （このプロジェクトが最終的に到達すべき状態）
- **Why**: （なぜそれをやるのか。優先順位判断のよりどころ）
- **良し悪しの判断基準**: （AI が指標同点の局面で迷ったときに参照する価値観。例: 「速度より安全」「シンプルさ優先」等）

---

## 技術スタック宣言（ここに記入）

> 採用技術とその選定理由を一覧化する節。「開発手法」節の標準ツールチェーン（下記）とは別レイヤー——ここはアプリを動かす技術スタック、標準ツールチェーンは AI 駆動開発を回すための運用ツール。

| 領域 | 採用 | 理由 |
|---|---|---|
| （実行環境） | | |
| （バックエンド） | | |
| （フロント） | | |
| （DB） | | |
| （認証） | | |
| （テスト） | | |
| （ツール/パッケージ管理） | | |

> 例（family-tasks）: Cloudflare Workers + Hono(TypeScript) + Vue 3(Vite/PWA) + Cloudflare D1(Drizzle ORM) + Cloudflare Access 認証 + Vitest。詳細は元プロジェクトの技術スタック表を参照。

---

## 機能要件・ロードマップ（ここに記入）

> 機能要件をコンテキスト/モジュール単位に整理し、段階導入のロードマップ（Phase = Milestone）に落とす節。各 Phase は後続の Issue 分解の単位になる。

### 機能要件

（コンテキスト/モジュールごとに要件を記述）

### ロードマップ（段階導入）

- **Phase 0**: （基盤・スキャフォールド）
- **Phase 1**: （最初の価値を届ける最小機能）
- **Phase N**: （…）

> 例（family-tasks）: Phase 0 基盤 → Phase 1 毎日チェックリスト+伝言板+恒常ルール → Phase 2 期限付き単発TODO → Phase 3 PWA+プッシュ通知 → Phase 4 献立+買い物リスト自動集計 → Phase 5 不定期作業。

---

## 開発手法 — 任務型指揮(Mission Command)による AI 駆動開発

参照資料: 分隊長理論(任務型指揮)スライド/台本。基本思想 = **委譲は最大化・制約は最小化(少なく明確に)**。理論の土台は [`docs/mission-command.md`](./mission-command.md) を参照。本節はその実装の配線。

### 原則(人間に残る三点 / Auftrag・ROE・Accountability)

- 人間は **①意図を発する(What/Why = Commander's Intent)/②線を引く(ROE = 越えてはならない禁止)/③結果を引き受ける(最終追認とマージ)** の三点のみ担う。
- How(実装・段取り・検証)は **AI 内部で完結**。人間は How を発注しない。
- **二つの担保装置だけが「判断の人間帰属」を保証する**(文書では保証されない):
  - **装置① 制約の機械的強制(ROE)** — 人間が設定し、機械が強制。AI は起案も追認もできない。
  - **装置② 追認の関所(マージゲート)** — 最終的な取り込みは必ず人間の一票を通す。
- **任務型 ⇄ 統制型の切替**: 不可逆・密結合な局面(=地雷原)では委譲をやめ、人間が手順を直接握る統制型に戻す。

### ① 命令(Auftrag)としての Issue テンプレ

Issue = 部隊への命令。`.github/ISSUE_TEMPLATE/mission.yml` を命令様式にする。必須項目:

1. **意図(Intent / What・Why)** — 何を、なぜ。価値判断の拠り所。
2. **最終状態(End State / Definition of Done)** — 達成された状態の定義。
3. **受け入れ条件(検証可能)** — テスト/コマンドで機械検証できる形。イシュー固有の制約があればここに検証可能な形で含める。
4. **指揮様式(control-mode)** — 任務型(mission)/ 統制型(directive)。**可逆性 × 結合度**で判定する(不可逆・密結合 = 地雷原 → directive。前倒し追認ゲートの要否もこの判定に連動)。命令に渡るのはこの判定結果のみで、可逆性・結合度は別個に持たせない(原型: family-tasks#40)。
5. **依存(Depends on #)** / 領域・Phase。

> この5項目が揃って初めて「有効な命令」。揃わなければ後述の命令審査で差し戻す。
> **ROE はイシュー単位では切らない。** ROE は repo 全体の単一レイヤー(`docs/ROE.md`)であり命令ごとに再掲しない。命令固有の制約は ROE ではなく③受け入れ条件/②最終状態で表現する(原型: family-tasks#18)。

### ② ROE(人間が握る制約・機械強制)

- **不可逆・密結合操作リスト(統制型に回帰 = AI に委譲しない)**: 本番デプロイ・本番 DB への破壊的操作、secrets の変更、`main` への force-push、インフラ削除、認証/アクセス制御ポリシーの変更など、プロダクト固有の不可逆操作を列挙する（詳細は `docs/ROE.md` §1（ここに記入）)。
- **機械的強制の手段**: ブランチ保護(`main` 直 push 禁止・人間レビュー必須・CI 必須)、CODEOWNERS、CI の禁止操作ガード(破壊的コマンド検出で fail)、`paths` 保護(マイグレーション/デプロイ設定/`.github/` 変更時は人間追認を強制)。
  - > 例（family-tasks）: GitHub Free + private で native なブランチ保護 / Ruleset / CODEOWNERS 必須レビューが使えない環境では、ローカル `pre-push` フック(`main` 直 push 禁止)+ Claude deny-list(AI 自己マージ禁止)+ SOP 規律で代替した(原型: family-tasks#8)。
- **機密情報コミット禁止(機械強制)**: 秘密情報検出ツール（例: gitleaks 等の secrets scanner）を **pre-commit フック + CI 必須チェック**の二重で実行し、API トークン・秘密鍵・認証情報等の混入を検出したら fail。`.gitignore` で `.env` 系ファイルを除外し、秘密は各プラットフォームの secret 管理機構のみに置く。
- ROE は `docs/ROE.md` に集約し、可能な限り CI・ブランチ保護・pre-commit へ機械化して落とす。

### ③ SOP(AI 側の作法 = 委譲された How の中身)

`docs/SOP.md` / `CLAUDE.md` に定義。標準手順:

- 着手前に**実装計画を立てる**(plan-first)→ サブエージェント駆動で実装 → **レビューエージェント/セキュリティレビュー(プッシュ前ローカル) + CI 通過後に PR**(レビュー所見は PR 本文のレビューレポート節)。
- 並列稼働のため **worktree 必須**(Issue 間の分離)。Conventional Commits。テスト必須。
- **前倒し追認ゲート**: 可逆性が低い/主観が入る領域(例: UI 変更)は、最終マージを待たず手順途中にモック承認等の人間追認を挿入。

#### 標準ツールチェーン(SOP に固定。リモート/ローカル両環境で同一に動作させる)

1. **実装は `superpowers` を用いたサブエージェント駆動**で実施(計画立案・実装・検証をサブエージェントへ委譲)。**サブエージェント駆動は強制**し、委譲時のモデルは **実装・推論を伴うタスク=`sonnet` / コマンド実行・報告・調査=`haiku`** で選びトークンを節制する(`docs/SOP.md` §1.1)。
2. **UI 実装は `frontend-design` を使用**し、**モックアップ or スクリーンショットの人間承認を得てから本実装**に進む(= 前倒し追認ゲートの具体手段。`reversible:low` の UI 変更に必須)。
3. **レビュー前に `code-simplifier` をサブエージェント実行**し、簡素化を反映してから PR レビューへ回す。
4. **コミット前に秘密情報スキャンを実行**(下記④/②でゲート化)。

#### ツールの調達方式(リポジトリにコミットして両環境=リモート/ローカルで共有)

| ツール | 入手元(公開・同名) | ライセンス | 配置方式 |
|---|---|---|---|
| `superpowers` | `obra/superpowers`(`obra/superpowers-marketplace`) | MIT | **プラグイン marketplace**。`.claude/settings.json` の `extraKnownMarketplaces` + `enabledPlugins: superpowers@superpowers-marketplace`(多数スキル+フックのフレームワーク型のため skills 直置きでは動作せず marketplace 方式が正) |
| `frontend-design` | `anthropics/claude-code`(公式) | Anthropic 商用 ToS | **公式プラグイン marketplace**。`enabledPlugins: frontend-design@claude-code-plugins`(再配布不可のためベンダリングせず公式を有効化) |
| `code-simplifier` | `getsentry/skills` | Apache-2.0 | **スキルをベンダリング** → `.claude/skills/code-simplifier/`(自己完結・出典明記) |
| `gitleaks` / `lychee` / `markdownlint` | OSS(各プロジェクト公式配布) | OSS 各種 | **SessionStart フック(bootstrap スクリプト)**で導入 + pre-commit + CI。gitleaks = 機密情報スキャン、lychee = markdown リンク切れ検査、markdownlint = markdown 体裁検査 |
| `serena` | `oraios/serena`(PyPI 配布名: `serena-agent`) | MIT | **project-scoped MCP サーバー**。`.mcp.json`(リポジトリにコミット)で `uvx --from serena-agent==<pin>` 起動を定義 + `scripts/bootstrap-uv.sh`(**SessionStart フック**で `uv`/`uvx` を導入)+ `.claude/settings.json` の `enabledMcpjsonServers`(人間承認済み)で事前承認。PyPI(`pypi.org`/`files.pythonhosted.org`)経由に統一(GitHub リポジトリ scoping を敷くリモート実行環境では `git+https://github.com/...` の取得が組織ポリシーで拒否されうるため、両環境で同一に動作する調達元へ切替) |

- 上記は `.claude/`(`settings.json` の marketplace/`enabledPlugins`、`.claude/skills/`)を**リポジトリにコミット**して両環境で共有。プラグイン marketplace はネットワーク取得 + リポジトリ信頼時にインストール案内。
- 環境差を吸収するため **SessionStart フック**で gitleaks 等の導入・存在チェックを行う。
- CI(GitHub Actions)でも同じチェック(secrets スキャン / lint / 型 / test / link-check)を再現し、ローカル・リモート・CI の三者で結果を一致させる。

### ④ 品質ゲート と 追認の関所(別物として分離)

- **品質ゲート(機械/AI が回す = SOP 側)**: PR 時に **秘密情報/脆弱性スキャン** + lint + 型検査 + test + `code-simplifier`(レビュー前)+ レビューエージェント(superpowers `code-review`)+ セキュリティレビュー(`security-review`)。緑でなければマージ不可。レビューエージェントとセキュリティレビューは AI サブエージェントのため **CI では動かさずプッシュ前にローカル実行**し、所見を PR 本文のレビューレポート節に記載する(SOP §1/§2)。
- **追認の関所(人間の一票 = 装置②/結果責任)**: **AI は自己マージ禁止**。native なブランチ保護が使えない環境では、AI のマージ・自己承認は **Claude deny-list** で遮断し、マージは人間が手動で行う(`docs/ops/branch-protection.md`（ここに記入。原型: family-tasks の `docs/branch-protection.md`))。品質ゲートが緑でも、取り込みの最終判断は人間。
- **帰責の監査証跡**: PR は Issue を必ずリンク、承認者(人間)を記録。誰がどのマージを通したかを追跡可能に。

### ⑤ ラベルのステートマシン(誰が遷移させるか)

| ラベル | 意味 | 遷移主体 |
|---|---|---|
| `status:triage` | 起票直後・命令審査待ち | 起票で自動付与(テンプレ既定ラベル)→ 審査ルーチン(AI) |
| `status:needs-clarification` | 命令の5項目に不備 → 追加確認待ち | 審査ルーチン(AI)→ 人間が補完 |
| `status:ready` | 命令審査合格・自動ディスパッチ待ちの在庫 | 審査ルーチン(AI) |
| `status:backlog` | 保留(自動ディスパッチ対象外へ人間が退避。任意) | 人間 |
| `status:in-progress` | エージェント実行中 | ディスパッチで付与(ルーチン or 人間起動・AI) |
| `status:in-review` | PR 提出・品質ゲート検証中 | PR 作成(AI) |
| `status:awaiting-human` | 人間の追認 or 例外指示待ち | AI(エスカレーション/マージ前) |
| `status:blocked` | 依存未完 or 停止条件 | AI/人間 |
| `status:done` | マージ完了 | マージ(人間) |

- 補助ラベル: `area:*`(モジュール/コンテキスト単位。ここに記入)、`type:*`(feat/chore)、`control-mode:mission|directive`(任務型/統制型)、`reversible:low`。
- **Milestone = Phase**、GitHub Projects のボードを上記 status で構成。

### ⑥ 起動・命令審査・エスカレーション(運用フロー)

- **ルーチン自動化 ＋ 手動起動の併用**: claude.ai のルーチンが ①`status:triage` の命令審査と ②`status:ready` の定期ディスパッチ(着手起動)を回す。人間の手動起動も併用可。**GitHub のイシューイベントや API で Claude を自動起動する配線は設けない**(GH Actions 時間を消費しない)。`status:triage` の付与はテンプレ既定ラベルで自動化する。
- **命令審査ゲート(ルーチン = SOP の一部)**: 審査ルーチンが `status:triage` のオープン Issue を検出し、AI が命令テンプレ5項目の充足を判定する。
  - 合格 → `status:ready`(自動ディスパッチ待ち)へ遷移し、ディスパッチルーチンが着手を起こす。
  - 不備 → `status:needs-clarification` + 不足点を Issue にコメントして**追加確認を要求**し、停止して人間の補完を待つ。
- **並列制御**: worktree 分離 + 依存(`Depends on`)順序。同一 paths 競合を避ける。並列に動かすかは人間が起動時に判断する(WIP の機械的上限は設けない)。
- **エスカレーション(例外指示を仰ぐ)** — 発火条件と様式:
  - 発火: ①ROE 抵触/不可逆操作に到達 ②命令不備・意図が曖昧 ③CI 連続失敗・**ループ/予算上限** ④**価値判断が必要(指標が同点)**。
  - 様式: `status:awaiting-human` 付与 + Issue/PR に**構造化された問い**(選択肢と既定案)を投稿して停止。人間の回答で再開。④は理論上の非委譲事項として必ず人間に選ばせる。
- **ガードレール**: 1 Issue あたり最大試行回数・実行予算・停止条件を定義 → 超過でエスカレーション。

### Git/CI 基盤(上記を機械化する土台)

- **Git 運用**: GitHub Flow。Issue ごとに feature ブランチ → PR → 人間承認 → squash merge。`main` は常にデプロイ可能。
- **CI/CD**(GitHub Actions): PR 時に品質ゲート、`main` マージ時にデプロイ(プロジェクト固有のデプロイ手順・secrets はここに記入)。本番デプロイは不可逆操作のため自動化範囲とロールバック手順を ROE で明示。
- **ドキュメント/設定**: `CLAUDE.md`(SOP/作法)、`docs/ROE.md`、`docs/SOP.md`、`.github/ISSUE_TEMPLATE/mission.yml`、`.claude/`(plugins/agents/skills 設定 + SessionStart フック)、pre-commit 設定(secrets スキャン)、README(セットアップ手順)。

> 例（family-tasks）: 起動方式は claude.ai のルーチン自動化 ＋ 手動起動に確定(GitHub Actions / API からのエージェント dispatch は不採用。原型: family-tasks の ADR 0005 が ADR 0003 を上書き)。ルーチンの実行間隔は運用で調整。

---

## 出典・従属関係

- **本書(PLAN.md)が正。** [`docs/SOP.md`](./SOP.md)・[`docs/ROE.md`](./ROE.md) は本書の該当節を実運用向けに展開した**従属文書**であり、矛盾する場合は本書を優先する。
- 理論の土台は [`docs/mission-command.md`](./mission-command.md)。
- ドメイン語彙集を導入する場合は `docs/ubiquitous-language.md`（ここに記入。ファイル作成後にこの節からリンクする）を単一参照とする。

---

## 次のステップ(実装には入らない)

> このテンプレートを埋めたら、要件定義・技術スタック設計・開発手法の設計に基づいて Issue 分解ドラフトを作成する。Milestone = Phase、各 Issue は「①意図 ②最終状態 ③受け入れ条件 ④指揮様式 ⑤依存」の5項目で起票する。コード実装には入らない。Issue の作成自体も承認後まで保留する。

1. 上記の空欄セクションを埋め、Phase 0（基盤構築）から Issue 分解ドラフトを作成する。
2. ドラフトを GitHub Issue 化(Milestone/Label/受け入れ条件/依存を付与)。
3. Phase 0 から GitHub Flow + CI/自動デプロイの下で着手。
