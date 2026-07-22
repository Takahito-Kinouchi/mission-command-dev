# 0001 — イシュー単位のローカル ROE は設けない（ROE は repo 全体の単一レイヤー）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）の第1号。以後、設計上の判断はこの `docs/decisions/` に番号付きで残す。
> 関連: [`docs/ROE.md`](../ROE.md) ／ [`docs/SOP.md`](../SOP.md) ／ [`docs/PLAN.md`](../PLAN.md) ／ [`docs/mission-command.md`](../mission-command.md) ／ 命令テンプレ [`.github/ISSUE_TEMPLATE/mission.yml`](../../.github/ISSUE_TEMPLATE/mission.yml)

- **状態**: 採用（Accepted）
- **日付**: 2026-06-21
- **出自**: family-tasks#18「イシュー規模のローカル ROE の必要性検討」

---

## 背景・論点

グローバル ROE（`docs/ROE.md`）とは別に、**イシューごとのローカル ROE が必要か**を検討する。

検討時点の設計は、イシュー単位 ROE を**必須**にしていた:

- 命令テンプレ `.github/ISSUE_TEMPLATE/mission.yml` の ③ROE が `required: true`。
- `docs/SOP.md` §4 命令審査ゲート / `docs/PLAN.md` が、これを「有効な命令の **6項目**」の一つに数える。

## 調査で判明した事実

1. **既存イシューの ③ROE は2種類が混在していた。**
   - (a) グローバル ROE の再掲 — 例: #5「実トークンをコミットしない」、#7「本番デプロイは含めない」。これは `docs/ROE.md` の写しで、書く意味が薄い。
   - (b) そのイシュー固有の制約 — 例: #15「チェックを continue-on-error にしない」、#12「ダミー変更は docs/ 内に限定」、#6「既存ラベルの破壊的削除はしない」。これは再掲ではない。
2. **理論（`docs/mission-command.md`）との整合。** イシューごとに変わるのは ①意図（Commander's Intent）と 可逆性・結合度判定。**②線を引く(ROE) は本来 standing な repo 全体の制約**（[mission-command.md §8 / 付録 B](../mission-command.md#付録-b--roe-と-sop-は層が違う)）。上記 (b) の「固有制約」に見えるものは、実質 **受け入れ条件 / 最終状態** に属する。
3. **PR テンプレが既に repo 全体レイヤー運用を補強。** `.github/pull_request_template.md` の「ROE 抵触の確認」は `docs/ROE.md` §1（グローバル ROE）への準拠チェックであり、per-issue ROE の起票ではない。

## 決定

**イシュー単位のローカル ROE は設けない。**

- ROE は **`docs/ROE.md` のリポジトリ全体・単一レイヤー**に一本化する。命令ごとに ROE を再掲しない（「制約は最小限・明確に」の原則に反する写しの量産を防ぐ）。
- 命令テンプレ `mission.yml` の **③ROE 欄を廃止**し、命令様式を **6 → 5 項目**とする。
- イシュー固有の真の制約は、ROE ではなく **③受け入れ条件（検証可能）／②最終状態** として表現する。これにより固有制約は検証可能な形で残る。

## 影響

- `mission.yml`: ③ROE 削除、以降の項を繰り上げ（受け入れ条件=③、可逆性/結合度=④、依存/領域/Phase/指揮様式=⑤）。`id` 属性は据え置き（将来の命令審査 workflow のパース安定性のため、表示番号のみ変更）。
- 「6項目」表記を全ドキュメントで「5項目」に統一: `docs/SOP.md`・`docs/PLAN.md`・`CLAUDE.md`・`.github/labels.yml`。
- `docs/SOP.md` §4 / `docs/PLAN.md` / `docs/ROE.md` §0 に「ROE はイシュー単位では切らない」旨と固有制約の行き先を明記。
- 未実装の命令審査 workflow（Issue #10）は、本決定後は **5 項目**を判定対象とする。

## 却下した代替案

- **任意の追加欄として残す**（③を `required:false` 化し「追加制約があれば」欄にする）: 欄の存在が再掲を誘発し続け、受け入れ条件との責務重複も残るため不採用。
- **現状維持（必須のまま）**: (a) の再掲を強制し続けるため不採用。

## 非対象

- `docs/mission-command.md`（理論の土台）は変更しない。ROE を「standing な制約」とする本決定はむしろ理論と整合する。
- ブランチ保護・命令審査の運用設計は本決定の範囲外（命令審査の起動方式は [ADR 0003](./0003-manual-invocation-no-auto-trigger.md) を参照）。
