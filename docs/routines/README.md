# claude.ai ルーチン — 設定ガイド

> 任務型指揮の運用を claude.ai の「ルーチン（routine）」機能で半自動化するための設定ガイド。
> 設計の根拠は [ADR 0005](../decisions/0005-claude-routine-auto-dispatch.md)、運用手順は [`docs/SOP.md` §4–§6](../SOP.md#4-命令審査ゲートルーチン)。

このディレクトリには、claude.ai 上で人間が登録する4本のルーチンと、それぞれが Claude に渡すプロンプトを置く。

| ルーチン | プロンプト | 役割 | 入力 → 出力 |
|---|---|---|---|
| 審査ルーチン | [`command-review.md`](./command-review.md) | 新規イシューの命令審査（SOP §4） | `status:triage` → `status:ready` / `status:needs-clarification` |
| ディスパッチルーチン | [`dispatch.md`](./dispatch.md) | 審査済みイシューの定期着手 | `status:ready` → `status:in-progress`（以降 SOP §1） |
| PR レビュールーチン | [`pr-review.md`](./pr-review.md) | `main` 向け open PR の Opus コードレビュー（[ADR 0011](../decisions/0011-pr-review-routine.md)） | `main` 向け open PR → レビューコメント（+ 指摘があれば `needs:human-review`） |
| 複雑度リファクタリングルーチン | [`complexity-refactor.md`](./complexity-refactor.md) | 複雑度ホットスポットの検出→リファクタリング Issue 起票（[ADR 0013](../decisions/0013-complexity-refactor-routine.md)） | 複雑度計測 → `status:triage` Issue（+`type:chore`） |

> **第三の遷移主体（GitHub Actions、Claude を起動しない）**: `status:triage` → `status:ready` の
> 同じ辺は、campaign 配下の子イシューに限り `campaign-automerge` workflow の cascade ステップ
> （[`docs/SOP.md` §11.6](../SOP.md#116-マージ後の次イシュー自動-statusready-遷移cascade)）でも
> 機械的に遷移しうる。これは審査ルーチンの代替ではない——親 epic が人間レビュー済みの推奨順を
> 機械的に反映するだけで、審査ルーチンの対象（`status:triage` の Issue）からは通常どおり
> `command-review.md` が拾う。cascade を経由した Issue は個別の命令審査を経ずに `status:ready`
> になる点は既知のトレードオフとして [`docs/SOP.md` §11.6](../SOP.md#116-マージ後の次イシュー自動-statusready-遷移cascade)
> に明記している。

## なぜルーチンか（GitHub Actions ではなく）

[ADR 0003](../decisions/0003-manual-invocation-no-auto-trigger.md) は、GitHub Actions / API トリガーでの自動起動を **GH Actions の利用時間消費**などを理由に破棄していた。claude.ai のルーチンは GitHub Actions とは別経路で Claude を定期実行するため、その懸念を生じさせない。[ADR 0005](../decisions/0005-claude-routine-auto-dispatch.md) でルーチン経由の自動化を採用した。**GitHub のイシューイベント / API で Claude を起動する配線は引き続き設けない。**

上記の cascade（GitHub Actions）はこの原則に抵触しない: `campaign-automerge` workflow は
**Claude を一切起動しない**——`gh issue edit` でラベルを書き換えるだけの機械的な label sync であり、
ADR 0003/0005 が禁じているのは「GitHub イベントで Claude（AI エージェント）を起動する配線」であって、
Claude を介さないラベル遷移の自動化そのものではない（`issue/* または claude/* → campaign/*` の自動 squash merge も
同じ理由で [ADR 0009](../decisions/0009-campaign-automerge-exception.md) の限定例外として既に認められている）。

## 登録手順

これら4本のプロンプトは、claude.ai の「ルーチン（routine / スケジュール実行）」機能に**人間が手動で登録**する。ルーチンはファイル参照ではなくプロンプト本文の直接貼り付けを受け取る仕組みのため、`docs/routines/*.md` を自動で読み込ませることはできない——都度このディレクトリのファイルをコピー＆ペーストして登録する。

`/mission-command:init` を実行済みであれば、このディレクトリ内の `{{OWNER}}/{{REPO}}` プレースホルダは導入先リポジトリのスラッグに**置換済み**になっている。以降の手順はその前提で進める（未実行の場合は先に `/mission-command:init` を実行するか、`{{OWNER}}/{{REPO}}` を手動で置換してから進める）。

1. claude.ai にログインし、Claude Code（web）で導入先リポジトリ `{{OWNER}}/{{REPO}}` に接続できることを確認する。
2. claude.ai の「ルーチン」から新規ルーチンを4本作成する。各ルーチンのプロンプト欄に、対応するファイルの本文をそのままコピー＆ペーストする（ファイル参照だけでは実行されない点に注意）。
   - **審査ルーチン**: プロンプトに [`command-review.md`](./command-review.md) の本文を貼り付ける。
   - **ディスパッチルーチン**: プロンプトに [`dispatch.md`](./dispatch.md) の本文を貼り付ける。
   - **PR レビュールーチン**: プロンプトに [`pr-review.md`](./pr-review.md) の本文を貼り付ける。
   - **複雑度リファクタリングルーチン**: プロンプトに [`complexity-refactor.md`](./complexity-refactor.md) の本文を貼り付ける。
3. 各ルーチンの接続先リポジトリを `{{OWNER}}/{{REPO}}` にする。
4. 実行間隔（カデンス）を設定する（下記「実行間隔（カデンスの目安）」に、原型プロジェクトでの運用実績に基づく目安を記載）。
5. まずは手動実行で1巡させ、ラベル遷移とコメントが期待どおりかを確認してから定期実行を有効化する。

## 実行間隔（カデンスの目安）

最適値は運用で調整する。初期値の目安:

| ルーチン | 目安 | 理由 |
|---|---|---|
| 審査 | 1〜数時間ごと | 起票から審査までの待ち時間を短くしたいが、起票直後の編集が落ち着く余地も残す |
| ディスパッチ | 数時間ごと | 並列着手が増えすぎないよう、審査より長めの間隔から始める |
| PR レビュー | 数十分〜1時間ごと | PR 作成からレビューまでの待ち時間を短くしたいが、CI 完了直後を狙いすぎない |
| 複雑度 | 日次〜週次 | 計測は重くなく頻繁でなくてよい／起票の洪水を避ける |

> 夜間帯の着手を避けたい等、運用時間帯の制約があれば、ルーチン側のスケジュールで時間帯を絞る。
>
> 例（family-tasks）: 家族向けアプリのため夜間帯の着手を避けたい、という要件があった。

## 不変条件（ルーチンが越えないこと）

ルーチンは「How をいつ起こすか」を自動化するだけで、人間の三点（①意図＝Issue 起票、②制約＝[ROE](../ROE.md)、③結果＝追認マージ）は侵さない。

- **自己マージ禁止（Claude / ルーチン）**: Claude ルーチン・Claude Code はマージ操作を実行しない。
  `issue/* → campaign/*` の PR は GitHub Actions workflow が条件付きで自動マージする（限定例外。[ADR 0009](../decisions/0009-campaign-automerge-exception.md)）。
  `campaign/* → main / release` は人間の一票（deny-list でハーネス強制）。
- **ROE は人間が握る層**: ルーチンは `docs/ROE.md` を編集しない。不可逆・密結合に到達したら統制型へ回帰し `status:awaiting-human` でエスカレーション（[SOP §6](../SOP.md#6-起動エスカレーション)）。
- **冪等・多重起動耐性**: 同一イシューを二重に着手しない。着手の最初に `status:in-progress` を付与して可視化する（[SOP §1](../SOP.md#1-標準手順着手--pr-まで)）。

## スマホ / ブラウザからの確認方法

claude.ai のルーチン実行結果と GitHub Issue の状態をスマホ・ブラウザから確認する手順。

### routine run の確認

1. **claude.ai（スマホアプリ / ブラウザ）** → ルーチン履歴（Routines タブ）を開く。
2. 各 run の実行結果・コメント出力を確認する。エラーで終了した場合はエラーメッセージを読む。
3. Claude の usage limit に当たった場合、run は途中で終了する（正常終了に見えることもある）。
   → GitHub Issue で `status:in-progress` が残っていないかを確認する（次項）。

### GitHub Issue の確認

1. **GitHub モバイルアプリ** または **ブラウザ** で `github.com/{{OWNER}}/{{REPO}}/issues` を開く。
2. `label:status:in-progress` フィルタで in-progress の Issue を一覧する。
3. 各 Issue のコメントに [SOP §1.3](../SOP.md#13-着手時コメントと中断記録) の着手コメントがあれば、そこから session URL / branch / PR を追える。
4. **stale 疑い**（以下のいずれか: 24 時間以上更新なし・PR が存在しない・token / usage limit 到達疑い）を発見した場合:
   - Issue に stale 疑いを記録し `status:awaiting-human` または `status:blocked` へ遷移させる。
   - 再開・破棄・別エージェント引き継ぎを判断する。

### PR の確認

1. `github.com/{{OWNER}}/{{REPO}}/pulls` から `is:open` の PR 一覧を確認する。
2. CI 状況（赤 / 緑）・`automerge:campaign` ラベル・blocking ラベルの有無を確認する。
3. `needs:human-review` ラベルが付いている PR は人間レビューが必要。
