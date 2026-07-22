# 0004 — イシューテンプレートから可逆性・結合度の選択を廃止する（命令に渡すのは指揮様式の判定結果のみ）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 関連: [`docs/SOP.md`](../SOP.md) ／ [`docs/PLAN.md`](../PLAN.md) ／ [`docs/ROE.md`](../ROE.md) ／ [`docs/mission-command.md`](../mission-command.md) ／ 命令テンプレ [`.github/ISSUE_TEMPLATE/mission.yml`](../../.github/ISSUE_TEMPLATE/mission.yml) ／ 意見具申テンプレ [`.github/ISSUE_TEMPLATE/improvement.yml`](../../.github/ISSUE_TEMPLATE/improvement.yml) ／ [ADR 0001](./0001-no-per-issue-roe.md)（命令様式から欄を廃した前例）

- **状態**: 採用（Accepted）
- **日付**: 2026-06-21
- **出自**: family-tasks#40「イシューテンプレートから可逆性と結合度の選択を廃止する」

---

## 背景・論点

命令テンプレ `.github/ISSUE_TEMPLATE/mission.yml` は、起票時に次の3つを別々の必須ドロップダウンで選ばせていた:

- ④-a 可逆性（`reversible: high / low`）
- ④-b 結合度（`coupling: loose / tight`）
- ⑤-d 指揮様式（`control-mode: mission / directive`）

しかし**指揮様式（mission / directive）は、可逆性 × 結合度から導かれる結論**である（不可逆・密結合 = 地雷原なら統制型に回帰する。[mission-command.md §10](../mission-command.md#10-留保--任務型は統制型の上位互換ではない) / [`docs/ROE.md` §1](../ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない)）。

エージェントが命令を受け取って必要とするのは、その**結論（mission か directive か）だけ**であり、結論に至った根拠（可逆性・結合度の生値）まで個別に渡す必要はない。3つを別々に持たせるのは情報の重複であり、「制約は最小限・明確に」の原則（[CLAUDE.md](../../CLAUDE.md)）に反する。

意見具申テンプレ `improvement.yml` も同じ3欄を持つが、こちらの指揮様式は**対象文書（SOP → mission / ROE → directive）**から決まる（[ADR 0003 自己改善](./0003-roe-sop-self-improvement-feedback.md)）。可逆性・結合度はそこでも結論を生む根拠でしかなく、別個に選ばせる意味はさらに薄い。

## 決定

**イシューテンプレートから可逆性・結合度の「選択（ドロップダウン）」を廃止する。命令に渡すのは指揮様式（mission / directive）の判定結果のみとする。**

- `mission.yml`・`improvement.yml` の `reversible` / `coupling` ドロップダウンを削除する。
- 可逆性 × 結合度は、**指揮様式をどちらに選ぶかの根拠（ガイダンス）**として `control-mode` 欄の説明文に残す。起票者（とりわけエージェント自身が起票する場合）が `mission` / `directive` を選ぶ拠り所になる。
- 命令の出力としては、可逆性・結合度を別個のフィールドとして持たせない（エージェントには結論だけが届く）。

## 影響

- `mission.yml`: `④-a 可逆性` / `④-b 結合度` を削除。指揮様式を ④ に繰り上げ（説明文に可逆性 × 結合度の判定根拠を明記）、依存/領域/Phase を ⑤-a〜c に。`id` 属性（`control-mode` ほか）は据え置き（将来の命令審査 workflow のパース安定性のため、表示番号のみ変更。[ADR 0001](./0001-no-per-issue-roe.md) の前例に倣う）。命令様式は **5項目のまま**（④が「可逆性・結合度」から「指揮様式（可逆性 × 結合度で判定）」に変わる）。
- `improvement.yml`: `reversible` / `coupling` を削除。指揮様式の説明に「可逆性 × 結合度はこの判定の根拠」を補記。
- `docs/SOP.md` §4（命令審査の5項目）・§8.2（意見具申の各欄）と `docs/PLAN.md` ①（命令テンプレの必須項目）の「可逆性・結合度の区分」を「指揮様式（可逆性 × 結合度で判定）」に置き換え。

## 非対象（残すもの）

- **可逆性・結合度という概念そのもの**は残す。これは指揮様式・前倒し追認ゲート・統制型回帰の判定軸であり、[mission-command.md §10](../mission-command.md#10-留保--任務型は統制型の上位互換ではない) / [`docs/ROE.md` §1](../ROE.md#1-不可逆密結合操作リスト統制型に回帰--ai-に委譲しない) / [`docs/SOP.md` §3](../SOP.md#3-前倒し追認ゲート) の記述は変更しない。
- **`reversible:*` / `coupling:*` ラベル**（[`.github/labels.yml`](../../.github/labels.yml)）は削除しない。テンプレートが自動付与していたものではなく、SOP §3（前倒し追認ゲート）や ROE §1 が概念表記として参照し続けるため、語彙として保持する。テンプレートが「選択」を廃止するだけで、概念・語彙は温存する。
- `docs/mission-command.md`（理論の土台）は変更しない（[ADR 0001](./0001-no-per-issue-roe.md) / [ADR 0003 自己改善](./0003-roe-sop-self-improvement-feedback.md) の前例に倣う）。

## 却下した代替案

- **可逆性・結合度を残し、指揮様式を自動導出する workflow を組む**: 起票時点で導出する機械はまだ無く、3欄の重複と起票者の手間が残る。結論（指揮様式）を直接選ばせる方が単純で確実。不採用。
- **可逆性・結合度ラベルごと廃止する**: SOP §3 の前倒し追認ゲート（`reversible:low` を概念表記として参照）と ROE §1 の判定根拠の語彙を壊す。Issue #40 の趣旨は「テンプレの選択廃止」であり概念の廃止ではない。不採用。
