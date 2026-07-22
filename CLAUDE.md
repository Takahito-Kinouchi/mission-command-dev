# CLAUDE.md

> **未初期化のリポジトリの場合**: このテンプレートをまだ自分のプロダクト向けに初期化していないなら、
> 最初に `/mission-command:init` を実行すること。プレースホルダの置換から初回 push までを誘導する。

このリポジトリで作業する AI（Claude Code 等）が最初に読む**作法の入口**。詳細な手順と制約は以下に分かれている。**矛盾する場合は [`docs/PLAN.md`](./docs/PLAN.md) が正。**

| 文書 | 役割 | 主体 |
|---|---|---|
| **CLAUDE.md**（本書） | 作法の入口・運用規約のサマリと導線 | — |
| [`docs/SOP.md`](./docs/SOP.md) | 委譲された **How** の標準手順・品質ゲート・ラベルのステートマシン | AI 側の作法 |
| [`docs/ROE.md`](./docs/ROE.md) | 越えてはならない線・不可逆操作リスト・機械強制対応 | 人間が握る制約 |
| [`docs/PLAN.md`](./docs/PLAN.md) | 要件定義・技術スタック・開発手法の設計（**正**） | — |
| [`docs/mission-command.md`](./docs/mission-command.md) | 任務型指揮の理論リファレンス（土台） | — |

---

## このリポジトリについて

任務型指揮（Mission Command / Auftragstaktik）を Claude Code に適用する開発基盤のテンプレート。
`/mission-command:init` で自分のプロダクト向けに初期化した後は、Issue 駆動でそのまま実装を進める。
アプリ固有のスタック・データモデル・機能要件は `docs/PLAN.md`（初期化時に導入者が記述）を参照する。

---

## 開発コマンド

品質ゲートは常に `bash scripts/gate-*.sh` を唯一の入口として実行する（CI・ローカル・pre-commit で同一）。
ゲートは三層構成になっている。

```bash
# 即動作層: スタックに依存せず、テンプレート導入直後から動く汎用ゲート
bash scripts/gate-link-check.sh      # markdown のリンク切れ検査（lychee）
bash scripts/gate-markdownlint.sh    # markdown の体裁検査（markdownlint-cli2）
bash scripts/gate-review-report.sh   # PR 本文「レビューレポート」節の記載検証
bash scripts/gate-test-skip.sh full  # テスト無効化・意図的スキップの禁止
bash scripts/gate-placeholder.sh     # プレースホルダ（{{OWNER}} 等）残留検査

# プラガブル層: 同じ scripts/gate-*.sh だが、実コマンドは .mc/stack.conf の
# 環境変数（LINT_CMD 等）で導入先スタックに合わせて配線する。未設定なら
# grace no-op で skip → pass する（/mission-command:init が .mc/stack.conf.example
# から .mc/stack.conf を生成し配線する）。
bash scripts/gate-lint.sh
bash scripts/gate-typecheck.sh
bash scripts/gate-test.sh
bash scripts/gate-e2e.sh
bash scripts/gate-dep-scan.sh

# examples 層: プラガブル層に配線する具体コマンド・独自ゲートの実装例
ls examples/stacks/
```

- **即動作層**（`scripts/gate-*.sh`）はスタック非依存で、テンプレートを導入した時点から動く。
- **プラガブル層**（同じく `scripts/gate-*.sh`）は `.mc/stack.conf`（`/mission-command:init` が `.mc/stack.conf.example` から生成）の `*_CMD` を介してスタック固有のゲート（lint・型・test・E2E・依存スキャン）を接続する。未配線なら pass する grace no-op。
- **examples 層**（[`examples/stacks/`](./examples/stacks/)）は `.mc/stack.conf` に書くコマンド、または独自ゲートスクリプトの具体的な実装例を提供する。採用するスタックに近い例をコピー・参考にする。

