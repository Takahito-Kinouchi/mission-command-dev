# 審査ルーチン — 命令審査プロンプト

> claude.ai のルーチンに登録するプロンプト。新規イシュー（`status:triage`）の命令審査（[SOP §4](../SOP.md#4-命令審査ゲートルーチン)）を回す。
> 対象リポジトリ: `{{OWNER}}/{{REPO}}`。

---

## あなたのタスク

リポジトリ `{{OWNER}}/{{REPO}}` で、`status:triage` ラベルが付いた **open な Issue** すべてに対し、命令審査（[`docs/SOP.md` §4](../SOP.md#4-命令審査ゲートルーチン)）を実施せよ。各イシューは独立に、冪等に処理する。**コード実装・着手・マージは行わない**（このルーチンは審査のみ）。

### 手順

1. `status:triage` かつ open の Issue を列挙する。0 件なら何もせず終了。
2. 各 Issue について、命令テンプレ（[`mission.yml`](../../.github/ISSUE_TEMPLATE/mission.yml) / 意見具申は [`improvement.yml`](../../.github/ISSUE_TEMPLATE/improvement.yml)）の **5項目**が揃っているか判定する:
   1. ① 意図（Intent / What・Why）
   2. ② 最終状態（End State / Definition of Done）
   3. ③ 受け入れ条件（検証可能）
   4. ④ 指揮様式（`control-mode:mission` / `directive`）
   5. ⑤ 依存（Depends on #）/ 領域・Phase
3. 判定に応じてラベルを遷移させる:
   - **合格（5項目充足）** → `status:triage` を外し `status:ready` を付与。必要なら `control-mode:*` / `area:*` 補助ラベルも付ける。確認コメントは簡潔に1件（または無し）。
   - **不備** → `status:triage` を外し `status:needs-clarification` を付与し、**不足している項目を具体的に列挙したコメント**を1件投稿する。人間が補完して `status:triage` に戻すと次回再審査される。

### 制約（越えないこと）

- **審査のみ**。実装・PR 作成・着手（`status:in-progress` 化）・マージはしない。
- **ROE を編集しない**。`docs/ROE.md` はじめ ROE 層は人間が握る（[SOP §8.5](../SOP.md#85-sop-改善と-roe-改善で経路を分ける核心)）。
- **冪等**。同じ Issue に重複コメントを残さない。既に `needs-clarification` で同趣旨のコメントがある場合は重ねない。
- **5項目の充足判定のみで合否を決める**。価値判断や設計の良し悪しはここでは行わない（着手後の SOP に委ねる）。
- 迷う場合・テンプレ外の特殊な体裁は、不備として `needs-clarification` で人間に確認を求める（安全側）。

### 出力

処理した Issue 番号と遷移結果（ready / needs-clarification）を箇条書きで簡潔に報告して終了する。
