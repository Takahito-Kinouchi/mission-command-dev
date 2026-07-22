# 0008 — campaign/* 宛 PR の条件付き自動マージ workflow（GitHub Actions）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）第8号。
> 関連: [`docs/branch-protection.md`](../ops/branch-protection.md) / [`docs/SOP.md`](../SOP.md) /
> [ADR 0002](./0002-branch-protection-on-github-free.md) /
> family-tasks#256

- **状態**: 採用（Accepted）
- **日付**: 2026-07-05
- **出自**: family-tasks#256

---

## 背景

AI エージェント（Claude / Codex）が依存関係のある Issue を campaign ブランチ上で連続処理する。
各 Issue ブランチから `campaign/*` への PR を毎回人間が手動マージすると作業が止まりやすい。
そこで、**issue branch → campaign branch** に限定した条件付き自動マージを導入する。

GitHub Free private repo ではネイティブブランチ保護が使えないため（[ADR 0002](./0002-branch-protection-on-github-free.md)）、
自動化は GitHub Actions ベースで実装する。

---

## 決定事項

### 自動マージ対象

- **対象**: `campaign/*` 宛 PR のみ。
- **非対象**: `main` / `release` / `release/*`。

workflow の `if:` 条件と bash 内の二重チェックの両方でガードする。

### opt-in ラベル

`automerge:campaign` ラベルが付いた PR のみを対象とする。
ラベルのない PR は無条件にスキップし、ログにその旨を出力する。

### 自動マージ停止条件（blocking labels）

以下のラベルが1つでも付いていれば自動マージしない:

| ラベル | 意味 |
|---|---|
| `status:blocked` | 依存未完 or 停止条件 |
| `needs:human-review` | 人間レビュー必須 |
| `risk:db-migration` | DB マイグレーション含む |
| `risk:release` | リリース影響あり |

### CI 確認方法

`GET /repos/{owner}/{repo}/commits/{sha}/check-runs` API で check run 一覧を取得し、
`status == "completed"` かつ `conclusion` が `failure` / `timed_out` / `cancelled` / `action_required`
のいずれかなら失敗とみなしてスキップする。pending（`status != "completed"`）でもスキップする。

`skipped` / `neutral` / `success` は通過とみなす（CI の変更種別条件実行に対応）。

### レビュー確認方法（廃止: Codex → SOP レビューに移行）

~~Codex App（`chatgpt-codex-connector[bot]`）による PR body +1 リアクションで判定していた。~~

**2026-07-05 変更**: Codex 利用を廃止。レビューは SOP §1-8（code-review + security-review）で
プッシュ前にローカル完了する運用であり、ワークフローでの再チェックは不要。
自動マージ条件から Codex 承認を削除し、CI 緑 + ラベル条件のみで判定する。

### automerge 完了時の issue クローズ（2026-07-06 追加。Issue #280）

`campaign-automerge.yml` の base は `campaign/*` であり、GitHub 標準の
`Closes #NN` キーワードは `main` 宛マージでしか発火しない。そのため PR #278・#276 が
`campaign/217-meals-shopping-cleanup` へ automerge された後も対応 issue（#220・#219）が
open のまま残り、#220 は `status:in-progress` も外れず「稼働中」に誤認される事故が起きた
（詳細は family-tasks#280）。

対応として、`gh pr merge` 成功直後（マージという不可逆操作より後 = point of no return を越えた地点）に
以下を行う:

1. `gh pr view "$PR_NUMBER" --repo "$REPO" --json closingIssuesReferences --jq '.closingIssuesReferences[].number'`
   で、マージ済み PR がクローズ参照する issue 番号を取得する。これは GitHub 自身が
   `Closes`/`Fixes`/`Resolves`（大小無視）とその後続の issue 番号を解決したネイティブなフィールドであり、
   カンマ区切りの複数列挙（`Closes #123, #124`）や複数行にまたがる列挙もすべて正しく解決する。
   マージ直後に呼び直して取得する（earlier で取得した `$PR_JSON`/`$PR_BODY` は
   mergeability-polling ループ中に PR 本文が編集され得るため再利用しない）。
2. マッチした各 issue に対し、PR 番号・automerge 先の campaign branch 名（実際の `BASE_REF`）・
   `campaign → main` は人間の追認待ちである旨（ADR 0009 の限定例外運用を参照）を記載したコメントを、
   `gh issue close --reason completed --comment "<本文>"` の1コールでクローズ・コメント投稿する
   （`gh issue comment` と `gh issue close` を分けず、API 呼び出しを半減させる）。
3. 新しい `status:*` ラベルは新設しない。`status:done`（docs/SOP.md §5 が「human merges to main」に
   予約）と意味が重複するため、直接クローズする方式を選ぶ。issue のクローズは（コードのマージと異なり）
   人間がいつでも re-open できる可逆な操作であるため、ADR 0009（自己マージ禁止の限定例外）と同格の
   ADR 改定は要さないと判断した。
