# 0012 — campaign → main PR の自動生成（キャンペーン完了時）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）第12号。
> 関連: [ADR 0008](./0008-campaign-automerge-workflow.md) /
> [ADR 0009](./0009-campaign-automerge-exception.md) /
> [ADR 0010](./0010-campaign-automerge-cascade-ready.md) /
> [`docs/SOP.md` §11.8](../SOP.md#118-campaign--main-pr-の自動生成キャンペーン完了時) /
> family-tasks#297 /
> family-tasks#299

- **状態**: 採用（Accepted）
- **日付**: 2026-07-09
- **出自**: family-tasks#297 / family-tasks#299

---

## 背景

[ADR 0010](./0010-campaign-automerge-cascade-ready.md) の cascade は、`issue/* → campaign/*` の
マージ後にキャンペーン内の**次イシュー**を自動で `status:ready` へ遷移させる。しかし、推奨順の
**最後の子イシュー**がマージされた後の `campaign/* → main` 統合 PR は、これまで人間が手作業で
起票するほかなく、自動化が途切れていた。

Issue #297 の調査では、そもそも `campaign/* → main` の PR に使える**キャンペーン粒度のテンプレート**
自体が存在しないことも判明した。既定の `.github/pull_request_template.md` は「1 命令 = 1 Issue」を
前提にした帰責監査証跡であり、複数の子 Issue をまとめて `main` へ統合する PR の構造（親 epic への
`Closes`、完了した子 Issue 一覧、campaign 粒度の品質ゲート）を表現できない。

---

## 決定事項

### トリガー: cascade の最終地点（推奨順リストの末尾）

`Cascade next issue to status:ready` ステップ（[ADR 0010](./0010-campaign-automerge-cascade-ready.md)）が
`find_next_in_order` で次イシューを見つけられなかった場合——すなわち、マージされた子イシューが
epic の推奨順リストの最後だった場合——を「キャンペーン完了の可能性がある地点」とみなす。

ここで**末尾に到達したことだけ**を完了の根拠にはしない。並び替えやスキップにより、実際にはまだ
残っている子イシューがある状態で「推奨順の末尾に見える」ケースを誤検知しうるため、
`create_campaign_to_main_pr` ヘルパーは**推奨順リストに含まれる全イシューが `CLOSED`** であることを
改めて検証してから PR 作成に進む。1件でも未 close（存在しない・open）であれば作成せず、
理由を `echo` して正常終了する（fail-open。[ADR 0008](./0008-campaign-automerge-workflow.md) /
[ADR 0010](./0010-campaign-automerge-cascade-ready.md) の方針を踏襲）。

### 本文テンプレートの取得元: contents API（`?ref=main`）

`campaign-automerge.yml` は [ADR 0008](./0008-campaign-automerge-workflow.md) の設計判断により
**checkout ステップを持たない**（PR ブランチのコードを実行しない安全設計）。この方針を維持するため、
新規テンプレート `.github/PULL_REQUEST_TEMPLATE/campaign.md` は `git checkout` ではなく
GitHub の contents API（`gh api repos/$REPO/contents/.github/PULL_REQUEST_TEMPLATE/campaign.md?ref=main`）
から `main` ブランチ上の版を直接取得する。プレースホルダ（`__EPIC_NUMBER__` / `__CAMPAIGN_BRANCH__` /
`__CHILD_ISSUES__`）は bash のパラメータ展開（`${BODY//pattern/replacement}`）のみで置換し、
`sed` 等の外部コマンドや PR ブランチ上のスクリプトは経由しない。

### PR の作成のみを自動化する。マージはしない

`create_campaign_to_main_pr` は `gh pr create` で `campaign/* → main` の PR を作るところまでで、
**マージは一切行わない**。`campaign → main` のマージは引き続き人間の明示判断であり
（[ADR 0009](./0009-campaign-automerge-exception.md) の限定例外は `issue → campaign` のみに適用され、
本 ADR で拡張しない）、**追認の関所は不変**。この PR の自動生成は「マージ待ちの PR を人間の前に
用意する」工程の機械化であり、取り込みの最終判断を機械へ渡すものではない。

生成した PR には `automerge:campaign` ラベルを付けない。理由は二重: (1) `campaign-automerge.yml` の
既存ガード（Condition 1: base が `campaign/*` であること）により base が `main` の PR はそもそも
自動マージ対象にならず付与しても無効、(2) 仮に将来ガードを緩めた場合でも
[ADR 0009](./0009-campaign-automerge-exception.md) の主体区別（自動マージ対象は `issue → campaign` に
限定）に抵触する。base が `main` の PR は既存の pr-review ルーチン（Opus,
[ADR 0011](./0011-pr-review-routine.md)）の自動レビュー対象に自然に入る。

### 冪等性

同一 campaign ブランチに対して open な `campaign → main` PR が既にあれば、新規作成しない
（`gh pr list --base main --head <branch> --state open` で確認）。ワークフローは複数イベント
（`pull_request` の各種 action、`workflow_run`）で複数回起動しうるため、二重 PR 作成を防ぐ。

### レビューレポート3節の実文言化

自動生成される `campaign → main` PR もコード差分を含みうるため、CI の `gate-review-report`
（`scripts/gate-review-report.sh`）が PR 本文の code-simplifier / レビューエージェント /
セキュリティレビューの3見出し＋実質記載を要求する。新規テンプレート
`.github/PULL_REQUEST_TEMPLATE/campaign.md` はこの3節を HTML コメントではなく実文言
（各子 PR が campaign マージ前に個別レビュー済みであること、統合差分の追加レビューは
pr-review ルーチン＋人間の追認が担うこと）で満たす。

### fail 方針

[ADR 0008](./0008-campaign-automerge-workflow.md) / [ADR 0010](./0010-campaign-automerge-cascade-ready.md)
を踏襲する: 完了条件未達（推奨順リストに未 close のイシューが残る）・既に open な PR がある、
いずれも `echo` + `return 0` の fail-open とし、cascade 全体を止めない。一方、テンプレート取得の
失敗（API エラー・空応答）と `gh pr create` の失敗は `return 1`（呼び出し元で `exit 1`）として
Actions 上で可視化する——これらは「まだやることがある」ではなく「やるべきことが実行できなかった」
状態であり、黙って握り潰すと campaign 完了が誰にも気づかれないまま放置されるため。
いずれの失敗も、直前に完了している `issue → campaign` のマージ自体をロールバックすることはない
（マージは既遂の副作用であり、このステップが取り消せる対象ではない。ADR 0010 の cascade と同じ扱い）。

---

## ADR 0009 との整合

[ADR 0009](./0009-campaign-automerge-exception.md) は「自動マージの対象は `issue → campaign` に
限定され、`campaign → main` は人間判断」という主体区別を定めている。本 ADR は**この区別を変更しない**。
「PR を作成する」ことと「PR をマージする」ことは別の操作であり、本 ADR が機械化するのは前者のみ。
`campaign → main` のマージ主体は引き続き人間であり、ADR 0009 の表は不変。

---

## 却下した代替案

- **別ワークフローとして新設する**: cascade ステップ（`Cascade next issue to status:ready`）が
  親 epic の解決・推奨順リストの抽出・`BASE_REF`（campaign ブランチ名）の把握をすでに行っており、
  別ワークフローで同じ解決処理を再実装すると重複するため、既存 cascade ステップ内に組み込んだ。
- **推奨順リストの末尾位置だけで完了と判定する**: 推奨順の並び替えやイシューの飛ばしがあった場合、
  実際にはまだ残っている子イシューがあるのに「末尾に見える」ケースを誤検知しうる。
  推奨順リストの**全イシューが `CLOSED`** であることを確認する方式に変更した。
- **checkout してテンプレートを読む**: [ADR 0008](./0008-campaign-automerge-workflow.md) の
  no-checkout 設計（PR ブランチのコードを実行しない安全設計）に反するため不採用。contents API
  経由で `main` 上の版を直接取得する方式にした。
- **生成 PR に `automerge:campaign` を付与する**: base が `campaign/*` であることを要求する既存の
  自動マージガードにより base=`main` では無効であるうえ、[ADR 0009](./0009-campaign-automerge-exception.md)
  の主体区別（`campaign → main` は人間判断）に抵触するため付与しない。
