# NOTICE

このリポジトリ全体は [`LICENSE`](./LICENSE)（MIT License）の下で配布される。

ただし、以下の1ディレクトリのみ例外として **Apache License 2.0 の帰属表示を維持**している。

## 例外: `plugins/mission-command/skills/code-simplifier/`

このスキルは [getsentry/skills](https://github.com/getsentry/skills)（Apache License 2.0）の
`skills/code-simplifier/SKILL.md` をベンダリング（同梱・再配布）したものであり、
その上流は Anthropic の `code-simplifier` agent
（<https://github.com/anthropics/claude-plugins-official/blob/main/plugins/code-simplifier/agents/code-simplifier.md>）である。

帰属の連鎖（詳細は同ディレクトリの
[`ATTRIBUTION.md`](./plugins/mission-command/skills/code-simplifier/ATTRIBUTION.md) を正とする）:

1. **上流**: Anthropic `code-simplifier` agent
2. **中間**: getsentry/skills が上記を基に `skills/code-simplifier/SKILL.md` として公開（ライセンス: Apache-2.0）
3. **本リポジトリ**: getsentry/skills から `SKILL.md` を無改変でベンダリングし、
   `ATTRIBUTION.md` を同ディレクトリに追加して帰属を明記

Apache License 2.0 の条文そのものは本リポジトリには同梱していない。原文は上流の
[getsentry/skills](https://github.com/getsentry/skills) リポジトリ（`LICENSE` ファイル）を参照すること。

## まとめ

- **リポジトリ全体**: MIT License（[`LICENSE`](./LICENSE)）
- **`plugins/mission-command/skills/code-simplifier/` のみ**: Apache-2.0 由来の帰属表示を維持
  （ベンダリング元の `SKILL.md` は無改変。更新する場合は getsentry/skills から再コピーすること）

この2つは矛盾しない — MIT はこのリポジトリ自体の著作物に適用され、ベンダリングされた
サードパーティ由来のコンテンツはその配布元のライセンス条件（帰属表示の保持）に従う。