各ゲートの詳細な適用範囲（変更種別ごとに何を回すか）と local/CI の対応表は
[`docs/SOP.md` §2](./docs/SOP.md#2-品質ゲート機械--ai-が回す) を参照。

---

## 開発の原則（任務型指揮）

- **委譲は最大化・制約は最小化（少なく明確に）。** How（実装・段取り・検証）は AI 内部で完結させる。人間は ①意図 ②制約（ROE）③結果の追認 の三点のみを握る（[mission-command.md §7](./docs/mission-command.md#7-理論の中核--人間の関与は三点に収斂する)）。
- **不可逆・密結合な局面では委譲をやめ統制型へ回帰**する。到達したらエスカレーションして人間に委ねる（[`docs/ROE.md` §1](./docs/ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない)）。

---

## 運用規約（必ず守る）

- **ルーチン自動化 ＋ 手動起動の併用**: claude.ai のルーチンが新規イシューの命令審査、`status:ready` の定期ディスパッチ（着手起動）、`main` 向け PR のコードレビュー、複雑度ホットスポットのリファクタリング Issue 起票を回す（[`docs/routines/`](./docs/routines/)）。人間の手動起動も併用可。GitHub のイシューイベントや API による自動起動はしない（GH Actions 時間を消費しない）。
- **着手の可視化**: ディスパッチで着手したら、**直ちに `status:in-progress` を付与し `status:ready` を外す**。複数エージェントが並列で動いてもイシュー一覧で対応中を判別できるようにする（[`docs/SOP.md` §1](./docs/SOP.md#1-標準手順着手--pr-まで) / [§5](./docs/SOP.md#5-ラベルのステートマシン誰が遷移させるか)）。
- **plan-first**: 着手前に実装計画を立てる。Issue（命令）の必須項目は審査ルーチンが命令審査し、不備は差し戻す（[`docs/SOP.md` §4](./docs/SOP.md#4-命令審査ゲートルーチン)）。
- **サブエージェント駆動の強制**: 実装・段取り・検証は `superpowers` のサブエージェント駆動に委譲する（AI 本体で直接実装しない）。委譲時のモデルは **実装・推論→`sonnet` / コマンド実行・報告・調査→`haiku`** で選びトークンを節制する（[`docs/SOP.md` §1.1](./docs/SOP.md#11-サブエージェントのモデル選択トークン節制)）。
- **worktree（並列稼働時は必須）**: 複数 Issue を並列で扱う場合は Issue ごとに worktree で分離する。
- **Conventional Commits**: コミットメッセージは Conventional Commits 形式。
- **テスト必須**: 変更にはテストを伴う。
- **品質ゲート ＝ `scripts/gate-*.sh` が唯一の入口**: PR 前にすべて緑にする（[`docs/SOP.md` §2](./docs/SOP.md#2-品質ゲート機械--ai-が回す)）。AI サブエージェント系レビュー（`code-simplifier` / レビューエージェント / セキュリティレビュー）は CI では動かさず、プッシュ前にローカル実行し、所見を PR 本文のレビューレポート節に記載する。
- **追認の関所**: AI は**自己マージ禁止**。最終マージは人間の一票を通す（[`docs/SOP.md` §5](./docs/SOP.md#5-ラベルのステートマシン誰が遷移させるか)）。（`issue/*→campaign/*` は GitHub Actions workflow による自動マージという例外あり）
- **機密情報を絶対にコミットしない**: 秘密は各種 secret 管理機構のみで扱う（[`docs/ROE.md` §2](./docs/ROE.md#2-機密情報コミット禁止機械強制)）。
- **自己改善の意見具申**: 既存 SOP で対処できない例外／ROE 想定外の振る舞いを検知したら、[`docs/SOP.md` §8](./docs/SOP.md#8-自己改善の意見具申フィードバックループ) に従い意見具申 Issue を起票する（SOP 改善は AI が PR 起案可、**ROE 改善は意見具申のみ**で起案は人間）。

詳細な着手→PR の流れは [`docs/SOP.md` §1](./docs/SOP.md#1-標準手順着手--pr-まで) を参照。

---

## 標準ツールチェーン

リモート / ローカル / CI の三者で同一に動作させる。

| ツール | 用途 |
|---|---|
| `superpowers` | サブエージェント駆動の計画・実装・検証 |
| `frontend-design` | UI 実装・モック承認（前倒し追認ゲート） |
| `code-simplifier` | レビュー前の簡素化（[`plugins/mission-command/skills/code-simplifier/`](./plugins/mission-command/skills/code-simplifier/)。ベンダリング元は [`NOTICE.md`](./NOTICE.md) 参照） |
| `serena` | セマンティックなコード検索・シンボル単位の編集を MCP 経由でサブエージェントに提供するコードインテリジェンスツール |
| `gitleaks` | 機密情報スキャン（pre-commit + CI） |
| `lychee` | markdown のリンク切れ検査 |
| `markdownlint` | markdown の体裁検査 |
