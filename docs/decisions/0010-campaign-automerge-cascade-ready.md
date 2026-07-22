# 0010 — campaign automerge マージ後の次イシュー自動 status:ready 遷移（cascade）

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）第10号。
> 関連: [`docs/SOP.md` §11.6](../SOP.md#116-マージ後の次イシュー自動-statusready-遷移cascade) /
> [ADR 0008](./0008-campaign-automerge-workflow.md) /
> [ADR 0009](./0009-campaign-automerge-exception.md) /
> family-tasks#277

- **状態**: 採用（Accepted）
- **日付**: 2026-07-06
- **出自**: family-tasks#277（SOP §8 自己改善の意見具申経由）

---

## 背景

[ADR 0008](./0008-campaign-automerge-workflow.md) / [ADR 0009](./0009-campaign-automerge-exception.md) により、
`issue/* → campaign/*` の PR は CI green + ラベル条件を満たせば GitHub Actions workflow が自動マージする。

しかし従来、マージ後にキャンペーン内の**次イシュー**を `status:ready` へ遷移させるのは人間の手作業だった。
ディスパッチルーチン（[ADR 0005](./0005-claude-routine-auto-dispatch.md)）は `status:ready` のイシューしか拾わないため、
この手作業がボトルネックになり、キャンペーンの推奨順に沿った完全自動連鎖着手ができていなかった。

本 ADR は、マージ成功後に次イシューを自動で `status:ready` にする cascade ステップを
`campaign-automerge.yml` に追加する決定を記録する。

---

## 決定事項

### cascade の実行位置

既存の `Check conditions and merge` ステップに `id: merge` を付与し、マージ成功時のみ
`echo "merged=true" >> "$GITHUB_OUTPUT"` を出力する。後続の `Cascade next issue to status:ready`
ステップは `if: steps.merge.outputs.merged == 'true'` を条件とし、**マージが実際に起きた場合のみ**動く。

`main` / `release` 宛 PR は `Check conditions and merge` の時点でガードにより `exit 0`（マージ未実行）
するため、`merged` 出力はセットされず、cascade ステップも自動的にスキップされる
（[ADR 0008](./0008-campaign-automerge-workflow.md) の「非対象」条件をそのまま継承する）。

### 手動マージ経路への拡張（2026-07-11 追加。campaign ブランチへの手動マージでも cascade する）

> 出自: 本ブランチ（campaign ブランチに手動マージした場合も後続イシューが `status:ready` に遷移する仕組みの要望）。

採用当初、cascade は workflow 自身の automerge（`Check conditions and merge` ステップによる
`gh pr merge`）が実際にマージした場合のみ発火していた。`campaign/*` への直接マージは運用ルール上
禁止（[ADR 0008](./0008-campaign-automerge-workflow.md) の「強制の限界」/ [`docs/SOP.md` §11.3](../SOP.md#113-campaign-branch-への直接操作禁止)）だが、
GitHub Free private では機械強制できないため、人間が `issue/* → campaign/*` の PR を手動マージする
ケースは実際に起こりうる。その場合、従来は `merged` 出力がセットされず cascade も
子イシューのクローズ（[ADR 0008](./0008-campaign-automerge-workflow.md) の Issue #280 対応）も
一切動かず、後続イシューが `status:triage` のまま滞留していた。

本改定で、`pull_request` トリガーに `closed` タイプを追加し、**手動マージ経路でも
automerge と同じ後処理（子イシューのクローズ + 次イシューの `status:ready` cascade）が動く**
ようにした。設計上の要点:

- **二重発火しない。** workflow 自身の `GITHUB_TOKEN` による `gh pr merge` は
  さらなる `pull_request` イベントを発火しない（GitHub Actions の再帰防止仕様）。
  よって automerge 経路は従来どおりインラインで後処理を回し、`closed` トリガー経由では
  再発火しない。`closed` イベントが実際に届くのは、人間が手動マージした場合に限られる。
- **経路の合流点として `Classify merge` ステップを新設。** automerge 経路
  （`steps.merge.outputs.merged == 'true'`）と手動マージ経路（`pull_request` `closed` かつ
  `merged == true` かつ base が `campaign/*`）の両方で共通の `eligible` / `head_ref` / `base_ref`
  出力を確定する。automerge 経路では merge ステップがすでに全ゲート（Condition 1b 含む）を
  通過済みのため head/base を無条件に信頼する。手動マージ経路では merge ステップのゲートを
  経由していないため、**Condition 1b を再主張**する（head が `issue/*` または `claude/*`、
  ただし `claude/campaign*` は除外——campaign→campaign の手動マージで誤って cascade しない）。
  この 1b の正規表現は引き続き `scripts/campaign-automerge-branch.sh` を正典とし、
  drift-guard（`scripts/test-campaign-automerge-branch.sh`）でワークフロー側の同期を強制する。
- **子イシューのクローズ処理を共有ステップ `Close referenced child issues` に切り出し**、
  automerge / 手動マージの両経路から `Classify merge` の `eligible` 出力で起動する。
  ロジック（native `closingIssuesReferences` の利用・同一リポジトリへのフィルタ・
  独立試行と fail-loud）は [ADR 0008](./0008-campaign-automerge-workflow.md) の Issue #280 節を
  そのまま踏襲し、二重実装を避けるため merge ステップ内から移設した（振る舞いは不変。
  マージ成功後にのみ動き、失敗はジョブを fail させるがマージ自体はロールバックしない）。
- **cascade の遷移条件・親 epic 特定・推奨順パースは不変。** `Classify merge` が確定した
  `head_ref`（`issue/<N>` または `claude/issue-<N>`）から子イシュー番号を抽出する既存ロジックを
  そのまま使うため、confused-deputy 対策（PR 本文の closing keyword を単独では信頼しない）も
  automerge / 手動マージの両経路で維持される。

### どの子イシューを「対象」とするか（PR 本文の自由記述を単独では信頼しない）

セキュリティレビューで confused-deputy パターンが指摘された: PR 本文の closing keyword
（`Closes #N` 等）はマージする側が自由に書ける地の文であり、これだけを cascade のトリガーに
すると、無関係な作業内容の PR 本文に `Fixes #219` と書くだけで #219 に対する cascade
（#219 の次のイシューへの `status:ready` 昇格）を誘発できてしまう。この PR がマージされる
経路（`issue/* → campaign/*` の automerge）に限れば、GitHub のネイティブ auto-close も
default branch 以外へのマージでは発火しないため、本文の記述内容を検証する仕組みが他に無い。

そこで、マージした PR の **head ブランチ名**（`Check conditions and merge` ステップの
Condition 1b がすでに `issue/*` または `claude/*`（`claude/campaign*` を除く。[ADR 0009](./0009-campaign-automerge-exception.md)
の 2026-07-11 更新 / family-tasks#296
で拡張）であることを強制している。本リポジトリの命名規約は `issue/<N>-<slug>`、
Claude Code web harness の継続セッションは `claude/issue-<N>-<slug>`）から抽出した Issue 番号を
第一の情報源とし、PR 本文の closing keyword は
ブランチ名から番号が取れなかった場合のみのフォールバックとする。ブランチ名由来の番号と
本文由来の番号が食い違う場合は、本文側を無視してブランチ名由来の番号を採用し、Actions log に
警告を残す。ブランチ名の書き換えも PR 作成者の裁量下にはあるが、`automerge:campaign` の付与や
CI green を要する既存のゲート（[ADR 0008](./0008-campaign-automerge-workflow.md)）と同じ
信頼境界に属する操作であり、PR 本文の自由記述よりは強いシグナルである。

### 親 epic の特定方法（キャンペーンブランチ名の文字列一致に依存しない）

Issue #277 の起票時点の提案は「PR の base ブランチ名（`campaign/<name>`）を epic body の
`Campaign branch:` 表記と文字列一致させて親を特定する」だったが、**実際の運用ではこの2つが一致しない
ケースが確認された**: family-tasks#217 の body には
`Campaign branch: campaign/meal-shopping-simplification` と書かれているが、実際に子イシュー PR
（#278 / #276 等）がマージされた先の git ブランチは `campaign/217-meals-shopping-cleanup` であり、
両者は一致しない。

そのため、親 epic の特定は **ブランチ名ではなく Issue 本文の内容**で行う。実装は2段階:

1. **主: 子イシュー本体の `Parent: #N` フィールド。** 命令テンプレの「⑤-a 依存 (Depends on #)」節に
   実際に使われている記法で、#219/#220 → `Parent: #217`、#231〜235 → `Parent: #230` のように
   現行の子イシューすべてに一貫して存在することを確認済み。ただしこのフィールドを**無条件に信用しない**
   ——`Parent: #N` が指す epic 自身の推奨順リストに子イシュー番号が実在するかを必ず突き合わせ、
   一致しない場合（フィールドが古い・誤って書かれた等）は次の reverse-scan にフォールバックする。
2. **副: reverse-scan。** `Parent:` フィールドが無い、または上記の突き合わせで不一致だった場合、
   `type:epic` ラベル付き・open な Issue を `gh issue list --label type:epic --state open --json number,body`
   で列挙し、各 epic の推奨順リスト（後述）を抽出して子イシュー番号がそのリストに含まれる epic を親とみなす。

複数の epic が並行して open な場合（実際に本 ADR 採用時点で #217 と #230 の2件が open だった）でも、
通常は `Parent:` フィールドで一意に判定できる。reverse-scan に落ちた場合に限り、子イシュー番号が
複数の epic の推奨順リストに同時に含まれる可能性があり、その場合はどちらか一方を推測せず、
マージされた PR にコメントを投稿して人間の確認を仰ぐ（Actions log は保持期限があり消えるため、
恒久的な記録として PR コメントを使う）。

### epic body の推奨順リストのパース方法

Issue #277 の提案は `#NNN → #NNN → ...` という矢印形式の順序リストを想定していたが、
実際の #217 / #230 の body にはこの矢印形式は存在しない。実際に存在する形式は次の通り:

```md
### 実行順序

1. #218 完了確認
2. #219
3. #220
4. #261
5. #217 QA
```

そこで、パーサは次の優先順位で推奨順を抽出する:

1. `実行順序` を含む見出し（`#`〜`######` の Markdown 見出し）配下の番号付きリストから、各行の
   最初の `#NNN` を順番に抽出する。
2. 上記が見つからない場合、`対象 Issue` を含む見出し配下の `#NNN` 箇条書きにフォールバックする。
3. epic 自身の Issue 番号への自己参照（例: 上記の `5. #217 QA` — `#217` は epic 自身）は、
   キャンペーン推奨順としては子イシューではないため除外する。

この形式は #217 / #230 の実際の body に対して事前にローカルでドライランし、
`[218, 219, 220, 261]` / `[233, 231, 232, 234, 235]` を正しく抽出することを確認済み（PR 参照）。

**既存 epic の書き換えは不要。** 今後新規に epic を起票する際の推奨記法として
`docs/SOP.md` §11.6 に上記の `実行順序` 形式を明文化するに留め、パーサは #217 の現行 body を
そのまま扱えるようにする（後方互換）。

### 遷移条件（何もしない場合を含む）

次イシューが **open かつ `status:triage`** の場合のみ `status:ready` へ遷移する。
それ以外（`status:blocked` / `status:ready` 以降 / closed / 見つからない / 次イシューが無い）は
一切ラベルを変更せず、Actions log に理由を `echo` するのみで正常終了する（fail-open）。
遷移を実行した場合は、Actions log とは別に**促進された Issue 自身へ監査コメントを投稿**する
（ログは保持期限で消えるため、恒久的な記録として Issue コメントを使う）。

これは Issue #277 の提案の「4. 次イシューが `status:triage` であれば `status:ready` に遷移
（`status:ready` 以降のものはスキップ）」をそのまま踏襲しつつ、`status:blocked` を明示的に
スキップ対象として扱う（他の状態と衝突して誤って追い越すことを防ぐ）。

### fail-open / ログ方式

既存の `campaign-automerge.yml` の設計方針（[ADR 0008](./0008-campaign-automerge-workflow.md) の
「fail-closed の実現」節）を踏襲する: 条件を満たさない場合は `continue` / `exit 0` で正常終了し、
理由を `echo` で Actions log に残す。

**「見つからない」と「gh API が失敗した」を区別する。** `gh issue view` を直接
`2>/dev/null || echo ""` で握り潰すと、issue が存在しない場合とレート制限・認証エラー・
ネットワーク障害が同じ「空」として扱われ、後者まで fail-open で握り潰されてしまう
（実装初期のバグとしてレビューで指摘された）。そのため `fetch_issue_json` ヘルパーで
stderr を捕捉し、`could not resolve to an issue` 等の「存在しない」系メッセージのみを
安全な skip として扱い、それ以外の `gh` 失敗は `exit 1` でジョブを fail させ可視化する。
`set -euo pipefail` はこの `exit 1` をジョブ全体の失敗として伝播させる。

---

## 却下した代替案

- **PR base ブランチ名と epic body の `Campaign branch:` 表記の文字列一致で親 epic を特定する**
  （Issue #277 の原案）: #217 で実ブランチ名と表記が乖離することを確認したため不採用。
- **`#NNN → #NNN → ...` 矢印形式のパース**（Issue #277 の原案）: 実際の epic body にこの形式が
  存在しないため、実データに合わせて番号付きリスト形式のパースに変更した。
- **既存 epic body の書式を cascade 用に一括で書き換える**: 既存 #217 / #230 は現行の書式のまま
  パーサが正しく解釈できることを確認済みのため、書き換えは不要と判断した。
- **子イシューの `Parent: #N` フィールドを無条件に信用する**: 実装しやすいが、フィールドが
  古い値のまま放置された場合に誤った epic へ黙って乗せてしまう。フィールドの値を対象 epic 自身の
  推奨順リストと突き合わせ、一致しない場合のみ reverse-scan にフォールバックする方式を採用した。
- **`gh` API 呼び出しの失敗を一律 `2>/dev/null || echo ""` で握り潰す**: 実装レビューで
  「issue not found」と「レート制限・認証・ネットワーク障害」が区別できないバグとして指摘された。
  `fetch_issue_json` ヘルパーで両者を区別し、後者は `exit 1` でジョブを fail させる方式に修正した。
- **PR 本文の closing keyword だけで「対象イシュー」を決める**: セキュリティレビューで
  confused-deputy パターン（無関係な PR 本文に `Fixes #N` と書くだけで cascade を誘発できる）
  として指摘された。head ブランチ名由来の Issue 番号を優先し、本文はフォールバックのみに
  格下げした。
