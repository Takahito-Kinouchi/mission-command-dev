# 0003 — ROE/SOP の自己改善（意見具申）フローを導入する

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）の第3号。
> 関連: [`docs/SOP.md`](../SOP.md) ／ [`docs/ROE.md`](../ROE.md) ／ [`docs/PLAN.md`](../PLAN.md) ／ [`docs/mission-command.md`](../mission-command.md) ／ 意見具申テンプレ [`.github/ISSUE_TEMPLATE/improvement.yml`](../../.github/ISSUE_TEMPLATE/improvement.yml)

- **状態**: 採用（Accepted）
- **日付**: 2026-06-21
- **出自**: family-tasks#27「ROE/SOP の自己改善意見具申フローを組み込む」

---

## 背景・論点

運用中に「**既存 SOP で対処できなかった例外**」や「**ROE がカバーできなかった、ユーザー想定の範囲外の振る舞い**」に遭遇したとき、現状は**枠（ROE/SOP）そのものの不備を改善する制度的経路が無い**。気づいたギャップが取りこぼされ、同じ例外が再発する。

任務型指揮には、委譲された現場が枠の不備を指揮官に具申する **意見具申（feedback / Rückmeldung）** の経路がある（[mission-command.md 付録 B / §13](../mission-command.md#付録-b--roe-と-sop-は層が違う)）。これに相当する経路を本リポジトリの運用に制度化する。

### 中心的な論点 — ROE と SOP の非対称性

枠の改善を AI にどこまで委ねられるかは、**ROE と SOP で層が違う**ため非対称になる。

- **SOP は AI 自身の作法**（「迷ったらこう動け」）であり可逆寄り。改善 PR を AI が起案してよい。
- **ROE は人間が握る制約**であり、[`docs/ROE.md` §0](../ROE.md) と [mission-command.md §13](../mission-command.md#13-保証--人間帰属を担保するのは二つの装置) は **「AI は ROE を起案も追認もできない」** と定める。AI が ROE 本文を編集する PR を起案すると、この原則と衝突し人間帰属が曖昧化する。

この衝突を回避するには、AI の役割を **ギャップの surface（意見具申 / advisory）** に限り、ROE 本文を確定する起案は人間が握る形にする必要がある。意見具申は「起案」ではなく、追認の関所（人間のマージ）も従来どおり通る。

## 決定

**ROE/SOP の自己改善を「意見具申フロー」として制度化する。**

1. **SOP §8 として固定** — フィードバックループの位置づけ・トリガ・運用・経路を [`docs/SOP.md` §8](../SOP.md#8-自己改善の意見具申フィードバックループ) に明文化する。
2. **入口は Issue 先行** — 専用テンプレ `improvement.yml` で起票し、命令審査ゲート（§4）を通す。PR 直行はしない（枠の改善という重い変更こそ人間が意図を握る）。
3. **トリガ運用はエスカレーション拡張 ＋ 後追い具申** — トリガ検知時はまず §6 エスカレーションで本筋を止めて指示を仰ぎ、タスク解決後にギャップを意見具申 Issue として起票する。「いまの解決」と「枠の改善」を分離し、本筋を止めない。
4. **SOP 改善＝AI 起案可／ROE 改善＝意見具申のみ（起案は人間）** — この非対称を §8 の経路表で固定する。ROE 改善 Issue は `control-mode:directive`、SOP 改善 Issue は `control-mode:mission` を既定とする。
5. **専用 Issue テンプレ ＋ ラベル** — `.github/ISSUE_TEMPLATE/improvement.yml` を追加し、`type:improvement` ラベルを新設する。

## 影響

- `docs/SOP.md`: §8「自己改善の意見具申」を新設。§6 エスカレーションから §8 へクロスリンクを追加。
- `docs/ROE.md`: §0 に「AI は枠のギャップを意見具申（surface）できるが、ROE の起案・追認は依然できない（人間専管）」旨を追記し SOP §8 へクロスリンク。
- `CLAUDE.md`: 運用規約に「自己改善の意見具申」を 1 項追加。
- `.github/labels.yml`: `type:*` 節に `type:improvement` を追加（sync-labels は作成/更新のみで削除しないため安全）。
- `.github/ISSUE_TEMPLATE/improvement.yml`: 意見具申テンプレを新設（命令審査 5 項目に対応づく欄構成）。

## 却下した代替案

- **PR 直行（命令審査を飛ばす）**: Issue の文面は「改善命令は PR 形式」だが、枠の改善という重い変更ほど人間が意図を握るべきで、命令審査を飛ばすのは原則（Issue＝命令先行）に反するため不採用。意見具申 Issue → 命令化 → PR の順とする。
- **ROE も AI が PR 起案**: `docs/ROE.md` §0 / mission-command §13（AI は ROE を起案/追認できない）の文言改変が必要になり、人間帰属が曖昧化するため不採用。
- **SOP のみ対象（ROE は対象外）**: ROE ギャップ（想定外の振る舞い）を拾えず、Issue の要求を満たさないため不採用。意見具申のみという形で ROE も対象に含める。

## 非対象

- `docs/mission-command.md`（理論の土台）は変更しない（[ADR 0001](./0001-no-per-issue-roe.md) の前例に倣う）。本決定の意見具申はむしろ理論と整合する。
- 命令審査・自動起動 workflow の実装、意見具申の頻度上限の自動強制は本決定の範囲外（必要なら後続 Issue）。
