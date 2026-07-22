# 0009 — campaign automerge における自己マージ禁止の限定例外

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）第9号。
> 関連: [ADR 0002](./0002-branch-protection-on-github-free.md) /
> [ADR 0005](./0005-claude-routine-auto-dispatch.md) /
> [ADR 0008](./0008-campaign-automerge-workflow.md) /
> family-tasks#256

- **状態**: 採用（Accepted）
- **日付**: 2026-07-05
- **出自**: family-tasks#256 追補コメント

---

## 背景

[ADR 0002](./0002-branch-protection-on-github-free.md) / [ADR 0005](./0005-claude-routine-auto-dispatch.md) では
「AI 自己マージ禁止・最終マージは人間の一票」を原則として定めている。

`campaign/*` ブランチ運用（[ADR 0008](./0008-campaign-automerge-workflow.md)）では、
`issue/* → campaign/*` の PR を GitHub Actions workflow が条件付きで自動マージする。
この動作は**原則の限定例外**として明文化する。

## 例外の定義

**例外**: `issue/* または claude/* → campaign/*` の PR に限り、GitHub Actions workflow
（`campaign-automerge.yml`）が CI green + ラベル条件通過後に squash merge を実行する。
`claude/*` は Claude Code web harness が継続セッション用に自動生成するブランチ名
（例: `claude/issue-261-continuation-7ngizk`）を含めるための拡張であり、
`claude/campaign*`（`claude/campaign-217-foo` や `claude/campaign/217-foo` のような、
campaign ブランチ自身に対する claude/* 命名）は明示的に**除外**する——
campaign ブランチは issue ブランチではなく、campaign 同士のマージを許してはならないため。

**主体の区別**:

| 主体 | merge 実行 | 対象 |
|---|---|---|
| Claude routine / Claude Code | **しない** | — |
| GitHub Actions workflow | **する（条件付き）** | `issue/*` または `claude/*` → `campaign/*` のみ |
| 人間 | **する（明示判断）** | `campaign/*` → `main` / `release` |

## 原則との整合

- Claude 自身（routine / Claude Code）は merge 操作を実行しない。これは変わらない。
- `campaign/* → main / release` は人間の一票。これも変わらない（本 ADR の拡張後も不変）。
- 変わるのは「`issue/*` または `claude/* → campaign/*` の merge は GitHub Actions が担う」という点のみ。
- deny-list による AI 自己マージ禁止（[ADR 0002](./0002-branch-protection-on-github-free.md) §3）は
  Claude の操作に対する強制であり、GitHub Actions workflow の動作には適用されない。

## 適用範囲

この例外は `campaign/*` 運用にのみ適用される。通常の Issue（`main` 宛 PR）では自動マージしない。

## 更新履歴

- 2026-07-11: family-tasks#296 により、
  対象の head ブランチを `issue/*` のみから `issue/* または claude/*`（`claude/campaign*` を除く）へ拡張。
  Claude Code web harness の継続セッションが `claude/issue-<N>-...` のようなブランチ名で
  PR を作成するケースに対応するための拡張であり、原則・除外条件・人間の一票（`campaign → main`）は
  変更していない。
