<!--
campaign → main 統合 PR 用テンプレート（キャンペーン粒度の帰責監査証跡）。
issue → campaign / 単独 → main の PR には既定の .github/pull_request_template.md を使う。

このテンプレートは campaign-automerge.yml が「キャンペーンの最後の子 Issue がマージされたとき」に
自動で読み込み、以下のプレースホルダを置換して campaign/<name> → main の PR 本文として使う
（docs/decisions/0012-campaign-to-main-pr-autocreate.md）:
  __EPIC_NUMBER__     … 親 epic（campaign 追跡 Issue）の番号
  __CHILD_ISSUES__    … 完了した子 Issue の一覧（- #NNN — <title>）
  __CAMPAIGN_BRANCH__ … 統合元の campaign ブランチ名（例: campaign/217-...）
人間が ?template=campaign.md で手動起票する場合は、上記トークンを手で埋める。
-->

# campaign 統合プルリクエスト（campaign → main）

## 対応する campaign (epic)

<!-- main へのマージで親 epic を自動クローズする（監査証跡） -->
Closes #__EPIC_NUMBER__

統合元ブランチ: `__CAMPAIGN_BRANCH__`

## 完了した子 Issue

<!-- 各子 Issue は issue/* → campaign/* の PR として個別に CI + SOP §1-8 レビューを通過し、
     campaign-automerge により squash マージ済み。 -->
<!-- markdownlint-disable-next-line MD036 -->
__CHILD_ISSUES__

## 概要 (What / Why)

<!-- このキャンペーンが達成した意図を epic の狙いと対応させて簡潔に。改めて追記する。 -->

## 品質ゲート（campaign 粒度）

<!--
各子 PR は campaign へのマージ時点で下記を個別通過済み（campaign-automerge の CI green 条件）。
本 PR では campaign ブランチ統合後の main 突き合わせ観点を確認する。
-->

- [ ] 各子 PR が `campaign/*` マージ時に CI（lint / 型 / test / semgrep 等）green を満たしていた
- [ ] campaign ブランチを `main` に対して rebase/更新し、コンフリクトが無い
- [ ] 統合後の型・test が緑（必要なら手元で再確認）
- [ ] pr-review ルーチン（Opus, base=main）のレビュー所見に対応済み

## レビューレポート (docs/SOP.md §1-10)

<!--
各子 Issue は campaign へのマージ前に code-simplifier / code-review / security-review を
ローカル実行済み（SOP §1-8）。本 campaign→main PR は統合差分に対する所見を本文に記載する
（本文一本化。別途 PR コメントは作らない）。CI の gate-review-report は本 3 節を検査する。
-->

### code-simplifier

各子 PR で campaign マージ前に実施済み。統合により新たな重複・過剰抽象が生じていないかを確認する。

### レビューエージェント

各子 PR で code-review 実施済み（campaign マージ条件）。統合差分の追加レビューは pr-review ルーチン（Opus, base=main）＋人間の追認が担う。

### セキュリティレビュー

各子 PR で security-review 実施済み。統合による新たなセキュリティ影響（権限・データフロー・マイグレーション順序）が無いことを確認する。

## campaign → main 統合レビュー観点

<!-- 子 PR 単位では見えない「まとめて main に入れること」による影響を確認する。 -->

- [ ] 子 Issue 間の相互作用・重複・打ち消しが無い
- [ ] マイグレーション/破壊的変更の順序・整合（該当時。無ければ N/A）
- [ ] ドキュメント（SOP / ADR / ubiquitous-language）の追随漏れが無い

## ROE 抵触の確認 (docs/ROE.md §1)

- [ ] 不可逆・密結合操作（本番 D1 マイグレーション / secrets / 本番 deploy / インフラ削除 / Access ポリシー / 保護 paths）に該当しない、または該当箇所は `status:awaiting-human` でエスカレーション済み。

## 承認者記録 (追認の関所 / docs/SOP.md §5) — ユーザーの追認必須

<!--
campaign → main のマージは AI 自動化の対象外。人間が明示判断でマージする（ADR 0009 不変）。
この PR の自動生成はマージではない——最終の一票は人間が握る。
-->

- 承認者: @
- [ ] 人間レビュアーによる追認を得た（self-merge ではない）