4. マージ自体は fail-open（条件未達は `exit 0` のまま。0008 本文の「fail-closed の実現」節を参照）だが、
   クローズ処理は **fail-open ではない**——issue クローズに失敗した場合（権限不足等）はこのステップを
   非ゼロ終了させ Actions ログで可視化する。ただし、この失敗はすでに成功した `gh pr merge` を
   ロールバックしたりブロックしたりしない（クローズ処理はマージ成功より後ろに逐次配置されており、
   マージという既遂事実には影響しない）。**複数 issue を1 PR がクローズ参照する場合**、各 issue の
   クローズは `while IFS= read -r; do ... done <<< "$CLOSING_ISSUES"` のループ内で独立に試行し
   （1件の失敗で残りの issue の処理を止めない）、いずれかが失敗すれば最終的にステップを非ゼロ終了させて
   可視化する。
5. このクローズ処理は `gh pr merge` が実際に成功した経路でのみ実行され、条件未達の `SKIP` 系
   `exit 0` パスでは実行されない。

**検討した代替案（不採用）**: PR 本文を正規表現で自前パースするスクリプト
（`Closes`/`Fixes`/`Resolves` + `#NN` を grep で抽出）を最初に実装したが、
GitHub 自身のカンマ区切り列挙（`Closes #123, #124` のうち `#124` を見落とす）や
複数行にまたがる列挙（grep が行単位で動作するため検出できない）を正しく処理できない
ことが判明し、廃棄した。これは Issue #280 がまさに解決しようとしているバグの種類
（issue が閉じ忘れられる）を自前実装の中に再導入してしまうため、native な
`closingIssuesReferences` フィールド（`gh pr view --json` の対応フィールドとして、
現行の runner にインストールされている `gh` バージョンで利用可能。GitHub 自身の
キーワード解決ロジックを使うため上記の見落としがない）を使う方式に切り替えた。
これにより、専用の checkout ステップ（`scripts/` から解析スクリプトを取得するためだけに
追加していたもの）も不要になった——`permissions:` の `issues: write` のみで完結する。

**2026-07-11 更新（共有ステップへの切り出し + 手動マージ経路）**: 上記のクローズ処理は当初
`Check conditions and merge` ステップ内（`gh pr merge` 成功直後）にインラインで置いていたが、
campaign ブランチへの**手動マージ**でも同じ後処理を動かす必要が生じ（[ADR 0010](./0010-campaign-automerge-cascade-ready.md)
の 2026-07-11 追記）、二重実装を避けるため独立した共有ステップ `Close referenced child issues` に
移設した。振る舞い（native `closingIssuesReferences` の利用・同一リポジトリへのフィルタ・
issue ごとの独立試行・fail-loud）は不変で、automerge / 手動マージの両経路から
`Classify merge` ステップの `eligible` 出力で起動する。マージ成功後にのみ動き、
失敗はジョブを fail させるがマージ自体はロールバックしない、という point-of-no-return の
性質も維持される。

### pull_request_target を使わない理由

`pull_request_target` は write 権限を持ちながら PR ブランチのコードを checkout できるため、
サードパーティ PR で任意コード実行の危険がある。
本リポジトリは private + 単独オーナーで外部 PR は実質ないが、セキュリティ原則として採らない。

代わりに:

- `pull_request` / `pull_request_review`: 同一リポジトリ PR では書き込み権限付きで安全に実行できる。
- `workflow_run`: デフォルトブランチのコードで動作するため PR ブランチのコードは実行されない。

### Workflow トリガー

| イベント | タイプ | 目的 |
|---|---|---|
| `pull_request` | `labeled`, `unlabeled`, `ready_for_review`, `synchronize`, `opened`, `reopened` | ラベル変更・undraft・push 時に再チェック |
| `workflow_run` (`ci`) | `completed` | CI 完了時に再チェック |

### マージ方法

squash merge に固定。campaign ブランチの履歴を issue ブランチのコミット列で汚染しない。

### fail-closed の実現

条件を満たさない場合はマージせずに `exit 0` で終了し、理由を Actions log に出力する。
マージ操作（`gh pr merge`）が失敗した場合は `set -euo pipefail` によりジョブが fail して可視化される。

native 強制のない環境では、条件未達でジョブを fail させても PR マージの強制力にはならず、
むしろノイズになるため、条件未達は exit 0 + log で対処する。

### 強制の限界

GitHub Free private repo では `campaign/*` への直接 push / 手動 merge を GitHub 側で強制禁止することはできない。
運用ルールとして:

- AI エージェント（Claude）は `campaign/*` に直接 push しない。
- 人間も campaign branch への直接 merge は行わず、この workflow 経由に限定する。

この運用ルールは `docs/SOP.md` §11 と `docs/branch-protection.md` §5 に明記する。

---

## 却下した代替案

- **GitHub native auto-merge（`gh pr merge --auto`）**: branch protection 必須で GitHub Free private では使えない。
- **pull_request_target 使用**: write 権限 + 任意コード実行リスクのため不採用。
- **Codex App による PR body +1 リアクション判定**（廃止）: Codex 利用廃止に伴い削除。レビューは SOP §1-8 でプッシュ前に完了する運用に統一。
- **Dependabot PR を対象に含める**: 別運用とし、campaign automerge の対象に含めない。
