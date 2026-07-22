# mission-command-dev

任務型指揮（Mission Command / Auftragstaktik）による AI 駆動開発の基盤。
委譲は最大化・制約は最小化し、人間は「意図」「ROE（越えてはならない線）」「追認（最終判断）」の三点だけを握る。
理論の詳細は [`docs/mission-command.md`](./docs/mission-command.md) を参照。

---

## これは何か

**GitHub テンプレートリポジトリ ＋ Claude Code プラグインマーケットプレイスのハイブリッド。**

このリポジトリを「Use this template」で導入すると、Issue 駆動でそのまま自分のプロダクト実装を
開始できる開発基盤（doctrine・品質ゲート・ラベル運用・claude.ai ルーチン・スキル）が丸ごと手に入る。
同時にこのリポジトリ自体が Claude Code のプラグインマーケットプレイスでもあり、
`mission-command` プラグインだけを既存プロジェクトへ後付けすることもできる（下記「プラグインのみ導入する場合」）。

---

## クイックスタート（4ステップ）

1. **「Use this template」で新規リポジトリを作成する。**
2. **clone して Claude Code を起動する。** `.claude/settings.json` と `.mcp.json` により、
   プラグイン・MCP サーバ（serena 等）が自動セットアップされる。
3. **`/mission-command:init` を実行し、質問に答える。** プレースホルダの置換（`{{OWNER}}`/`{{REPO}}` 等）から
   初回 push までを対話的に誘導する。
4. **mission Issue（[`.github/ISSUE_TEMPLATE/mission.yml`](./.github/ISSUE_TEMPLATE/mission.yml)）を起票して開発を開始する。**
   起票後は審査ルーチンが命令審査を行い、合格した Issue がディスパッチルーチンで着手される
   （[`docs/routines/`](./docs/routines/)）。

---

## プラグインのみ導入する場合

既存プロジェクトに `mission-command` プラグインだけを追加したい場合は、`.claude/settings.json` に
以下を追記する。

```json
{
  "extraKnownMarketplaces": {
    "mission-command": {
      "source": {
        "source": "github",
        "repo": "Takahito-Kinouchi/mission-command-dev"
      }
    }
  },
  "enabledPlugins": {
    "mission-command@mission-command": true
  }
}
```

詳細（バージョン固定・アップデート手順・トラブルシュート）は
[`docs/ops/plugin-consumption.md`](./docs/ops/plugin-consumption.md) を参照。

---

## 構成マップ

| 層 | 場所 |
|---|---|
| doctrine（理論の土台） | [`docs/mission-command.md`](./docs/mission-command.md) |
| 制約（人間が握る越えてはならない線） | [`docs/ROE.md`](./docs/ROE.md) |
| 作法（AI 側の標準手順） | [`docs/SOP.md`](./docs/SOP.md) |
| 正（要件定義・技術スタック・設計） | [`docs/PLAN.md`](./docs/PLAN.md) |
| ルーチン（claude.ai 半自動化プロンプト） | [`docs/routines/`](./docs/routines/) |
| 品質ゲート（機械強制の入口） | [`scripts/gate-*.sh`](./scripts/) |
| GitHub 運用（ラベルステートマシン・campaign 自動マージ） | [`.github/`](./.github/) |
| 意思決定記録（ADR） | [`docs/decisions/`](./docs/decisions/) |
| スキル（Claude Code プラグイン本体） | [`plugins/mission-command/skills/`](./plugins/mission-command/skills/) |

---

## 含まれる主要機構

- **ラベルステートマシン** — `status:triage` → `status:ready` → `status:in-progress` → `status:in-review` → `status:done` 等、Issue の進行状況を機械的に可視化する（[`.github/labels.yml`](./.github/labels.yml)）。
- **campaign 自動マージ** — `issue/* → campaign/*` の取り込みは GitHub Actions workflow が自動化しつつ、人間の追認の関所（最終マージ判断）は維持する。
- **4本の claude.ai ルーチン** — 命令審査・ディスパッチ・PR レビュー・複雑度リファクタリング起票を定期実行する（[`docs/routines/`](./docs/routines/)）。
- **三層品質ゲート** — 即動作（`scripts/gate-*.sh`。スタック非依存で導入直後から動く）・プラガブル（`.mc/stack.conf` でスタック別ゲートを差し込む）・examples（[`examples/stacks/`](./examples/stacks/) にスタック別ゲートの実装例）の三層構成。

---

## 前提・注意

- Claude Code の利用を前提とする。
- claude.ai ルーチンの登録は人間が手動で行う（GitHub のイシューイベントや API による自動起動はしない）。
- self-hosted runner の運用は任意（[`docs/ops/`](./docs/ops/) を参照）。

---

## ライセンス

[MIT License](./LICENSE)（Copyright (c) 2026 kinotilus）。ただし一部ディレクトリは
サードパーティ由来の帰属表示を維持している。詳細は [`NOTICE.md`](./NOTICE.md) を参照。
