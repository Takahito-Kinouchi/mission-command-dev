# 0011 — PR レビュールーチンを追加する（Opus によるコードレビュー）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）の第11号。
> 関連: [`docs/SOP.md`](../SOP.md) ／ [`docs/ROE.md`](../ROE.md) ／ [`docs/routines/README.md`](../routines/README.md) ／ [ADR 0003](./0003-manual-invocation-no-auto-trigger.md) ／ [ADR 0005](./0005-claude-routine-auto-dispatch.md)

- **状態**: 採用（Accepted）
- **日付**: 2026-07-07
- **出自**: family-tasks#288「コードレビューディスパッチルーチンを作成する」

---

## 背景・論点

Issue #288 は「`main` に対する PR 作成をトリガーとしてレビューする（Opus を使う）」を求めた。
しかし ADR 0003 / ADR 0005 は「GitHub のイベント（PR 作成含む）や API で Claude を自動起動する配線は設けない」
という制約を維持している——GitHub Actions の分数消費、および起動制御を機械へ渡す価値判断の委譲を避けるため。
「PR 作成をトリガーとして」という命令の文言を字義通り webhook イベントで実装すると、この制約に抵触する。

## 決定

**ADR 0005 と同じ「claude.ai ルーチンによる定期ポーリング」方式で実装する。** イベント駆動ではなく、
一定間隔で base が `main` の open PR を走査し、未レビューのものに Opus モデルでコードレビューを行い
所見を PR コメントとして投稿する第3のルーチンを追加する（プロンプト: [`docs/routines/pr-review.md`](../routines/pr-review.md)）。

1. **対象**は base が `main` の PR（`campaign/*` → `main` の追認前レビュー、および単独 Issue の `main` 直 PR を含む）。
   `issue/*` → `campaign/*` の PR は対象外——そちらは `campaign-automerge` workflow が別途 CI green を条件に
   自動マージする経路であり、追認前の最終ゲートは `campaign/*` → `main` 側にある。
2. **レビューはコメント投稿のみ**。マージ・承認・ラベルの `status:*` 遷移は行わない（追認の関所は不変。ADR 0005 と同じ境界）。
3. **既存ラベルの再利用**: 確度の高い指摘（CONFIRMED）がある場合のみ既存ラベル `needs:human-review` を付与し、
   人間の注意を引く（新規ラベルは追加しない）。
4. **冪等性**は PR コメント内のマーカー（`<!-- pr-review-routine -->`）と「マーカー後に新規コミットがあるか」で判定する。

## 根拠（任務型指揮との整合）

- ADR 0003 の懸念（GH Actions 分数消費・起動制御の機械委譲）はポーリング方式では生じない（ADR 0005 と同じ論拠）。
- 人間の三点（意図・ROE・追認）は不変: レビューは「所見の提示」までであり、取り込みの可否は引き続き人間が握る。
- 既存ラベル（`needs:human-review`）を再利用することで、ラベル体系を肥大化させない。

## 影響

- 追加: `docs/routines/pr-review.md`、本 ADR。
- 変更: `docs/routines/README.md`（ルーチン一覧・セットアップ手順・カデンス目安に第3のルーチンを追記）、
  `CLAUDE.md`（運用規約の記述を3ルーチン構成に更新）。
- 既存の `campaign-automerge` workflow・ラベル体系（`sync-labels`）は不変。

## 却下した代替案

- **GitHub Actions の `pull_request` イベントで Claude を起動**: ADR 0003 の懸念（GH Actions 分数消費、
  イベント駆動起動の機械委譲）に逆戻りするため不採用。
- **新規ラベルの導入（例: `reviewed:opus`）**: PR コメントのマーカーで冪等性を判定できるため、
  ラベル体系を増やす必要はないと判断。

## 非対象・限界

- ルーチンの実体（実行間隔・接続リポジトリ）は claude.ai 側設定であり、本リポジトリでは
  「設定可能な状態（プロンプト + ガイド）」までを Definition of Done とする（ADR 0005 と同じ限界）。
- レビュー精度・見逃しのリスクは人間の最終レビュー（追認の関所）で補う——本ルーチンは補助的な追加ゲートである。
