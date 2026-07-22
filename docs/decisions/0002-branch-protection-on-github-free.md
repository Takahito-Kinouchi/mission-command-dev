# 0002 — GitHub 無料プランでの機械強制 ROE（ネイティブのブランチ保護は採らない）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）の第2号。
> 関連: [`docs/ROE.md`](../ROE.md) ／ [`docs/SOP.md`](../SOP.md) ／ [`docs/PLAN.md`](../PLAN.md) ／ [`docs/branch-protection.md`](../ops/branch-protection.md) ／ [mission-command.md §13](../mission-command.md#13-保証--人間帰属を担保するのは二つの装置)

- **状態**: 採用（Accepted）
- **日付**: 2026-06-21
- **出自**: family-tasks#8「[MC-6] 機械強制 ROE + 追認の関所（ブランチ保護 / CODEOWNERS / 保護paths / 自己マージ禁止）」

---

## 背景・論点

Issue #8（MC-6）は、任務型指揮の二つの担保装置を**機械化**することを意図していた:

- **装置①（制約の機械的強制）** = `main` 直 push 禁止・CI 必須・人間レビュー必須・保護 paths。
- **装置②（追認の関所）** = AI 自己マージ禁止 = 人間 1 票必須。

当初の最終状態は、これらを **GitHub のネイティブなブランチ保護 + CODEOWNERS** で実現し、
設定は人間が管理画面/API で行う前提だった。

## 調査で判明した事実

本リポジトリは **private** かつ **GitHub Free**。GitHub の公式仕様では、

- **ブランチ保護ルール（classic）**: public は無料、**private は GitHub Pro 以上**が必要。
- **Repository Rulesets**: 同様に public は無料、**private は Pro 以上**が必要。

→ 無料プラン + private では **ネイティブのブランチ保護も Ruleset も使えない**
（出典: GitHub Docs "About protected branches" / "About rulesets"）。
さらに本リポジトリは**単独オーナー**のため、CODEOWNERS の自動レビュー要求も成立しない
（自分自身にレビューを要求できない）。

## 決定

**有料プラン昇格・public 化は今後行わない**ことを前提に、ネイティブのブランチ保護は採用せず、
無料プランで実装可能な**擬似強制スキーム**に一本化する。

| MC-6 の担保 | 無料プランでの実現手段 | 強制の質 |
|---|---|---|
| `main` 直 push 禁止 / force-push 禁止 | **ローカル `pre-push` フック**（`scripts/guard-no-push-main.sh`） | 予防（手元のみ） |
| AI 自己マージ禁止・自己承認禁止 | **Claude deny-list**（`.claude/settings.json` の `permissions.deny`） | **ハード強制** |
| CI 必須（赤はマージ不可） | CI は可視。required 化は不可 → **人間の手動マージ規律**で代替 | 規律 |
| 人間レビュー必須 | 人間が手動で承認・マージ（AI は merge ツール不可） | 規律 + deny-list |
| 保護 paths（`migrations/`・`wrangler.toml`・`.github/`・`docs/ROE.md`）の人間追認 | **PR テンプレの ROE チェック + SOP 規律** | 検知 |

- 唯一**ハード強制**できるのは **AI 自己マージ禁止**（ハーネス層の deny-list）。これは MC-6 の
  核心である装置②（追認の関所）に直結する。
- 詳細な手順とポリシーは [`docs/branch-protection.md`](../ops/branch-protection.md) に集約する。

## 影響

- 追加: `scripts/guard-no-push-main.sh`、`docs/branch-protection.md`、本 ADR。
- 変更: `.pre-commit-config.yaml`（`pre-push` フック配線）、`.claude/settings.json`（deny-list）、
  `docs/ROE.md` §1/§5（機械強制対応表を無料プラン実態に更新）、`docs/SOP.md` §5（追認の関所の
  注記更新）、`docs/PLAN.md`（無料プラン代替の注記）。
- **CODEOWNERS は作らない**: 単独オーナー + 保護なしでは恒久的に inert（dead weight）。

## 却下した代替案

- **GitHub Pro へ昇格（月$4）**: ネイティブ保護が即使えるが、課金しない方針のため不採用。
- **リポジトリを public 化**: 保護が無料になるが、家族向けアプリのコード公開を避けるため不採用。
  （後日、Actions 分数枯渇の文脈で public 化を再検討したが、不可逆なコード公開を避け **private 維持 +
  セルフホストランナー**を採った。[ADR 0006](./0006-self-hosted-runner-vs-public.md)）
- **将来昇格に備えて CODEOWNERS / ネイティブ設定値を残す**: 昇格予定が無く、有効化されない
  互換物は「制約は最小限」の原則に反するため不採用。

## 非対象・限界

- ローカルフックは**導入した手元のみ**有効でリモート側は強制しない。required status check も
  branch protection 不在では「必須」化できない。よって `main` 直 push・CI 赤マージの防止は
  **予防ではなく検知/規律**ベースである点を明示的に受容する。
- 本決定は無料プラン継続を前提とする。前提が変われば（Pro 化等）本 ADR を改訂する。
