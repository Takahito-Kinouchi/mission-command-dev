# 0005 — claude.ai のルーチンで命令審査とディスパッチを自動化する

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）の第5号。
> 関連: [`docs/PLAN.md`](../PLAN.md) ／ [`docs/SOP.md`](../SOP.md) ／ [`CLAUDE.md`](../../CLAUDE.md) ／ [mission-command.md](../mission-command.md)

- **状態**: 採用（Accepted）
- **日付**: 2026-06-22
- **出自**: family-tasks#54「claude のルーチン機能を使って命令審査とイシュー実行を自動化する」
- **上書き**: [ADR 0003](./0003-manual-invocation-no-auto-trigger.md)（Supersedes）。あわせて family-tasks#52 のステートマシン（`status:ready` 廃止・`status:triage`→`status:backlog` 改称）を見直す。

---

## 背景・論点

[ADR 0003](./0003-manual-invocation-no-auto-trigger.md) は「イシューをトリガーに Claude を **API / GitHub Actions** から自動起動する設計」を破棄し、起動を人間の手動に確定した。主たる懸念は次の2点だった:

1. **GitHub Actions の利用時間制限**（無料プラン）を実装エージェントの dispatch で消費してしまう。
2. 起動（いつ・どのイシューに着手するか）の制御権を機械へ渡すと、命令の取捨選択という価値判断まで委譲してしまう。

その帰結として命令審査は着手時へ移り、family-tasks#52 で `status:ready` は空状態として廃止、`status:triage` は `status:backlog` へ改称された。

しかし **claude.ai アプリの「ルーチン（routine）」機能**は、GitHub Actions とは別経路で Claude を定期実行できる。これは ADR 0003 の懸念 1（GH Actions 時間）を生じさせない。ルーチンに「命令審査」と「定期ディスパッチ」を担わせれば、自動化を再導入できるのではないか——というのが Issue #54 の試み。

## 決定

**claude.ai のルーチン機能を用いて、命令審査と着手ディスパッチを自動化する。** ただし GitHub Actions / API トリガーによる自動起動は引き続き設けない（ADR 0003 の懸念 1 を再導入しない）。

1. **審査ルーチン**: 一定間隔で `status:triage` のオープン Issue を検出し、[`docs/SOP.md` §4](../SOP.md#4-命令審査ゲートルーチン) の命令審査（5項目充足）を回す。合格 → `status:ready`、不備 → `status:needs-clarification` + 不足点コメント。
2. **ディスパッチルーチン**: 一定間隔で `status:ready` のオープン Issue を選び、Claude Code に着手起動する。着手で `status:ready` を外し `status:in-progress` を付与、以降は SOP §1 の標準手順に入る。
3. **ラベルの復活**: 上記フローのため `status:triage`（命令審査待ち）と `status:ready`（自動ディスパッチ待ちの在庫）を `.github/labels.yml` へ復活させる。`status:backlog` は「人間が自動ディスパッチ対象外へ退避する任意の保留」へ役割を変える。
4. **起票時の自動付与**: 新規 Issue にはテンプレ既定ラベルで `status:triage` を付与する（`mission.yml` / `improvement.yml`）。
5. **ルーチンの実体は claude.ai 側**: ルーチン本体（接続リポジトリ・実行間隔・プロンプト）は人間が claude.ai 上で設定する。リポジトリにはルーチンが用いるプロンプトと設定ガイドを [`docs/routines/`](../routines/) として置く。

## 根拠（任務型指揮との整合）

- 懸念 1（GH Actions 時間）はルーチン経路では発生しないため、ADR 0003 の根拠の一角が外れる。
- 懸念 2（価値判断の委譲）について、人間の三点（①意図＝Issue 起票、②制約＝ROE、③結果＝追認マージ）は不変。ルーチンが着手を起こしても、着手時に SOP §4 の命令審査を通り、不可逆・密結合なら統制型へ回帰し、最終マージは人間の一票（自己マージ禁止の deny-list）を必ず通る。ディスパッチは「How をいつ起こすか」の自動化であり、「何を・なぜ」と「取り込みの可否」は人間に残る。
- 命令審査を起票後（ルーチン）に戻すことで、`status:ready` が「審査済み・着手待ちの在庫」として再び滞留点の意味を持つ（#52 の廃止理由が解消される）。

## 影響

- 変更: `.github/labels.yml`（`status:triage`/`status:ready` 復活、`status:backlog` の役割変更）、`.github/ISSUE_TEMPLATE/mission.yml`・`improvement.yml`（既定ラベルを `status:triage` へ）、`docs/SOP.md`（§4 命令審査をルーチン実行へ、§5 ステートマシン、§6 起動）、`CLAUDE.md`・`docs/PLAN.md`（手動起動前提の記述をルーチン自動化＋手動併用へ）、各種クロスリンク。
- 追加: 本 ADR、`docs/routines/`（設定ガイド + 審査/ディスパッチのプロンプト）。ADR 0003 冒頭に Superseded バナーを追記（本文は履歴として保持）。
- 既存の同期 workflow（`sync-labels` / `sync-milestones`）と品質ゲート CI は不変。ラベルの反映は `sync-labels` がそのまま担う（新規ワークフロー不要）。

## 却下した代替案

- **GitHub Actions で issues イベント dispatch を再導入**: ADR 0003 の懸念 1（GH Actions 時間消費）に逆戻りするため不採用。ルーチンは GH Actions 経路を使わない。
- **手動起動のみ（現状維持）**: 起票と着手のタイムラグや、家族運用での「着手の起こし忘れ」を人手に依存し続ける。ルーチンで懸念 1 が消えた以上、自動化の利得を採る。
- **`status:backlog` を廃止**: 自動ディスパッチ対象から人間が明示的に外す「保留」の置き場として有用なため、役割を変えて温存。

## 非対象・限界

- ルーチンの実体（実行間隔・接続リポジトリ・プロンプト本体の登録）は claude.ai 側設定であり、本リポジトリ単体では受け入れ条件を完全には自動検証できない。リポジトリ成果物は「設定可能な状態（プロンプト + ガイド + ラベル/テンプレ）」までを Definition of Done とする。
- 実行間隔（カデンス）の最適値は運用で調整する。初期値の目安は [`docs/routines/README.md`](../routines/README.md) に記す。
- エスカレーションの様式（`status:awaiting-human` + 構造化質問）と発火条件、自己マージ禁止の関所は変更しない。
