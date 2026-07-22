# `mission-command` プラグインの導入方法

> このリポジトリは **GitHub テンプレートリポジトリ ＋ Claude Code プラグインマーケットプレイス**の
> ハイブリッド。導入経路は「テンプレートごと使う」か「既存プロジェクトにプラグインだけ後付けする」かの
> 2通りがある。関連: [`README.md`](../../README.md) の「プラグインのみ導入する場合」。

---

## (a) テンプレート利用者はそのまま

「Use this template」でこのリポジトリを複製した場合、`.claude/settings.json` に
`extraKnownMarketplaces`（本リポジトリ自身を指す `mission-command` マーケットプレイス）と
`enabledPlugins`（`mission-command@mission-command`）が**同梱済み**。追加設定は不要で、
Claude Code を起動すればそのまま `mission-command` プラグインのスキル群（`mission-command` /
`roe` / `sop` / `subagent-driven-development` / `mc-init` / `code-simplifier`）が使える。

---

## (b) 既存プロジェクトにプラグインだけ導入する場合

テンプレート化はせず、既存プロジェクトの `.claude/settings.json` に以下を追記する。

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

- `extraKnownMarketplaces` のキー（`mission-command`）と `enabledPlugins` の `@` 以降は
  一致させること（このリポジトリの [`.claude-plugin/marketplace.json`](../../.claude-plugin/marketplace.json)
  の `name` フィールドが `mission-command`）。
- 他のマーケットプレイス（`superpowers-marketplace` / `claude-code-plugins` 等）と同様に、
  既存の `extraKnownMarketplaces` / `enabledPlugins` オブジェクトへのマージで追記する
  （上書きしない）。
- Claude Code 起動時にマーケットプレイスが自動同期され、プラグイン本体（
  `plugins/mission-command/`）がキャッシュされる。

---

## (c) 公開前の注意

GitHub へ push する前でも、`source` を `github` の代わりにローカルパス指定に差し替えれば手元のクローンを直接参照できる。

---

## (d) バージョンと更新

プラグインは marketplace 参照で本家 main に追従する(更新が自動で流れる)。リリースは
GitHub Releases / [`CHANGELOG.md`](../../CHANGELOG.md) で告知される。

特定バージョンに固定したい場合は、以下のいずれかを取る。

- リポジトリを fork して任意タグの状態を維持する。
- ローカル clone を任意タグへ checkout し、`source` をそのローカルパスへ向ける(上記 (c) 参照)。
