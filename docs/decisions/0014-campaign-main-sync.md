# 0014 — campaign ブランチの main 追従同期

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）第14号。
> 関連: [ADR 0008](./0008-campaign-automerge-workflow.md) /
> [ADR 0009](./0009-campaign-automerge-exception.md) /
> [ADR 0010](./0010-campaign-automerge-cascade-ready.md) /
> [ADR 0012](./0012-campaign-to-main-pr-autocreate.md) /
> [`docs/SOP.md` §11.9](../SOP.md#119-campaign-ブランチの-main-追従同期) /
> family-tasks#331

- **状態**: 採用（Accepted）
- **日付**: 2026-07-13
- **出自**: family-tasks#331

---

## 背景

campaign ブランチは、campaign 完了（[ADR 0012](./0012-campaign-to-main-pr-autocreate.md)）
まで長期間 `main` から分岐したまま生き続ける。この間 `main` 側は他の作業で更新され続けるため、
campaign ブランチは `main` から乖離し続ける。family-tasks#230
では実際にこの乖離が 72 コミット分に達し、campaign 完了時の `campaign → main` PR で
一括して大きなコンフリクトが表面化した。子イシューが1つマージされるたびに `main` との差分は
積み上がる一方であり、campaign の最終盤になるほど解消コストが跳ね上がる構造的な問題である。

---

## 決定事項

### issue → campaign マージ後に main を追従マージする（follow-along sync）

`campaign-automerge` workflow は、`issue/* → campaign/*` の各マージ成功後
（automerge / 手動マージ双方、[ADR 0010](./0010-campaign-automerge-cascade-ready.md) の
cascade と同じ eligibility 判定を再利用）、続けて `main` を campaign ブランチへ**追従マージ**する。
乖離を campaign 完了時まで溜め込まず、子イシューがマージされるたびに小刻みに解消することで、
最終盤の一括コンフリクトを防ぐ。

### 機構: `POST /repos/{repo}/merges`（checkout しない）

GitHub の "Merge a branch" REST API（`POST /repos/{repo}/merges`、base=campaign ブランチ・
head=`main`）を使う。このエンドポイントは2つの ref を**サーバサイドでマージ**し、
呼び出し元は checkout もコード実行も一切行わない。

**`actions/checkout` + `git merge` + `git push` を採用しなかった理由**: campaign-automerge
workflow は [ADR 0008](./0008-campaign-automerge-workflow.md) の設計判断により意図的に
checkout ステップを持たない——`contents: write` の書き込み権限を持つワークフローが
PR ブランチのコードを checkout・実行することの危険性（悪意あるコードが書き込み権限を
奪取しうる）を avoid するためである。`git merge` によるローカルマージは、mainブランチと
campaign ブランチ双方のコードを実際に checkout してマージコミットを作る必要があり、
この no-checkout 安全設計に反する。`POST /merges` は他の `gh api` 呼び出し（例:
[ADR 0012](./0012-campaign-to-main-pr-autocreate.md) の contents API 経由テンプレート取得）
と同様、名前付き ref 同士のマージを GitHub 側に依頼するだけであり、この安全設計を維持できる。

### 結果分岐: clean / up-to-date / conflict / error

正典ロジックは `scripts/campaign-automerge-sync.sh` の `campaign_merge_status_action`
（HTTP ステータス → アクション文字列のマッピング）。`campaign-automerge.yml` は
checkout を持たないためこのファイルを実行時に source できず、同じロジックを
インライン YAML に個別実装する。両者の同期は `scripts/test-campaign-automerge-sync.sh` の
drift guard（ワークフロー YAML 中に正典のステータスコード・ステップ名断片が存在することを
grep で検証する）で強制する。

- **201（clean）** → `merged`。campaign ブランチがサーバ側で `main` 追従状態に更新される
  （push ステップは不要）。
- **204（up-to-date）** → `up_to_date`。no-op。
- **409（コンフリクト）** → `conflict`。**自動解消しない**（ROE: コンフリクトは人間が解消する）。
  代わりに `main → campaign/<name>` の同期 PR を `gh pr list` で既存 open PR の有無を
  確認したうえで冪等に起票し、人間が手動で解消する。
- **その他** → `error`。想定外のレスポンスとして大声で fail（Actions ログに可視化）。
  この失敗は fail-open——直前に完了している `issue → campaign` のマージ自体は
  このステップより前に既遂であり、ロールバックしない（[ADR 0010](./0010-campaign-automerge-cascade-ready.md) /
  [ADR 0012](./0012-campaign-to-main-pr-autocreate.md) と同じ扱い）。

### PR 作成失敗時のみ fail

コンフリクト自体は正常系（人間の解消を待つ運用上の想定内の分岐）として扱い `exit 0` する。
一方、同期 PR の作成コマンド（`gh pr create`）自体が失敗した場合は `exit 1` として
Actions 上で可視化する——「まだ人間の解消待ち」と「解消すべき PR がそもそも作られなかった」
は区別する必要があるため。

---

## ADR 0009 との整合

[ADR 0009](./0009-campaign-automerge-exception.md) は「自動マージの対象は `issue → campaign` に
限定され、`campaign → main` は人間判断」という主体区別を定めている。本 ADR は**この区別を
変更しない**。本 ADR が追加するマージは常に `main` を **head**（campaign へマージされる側）
として扱い、`main` を **base** として何かをマージすることは一切ない。`campaign → main` の
統合・マージは引き続き完全に人間の明示判断であり、ADR 0009 の表は不変。

---

## 副作用（Consequences）

- **利点**: campaign ブランチが `main` から大きく乖離しなくなり、campaign 完了時の
  `campaign → main` PR（[ADR 0012](./0012-campaign-to-main-pr-autocreate.md)）で
  一括した大きなコンフリクトが発生しにくくなる（family-tasks#230
  の再発防止）。
- **良性の副作用**: `main` を campaign ブランチへマージすると、その campaign ブランチを
  base にした他の open `issue/* → campaign/*` PR の `mergeable` が GitHub 側で
  再計算される。これは CI や automerge の再トリガーを誘発しない——`ci.yml` の push
  トリガーは `main` 限定であり、`campaign-automerge.yml` には push トリガーが存在しないため、
  再帰的な起動ループは発生しない。
- **リスク**: コンフリクトが多発する場合、同期 PR が積み上がり人間の解消負荷が増える
  可能性がある。ただし現状の想定では、これは campaign 完了時の一括コンフリクトを
  小分けに前倒しするものであり、総解消コストを増やすものではない。
- **失敗時の可視性**: 同期 PR 作成の失敗は `::error::` として Actions ログに残り、
  黙って握り潰されない。

---

## 却下した代替案

- **`actions/checkout` + `git merge` + `git push`**: [ADR 0008](./0008-campaign-automerge-workflow.md)
  の no-checkout 安全設計（PR ブランチのコードを実行しない）に反するため不採用。
- **コンフリクト時に自動解消（例: `-X ours` 戦略）を試みる**: コンフリクト解消は
  意味的な判断を要し、自動解消は意図しないコード消失やロジック破壊のリスクがある
  ため不採用。人間が解消する運用とした。
- **campaign 完了時（[ADR 0012](./0012-campaign-to-main-pr-autocreate.md) のトリガー）
  にのみ1回だけ同期する**: 乖離を溜め込んでから一括解消する現状の問題を再現するため
  不採用。子イシューのマージごとに小刻みに同期する方式とした。
