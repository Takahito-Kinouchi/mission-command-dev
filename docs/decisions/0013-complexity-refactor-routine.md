# 0013 — 複雑度計測 + リファクタリング起票ルーチンを追加する

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）の第13号。
> 関連: [`docs/SOP.md`](../SOP.md) ／ [`docs/ROE.md`](../ROE.md) ／ [`docs/routines/README.md`](../routines/README.md) ／
> [ADR 0003](./0003-manual-invocation-no-auto-trigger.md) ／ [ADR 0005](./0005-claude-routine-auto-dispatch.md) ／
> [ADR 0011](./0011-pr-review-routine.md)

- **状態**: 採用（Accepted）
- **日付**: 2026-07-10
- **出自**: family-tasks#303

---

## 背景・論点

本プロジェクトには複雑度（cyclomatic complexity 等）を計測する仕組みが無く、コードの複雑度が高まっても
気づく機会が品質ゲート（lint / typecheck / test）の外側に取りこぼされていた。一方で、複雑度超過を
CI のハードゲートとして扱うと以下と衝突する:

- [ADR 0003](./0003-manual-invocation-no-auto-trigger.md) / [ADR 0005](./0005-claude-routine-auto-dispatch.md):
  GitHub Actions のイベント駆動トリガーで Claude を自動起動する配線は設けない方針。CI 上で複雑度超過を
  検知して即座に Issue を起票する webhook 型の実装は、この制約に抵触する。
