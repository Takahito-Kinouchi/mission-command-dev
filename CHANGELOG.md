# Changelog

このファイルは `mission-command` フレームワーク（`plugins/mission-command/`）の変更履歴を記録する。
形式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に、バージョニングは
[Semantic Versioning](https://semver.org/lang/ja/) に準拠する。

## バージョニング方針（SemVer）

`plugins/mission-command/.claude-plugin/plugin.json` の `version` を正とする
（`.claude-plugin/marketplace.json` の `version` および `plugins[0].version` も同値に保つ。
`scripts/test-version-consistency.sh` で機械検証する）。

- **major**: 破壊的変更（スキル手順の非互換変更・ゲート挙動変更・ラベル体系変更）
- **minor**: 機構・スキル追加
- **patch**: 修正

## [Unreleased]

（次リリースまでの変更をここに追記する）

## [0.1.0] - 2026-07-22

初期リリース。任務型指揮（Mission Command）フレームワーク一式を収録。

### Added

- スキル 6 本（`mission-command` / `roe` / `sop` / `subagent-driven-development` /
  `mc-init` / `code-simplifier`）
- 三層品質ゲート（lint / typecheck / test / e2e 等の stack-pluggable ディスパッチャ ＋
  secret-scan・hook-guards 等の stack-agnostic ゲート ＋ レビューエージェント）
- ラベルステートマシンによる Issue/PR のステート管理（`status:*` ラベルの遷移規約）
- `campaign/*` ブランチへの自動マージ機構（`campaign-automerge` workflow）
- claude.ai ルーチン 4 本（命令審査 / ディスパッチ / PR レビュー / 複雑度リファクタリング起票）
- `mc-init` skill によるテンプレート導入直後のオンボーディング手順
