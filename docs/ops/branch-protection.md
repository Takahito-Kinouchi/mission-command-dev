# ブランチ保護ポリシー（GitHub 無料プランでの擬似強制）

*原型プロジェクト family-tasks で作成された運用手順書。GitHub Free + private の制約下を前提に
書かれているため、有料プラン・public リポジトリではネイティブのブランチ保護 / Ruleset の併用も検討すること。*

> **位置づけ**: MC-6（原型: family-tasks#8）の
> 機械強制 ROE + 追認の関所を、**GitHub Free + private** という制約下で実現する手順書。
> 関連: [`docs/ROE.md`](../ROE.md)（§5 機械強制対応表）／[`docs/SOP.md`](../SOP.md)（§5 追認の関所）／
> 決定記録 [`docs/decisions/0002-branch-protection-on-github-free.md`](../decisions/0002-branch-protection-on-github-free.md)。

---

## 0. なぜネイティブのブランチ保護を使わないか

本リポジトリは **private** かつ **GitHub Free**。GitHub のブランチ保護ルールも Repository
Rulesets も **private では GitHub Pro 以上が必要**で、無料プランでは使えない。さらに単独
オーナーのため CODEOWNERS の自動レビュー要求も成立しない。**有料化・public 化はしない方針**
（ADR 0002）のため、ネイティブ保護は採らず、以下の擬似強制スキームに一本化する。

## 1. ポリシー対応表

| 担保したいこと | 実現手段 | 強制の質 | 実体 |
|---|---|---|---|
| `main` 直 push / force-push 禁止 | ローカル `pre-push` フック | 予防（手元のみ） | [`scripts/guard-no-push-main.sh`](../../scripts/guard-no-push-main.sh) |
| AI 自己マージ禁止・自己承認禁止 | Claude deny-list | **ハード強制** | [`.claude/settings.json`](../../.claude/settings.json) `permissions.deny` |
| CI 必須（赤はマージしない） | CI は可視・required 化不可 → 人間の手動マージ規律 | 規律 | [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) |
| 人間レビュー必須 / 取り込みの最終判断 | 人間が手動で承認・マージ | 規律 + deny-list | SOP §5 |
| 保護 paths の人間追認（`migrations/`・`wrangler.toml`・`.github/`・`docs/ROE.md`） | PR テンプレの ROE チェック + SOP 規律 | 検知 | [`.github/pull_request_template.md`](../../.github/pull_request_template.md) |

> **限界**: ローカルフックは導入した手元のみ有効でリモート側は強制しない。required status check も
> branch protection 不在では必須化できない。よって直 push・CI 赤マージの防止は予防ではなく
> **検知/規律**ベースになる。無料プランで唯一ハード化できるのは **AI 自己マージ禁止**（deny-list）。

## 2. セットアップ（手元で一度だけ）

```sh
bash scripts/bootstrap-gitleaks.sh          # gitleaks 導入（既存）
bash scripts/bootstrap-dev-hooks.sh         # pre-commit / commit-msg / pre-push を配線
```

`bootstrap-dev-hooks.sh` は `pnpm install` の `prepare` と Claude の SessionStart からも呼ばれる。
配線後、`main` への push は `scripts/guard-no-push-main.sh` が非ゼロ終了でブロックする。
作業は必ず作業ブランチを切って PR 経由で `main` に取り込む。

## 3. AI 自己マージ禁止（追認の関所）

`.claude/settings.json` の `permissions.deny` で、AI（Claude Code）が PR をマージ・自己承認できない
ように**ハーネス層で遮断**する。対象:

- `mcp__github__merge_pull_request` / `mcp__github__enable_pr_auto_merge`（GitHub MCP のマージ）
- `Bash(gh pr merge:*)` / `Bash(gh pr review:*)`（CLI 経由のマージ・レビュー承認）

→ 品質ゲートが緑でも、取り込みの最終判断とマージ操作は**人間**が行う（[`docs/SOP.md` §5](../SOP.md#5-ラベルのステートマシン誰が遷移させるか)）。

## 4. 運用ルール（規律で埋める部分）

- `main` には直接コミット・push しない。必ず PR を作る（PR 本文に `Closes #<番号>`）。
- CI（ci / test / e2e / docs）が**緑であることを人間が確認**してからマージ。赤い PR はマージしない。
  （これらが MC-6 のブランチ保護で required 指定する固定チェック名。`.github/workflows/ci.yml` のヘッダと一致させる。）
  - **変更種別での条件実行（SOP §2.2 / ci.yml の `changes` ジョブ）**: docs-only PR では `test` / `e2e` が、
    code-only PR では `docs` が**正当に "skipped" になる**。`ci` ジョブは常時実行（secret-scan / hook-guards を内包するため）で、
    code-only PR では内部の docs 系ステップを、docs-only PR では code 系ステップ（lint/typecheck 等）をスキップする。
    native 強制は無く人間の手動マージ規律のため、当該変更種別に**該当しないチェックの skip は緑同等として許容**する（赤＝失敗のみマージ不可）。
- 保護 paths を変更する PR は、PR テンプレの「ROE 抵触の確認」を必ず点検する。
- マージは **squash merge に固定**（`main` を線形・常時デプロイ可能に保つ）。

## 5. campaign ブランチの自動マージ（GitHub Actions 運用）

`campaign/*` 宛 PR の条件付き自動マージは `.github/workflows/campaign-automerge.yml` が担う。
これは **branch protection の代替強制ではなく**、GitHub Actions による運用自動化である。

| 担保したいこと | 実現手段 | 強制の質 |
|---|---|---|
| issue → campaign の自動マージ | `campaign-automerge` workflow | 運用自動化（Actions 経由のみ） |
| `main` / `release` への自動マージ禁止 | workflow 内の base ref ガード | 検知（ハード強制ではない） |
| campaign への直接 push 禁止 | 運用ルール（SOP §11.3） | 規律（GitHub Free では強制不可） |
| campaign → main は人間判断 | AI 自己マージ deny-list（§3）+ 運用ルール | ハード強制 + 規律 |

campaign → main の **PR 作成のみ**はキャンペーン完了時に `campaign-automerge` workflow が自動生成する
（[ADR 0012](../decisions/0012-campaign-to-main-pr-autocreate.md)）。作成主体（workflow）とマージ主体
（人間の一票）は別であり、上表の「campaign → main は人間判断」は PR の**マージ**にのみ適用される
（[ADR 0009](../decisions/0009-campaign-automerge-exception.md) / [ADR 0012](../decisions/0012-campaign-to-main-pr-autocreate.md)）。

自動マージの詳細条件・設計判断は [ADR 0008](../decisions/0008-campaign-automerge-workflow.md) と
[SOP §11](../SOP.md#11-campaign-ブランチ運用ai-エージェント向け) を参照。