- テストカバレッジの既定方針（[`docs/SOP.md` §1-6](../SOP.md#1-標準手順着手--pr-まで)）: 「数値%目標
  （ハード閾値）は持たせない — 実測はあくまで参考指標であり、判断は AI が行う」という方針を踏襲する。
  複雑度も同様に、CCN が閾値を超えたら機械的にビルドを落とす／Issue を強制的に起票するのではなく、
  AI が文脈（テスト網羅・変更頻度・責務）を踏まえて要否を判断すべきシグナルとして扱いたい。

Issue #303 はこの2点を踏まえ、「複雑度計測ツール（Lizard）を導入し、閾値超過を AI 判断のシグナルとして
使い、リファクタリングに値すると判定したものだけを命令審査（`status:triage`）に乗せるルーチン」を求めた。

## 決定

**uvx 経由の Lizard による report-only 複雑度計測スクリプトと、ADR 0005 / 0011 と同型の claude.ai
ルーチン（ポーリング方式）による起票フローを追加する。**

1. **計測**: `scripts/complexity-report.sh`（`pnpm complexity`）を新設する。`uvx lizard@1.23.0` で
   `src` / `web/src` の `.ts`/`.tsx`（テストファイル除外）を計測する。Lizard は `.vue` SFC 非対応のため
   `web/src` 配下は自然に `.ts`/`.tsx` のみが対象になる。**このスクリプトはブロッキングゲートではなく
   常に `exit 0` で終わる**（`gate-` 接頭辞を付けない）。閾値超過をどう扱うかの判断はルーチン（AI）に
   委譲する。
2. **起票ルーチン**: 第4のルーチンとして [`docs/routines/complexity-refactor.md`](../routines/complexity-refactor.md)
   を追加する。`pnpm complexity` の出力（CCN 等）をシグナルに、AI が文脈を踏まえてリファクタリングに
   値すると判定したホットスポットのみ、`status:triage` + `type:chore` + 該当 `area:*` のリファクタリング
   Issue を起票する（`type:refactor` は新設せず既存の `type:chore` を再利用）。
3. **ルーチンが新規 Issue を「起票」する点は既存3ルーチン（審査・ディスパッチ・PRレビュー）からの
   意図的な拡張である**（既存ルーチンはいずれも既存 Issue/PR の状態遷移・コメント投稿までで、新規
   Issue の起票は行わない）。この拡張後も人間の三点は保たれる: 起票された Issue は他の Issue と同じく
   命令審査ゲート（`status:triage` → `status:ready`/`status:needs-clarification`）とディスパッチルーチン
   を通り、最終マージは変わらず人間の一票（自己マージ禁止）を通る。**起票の起点が人間からルーチンへ
   広がるだけで、追認の関所は変わらない。**
4. **起票の洪水を避けるハードストップ**: 1回の run の起票上限を3件とする（`docs/routines/dispatch.md`
   の同時着手上限と同じ流儀）。

## 根拠（任務型指揮との整合）

- **ADR 0003 の懸念は生じない**: 複雑度計測は CI のブロッキングゲートではなく report-only であり、
  起票は GitHub Actions のイベント駆動ではなく claude.ai ルーチンのポーリング（ADR 0005 と同型）で
  行う。GH Actions の分数消費も、GitHub イベントによる Claude 自動起動配線も発生しない。
- **閾値は AI 判断のシグナル**: CCN 超過は「起票すべき」を機械的に決定しない。AI が変更頻度・テスト
  網羅・責務の妥当性を踏まえて判定する（[`docs/SOP.md` §1-6](../SOP.md#1-標準手順着手--pr-まで) の
  カバレッジ方針「判断は AI が行う」との整合）。
- **既存ラベル体系の再利用**: `status:triage` / `type:chore` / `area:*` はいずれも既存ラベルであり、
  新規ラベル（`type:refactor` 等）を増やさない。ラベル体系を肥大化させない([ADR 0011](./0011-pr-review-routine.md)
  と同じ判断)。
- **追認の関所は不変**: 起票された Issue も命令審査・ディスパッチ・人間の追認マージという既存の
  三段ゲートをそのまま通る。ルーチンが起票までできるようになっても、実装・マージの可否は人間の
  一票に変わりなく残る。

## 影響

- 追加: `scripts/complexity-report.sh`、`scripts/test-complexity-report.sh`、
  `docs/routines/complexity-refactor.md`、本 ADR（`docs/decisions/0013-complexity-refactor-routine.md`）。
- 変更: `package.json`（`complexity` / `test:complexity` スクリプト追加）、
  `docs/routines/README.md`（ルーチン一覧・セットアップ手順・カデンス目安に第4のルーチンを追記）、
  `CLAUDE.md`（運用規約の記述に複雑度リファクタリング起票ルーチンを追記）、
  `docs/SOP.md`（§7 標準ツールチェーンに Lizard を追記）。
- 既存の品質ゲート（lint / typecheck / test / review-report 等）・ラベル体系（`.github/labels.yml`）・
  `sync-labels` workflow は不変。

## 却下した代替案

- **(a) CI 上のハード閾値ゲート（CCN 超過でビルド失敗）**: [`docs/SOP.md` §1-6](../SOP.md#1-標準手順着手--pr-まで)
  のカバレッジ方針（数値%目標を持たせず判断は AI が行う）に反する。複雑度も同様に機械的な合否判定には
  しない。
- **(b) webhook（GitHub Actions の `push`/`pull_request` イベント）で Claude を起動して複雑度超過時に
  自動起票**: [ADR 0003](./0003-manual-invocation-no-auto-trigger.md) が禁じる「GitHub イベントで Claude を
  自動起動する配線」に該当するため不採用。
- **(c) 新規ラベル `type:refactor` の新設**: 既存の `type:chore`（雑務・整備）で表現できるため、ラベル
  体系を増やす必要はないと判断。

## 非対象・限界

- ルーチンの実体（実行間隔・接続リポジトリ・プロンプト本体の登録）は claude.ai 側設定であり、
  本リポジトリでは「設定可能な状態（プロンプト + ガイド）」までを Definition of Done とする
  （ADR 0005 / 0011 と同じ限界）。
- Lizard は `.vue` SFC を解釈できない。Vue コンポーネントのテンプレート/script 内ロジックの複雑度は
  本ルーチンの計測対象に含まれない（`web/src` の `.ts`/`.tsx` ファイルのみが対象）。
- 複雑度計測はあくまで補助シグナルであり、リファクタリングの要否・優先度の最終判断は AI（ルーチン
  実行時）および人間の追認に委ねる。見逃し・過検知のリスクは既存の命令審査ゲートで補う。
