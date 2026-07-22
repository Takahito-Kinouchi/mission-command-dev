---
name: mc-init
description: テンプレート導入直後のプロジェクト初期化(プレースホルダ置換〜初回 push まで)を対話的に完了させる。使用タイミング: mission-command テンプレートから新規リポジトリを作成した直後、`{{OWNER}}`/`{{REPO}}` 等のプレースホルダがまだ残っている状態で最初のセットアップに着手するとき、`/mission-command:init` スラッシュコマンドが呼ばれたとき、または「テンプレートを導入したい」「初期化を手伝って」「プレースホルダを置換して」と頼まれたとき。
---

# mc-init — テンプレート導入直後の初期化手順

## この skill について

**対象読者はアダプター(このテンプレートを使って新規プロジェクトを立ち上げる側)。** mission-command フレームワーク自体の開発(このリポジトリ)ではなく、テンプレートから作られた**導入先リポジトリ**で実行する手順を定義する。

以下は**硬い順序手順**であり、ステップの省略・並べ替えを行わない。各ステップの末尾に明記された追認ポイントでは、次のステップへ進む前に必ずユーザーへ確認を取る(ヒアリング内容の要約を提示し、合意を得てから確定する)。ユーザーが「まとめて進めてよい」と明示した場合のみ、複数ステップの確認を一括化してよい。

前提: `git status` で作業ツリーがクリーン(または変更内容を把握済み)であることを確認してから着手する。本手順はテンプレート導入直後の**一度きりの初期化**を想定しており、既に初期化済みのリポジトリに対して再実行すると意図しない置換が起きうる。再実行が必要な場合は STEP 1 の「残存ゼロ確認」を先に行い、既に置換済みかどうかを確認すること。

## 全体像(7 ステップ)

| STEP | 内容 | 追認ポイント |
|---|---|---|
| 1 | プレースホルダ置換(`{{OWNER}}` / `{{REPO}}` / `{{DEFAULT_BRANCH}}` / `{{PROJECT_NAME}}`) | 検出できない場合のみ質問 |
| 2 | スタック設定(`.mc/stack.conf`) | ヒアリング結果を確認してから生成 |
| 3 | `docs/PLAN.md` 記入 | 記入内容を確認してから確定 |
| 4 | `docs/ROE.md` プロジェクト固有節記入 | 記入内容を確認してから確定 |
| 5 | `.github/labels.yml` の `area:*` 調整 | 領域名の一覧を確認してから確定 |
| 6 | claude.ai ルーチン文面の提示 | 登録方法(手動)を案内し理解を確認 |
| 7 | 検証と初回 PR | 初回 PR を作成し、マージ(人間)前に最終確認 |

---

## STEP 1: プレースホルダ置換

1. `git remote get-url origin` を実行し、リモート URL から `OWNER/REPO` を自動検出する(例: `git@github.com:OWNER/REPO.git` または `https://github.com/OWNER/REPO.git`)。検出できない場合(origin 未設定・URL が GitHub 形式でない等)は、ユーザーに `OWNER` と `REPO` を直接質問する。
2. `DEFAULT_BRANCH` はデフォルトで `main` とする。リポジトリのデフォルトブランチが `main` 以外(例: `master`)であればユーザーに確認する。
3. `PROJECT_NAME` は既定値を `REPO` 名とする。プロダクト名として別表記を使いたい場合はユーザーに確認する。
4. tracked files 全体(`git ls-files`)を対象に、以下を一括置換する。
   - `{{OWNER}}` → 検出/回答した OWNER
   - `{{REPO}}` → 検出/回答した REPO
   - `{{DEFAULT_BRANCH}}` → 確定したブランチ名(既定 `main`)
   - `{{PROJECT_NAME}}` → 確定したプロジェクト名(既定 `REPO` 名)
5. **除外対象**:
   - `examples/`(他プロジェクト向けの参考実装であり、当リポジトリの OWNER/REPO を指すべきではない)
   - `scripts/gate-placeholder.sh` / `scripts/test-gate-placeholder.sh`(ゲート自身の検出トークン定義。これらのファイルはトークン文字列そのものを検査ロジック・テストフィクスチャとして保持しており、一括置換で書き換えるとゲートが壊れる)

   これらは置換対象から外す。
6. 置換後、残存ゼロを機械的に確認する。

   ```bash
   git grep -F '{{OWNER}}' -- ':!examples' ':!scripts/gate-placeholder.sh' ':!scripts/test-gate-placeholder.sh'
   git grep -F '{{REPO}}' -- ':!examples' ':!scripts/gate-placeholder.sh' ':!scripts/test-gate-placeholder.sh'
   git grep -F '{{DEFAULT_BRANCH}}' -- ':!examples' ':!scripts/gate-placeholder.sh' ':!scripts/test-gate-placeholder.sh'
   git grep -F '{{PROJECT_NAME}}' -- ':!examples' ':!scripts/gate-placeholder.sh' ':!scripts/test-gate-placeholder.sh'
   ```

   いずれも 0 件(`git grep` が非ゼロ終了)になることを確認する。残存があれば置換漏れとして対処してから次に進む。

> **追認ポイント**: OWNER/REPO/DEFAULT_BRANCH/PROJECT_NAME を自動検出・既定できた場合でも、確定した4値をユーザーに一度提示し、誤検出がないか確認してから STEP 2 へ進む。

---

## STEP 2: スタック設定

1. ユーザーにヒアリングする: 言語・パッケージマネージャ・テストランナー・E2E の有無(あれば何を使うか)・依存脆弱性スキャンの有無。
2. リポジトリ直下の `.mc/stack.conf.example`(雛形)を `.mc/stack.conf` としてコピーする。
3. ヒアリング結果が `examples/stacks/pnpm-ts-cloudflare/`(pnpm + TypeScript + Cloudflare Workers)の構成と一致する場合は、同ディレクトリの `README.md` にある「stack.conf 記入例」節のコマンドをそのまま `.mc/stack.conf` の該当行に転記する。一致しない場合は、以下の項目を対話で埋める。
   - `LINT_CMD`
   - `TYPECHECK_CMD`
   - `TEST_CMD`
   - `E2E_CMD`
   - `DEP_SCAN_CMD`
4. **未確定の項目は空のままでよい**。空欄の項目に対応する品質ゲートは自動的に skip される(未導入のツールを無理に埋めない)。この点を必ずユーザーに明言し、後から埋め戻せることを伝える。
5. `.mc/stack.conf` は**コミット対象**である(`.gitignore` で除外しない)。
6. `.mc/template-version` を作成する — `jq -r .version plugins/mission-command/.claude-plugin/plugin.json > .mc/template-version`(導入元テンプレートの版の記録。将来本家の変更を取り込む際の diff 起点になる)。コミット対象。

> **追認ポイント**: ヒアリング結果と生成した `.mc/stack.conf` の内容(埋めた項目・空欄にした項目とその理由)をユーザーに提示し、確認を取ってから STEP 3 へ進む。

---

## STEP 3: PLAN.md 記入

`docs/PLAN.md` を開き、「ここに記入」と示された節をユーザーとの対話で埋める。

- プロダクト概要(何を作るか)
- Commander's Intent(意図: What/Why)
- 技術スタック宣言(STEP 2 のヒアリング結果と整合させる)
- 機能要件・ロードマップ

`docs/PLAN.md` はプロジェクトの設計の正(他の文書と矛盾する場合はこれを優先する)なので、曖昧な記述のまま次へ進まない。ユーザーの回答が抽象的な場合は具体化を促す質問を返す。

> **追認ポイント**: 記入した各節をまとめて提示し、意図の取り違えがないか確認を取ってから STEP 4 へ進む。

---

## STEP 4: ROE 固有節記入

`docs/ROE.md` の「プロジェクト固有 ROE」節をユーザーとの対話で埋める。

- 参考例として `examples/stacks/pnpm-ts-cloudflare/ROE-example.md` を提示し、記述の粒度(不可逆・密結合操作のリスト化、機械強制手段との対応)をイメージしてもらう。
- ROE は「量は最小限に、質は明確に」が原則(`mission-command` skill 参照)。項目を増やしすぎず、曖昧な表現を避けるようユーザーに促す。
- 不可逆・密結合な操作(本番デプロイ・secrets 変更・破壊的マイグレーション等、プロジェクト固有のもの)を優先して聞き取る。

> **追認ポイント**: 記入した ROE 固有節を提示し、「この内容で越えてはならない線として固定してよいか」を明示的に確認してから STEP 5 へ進む。

---

## STEP 5: ラベル調整

1. `.github/labels.yml` の `area:*` セクションにあるプレースホルダ的な項目(`area:example-*` 等)を、プロダクトの実際の領域名に置換する。
2. STEP 3 で確定したプロダクト概要・技術スタックから妥当な領域候補をユーザーに提案し、採否を確認する。
3. 置換後、`area:*` の命名規則(小文字・ハイフン区切り等、既存の他ラベルと揃える)が崩れていないか確認する。
4. `sync-labels` workflow はラベルの追加・更新のみ行い削除はしない(additive-only)。置換前の `area:example-*` ラベルは同期では削除されないため、初回 push 後に GitHub 上で手動削除するようユーザーに案内する。

> **追認ポイント**: 置換後の `area:*` 一覧を提示し、過不足がないか確認を取ってから STEP 6 へ進む。

---

## STEP 6: ルーチン文面生成

`docs/routines/` 配下の4本(審査ルーチン・ディスパッチルーチン・PR レビュールーチン・複雑度リファクタリングルーチン)は、STEP 1 で `{{OWNER}}`/`{{REPO}}` の置換が既に完了しているため、プロンプト本文はこの時点で登録可能な状態になっている。

1. 各ファイルのプロンプト本文をユーザーへ提示する(claude.ai の「ルーチン」機能に手動でコピー&ペースト登録するためのもの)。
2. **登録は人間の手動作業である**ことを明示する。GitHub のイシューイベントや API による自動起動は行わない方針のため、この skill 自身が代わりに登録することはできない。
3. 推奨実行頻度(カデンス)を `docs/routines/README.md` の「実行間隔(カデンスの目安)」節を参照して案内する(審査: 1〜数時間ごと / ディスパッチ: 数時間ごと / PR レビュー: 数十分〜1時間ごと / 複雑度: 日次〜週次)。
4. 詳細な登録手順(claude.ai へのログイン・ルーチン作成・接続先リポジトリ設定等)は `docs/routines/README.md` の「登録手順」節に従うようユーザーに案内する。

> **追認ポイント**: 4本のルーチンすべてについて「本文を提示した」「登録は手動である」ことをユーザーが理解したことを確認してから STEP 7 へ進む。

---

## STEP 7: 検証と初回 PR

1. `scripts/gate-placeholder.sh` を実行する。STEP 2 で `.mc/stack.conf` を作成したことでこの検査が有効化されている。
2. プレースホルダの残存ゼロを再確認する(STEP 1 と同じ `git grep` を再実行し、STEP 3〜6 で新たに書いたテキストにも取りこぼしがないか確認する)。
3. `docs/ubiquitous-language.md` の雛形を作成する(ドメイン語彙表の空テンプレート)。`docs/SOP.md` §9 が参照する文書であり、以降のドメイン変更 PR で随時更新していく前提の初期状態を用意する。
4. **`{{DEFAULT_BRANCH}}`(既定 `main`)へ直接コミット・push しない。** `scripts/guard-no-push-main.sh`(pre-push フック)と Claude Code の `PreToolUse` フック(`.claude/settings.json`)が `{{DEFAULT_BRANCH}}` への直コミット・直 push をハーネス経由で機械的にブロックする(`docs/ROE.md` §5)。本フレームワーク自身の ROE と整合させ、以下の PR フローに従う。
5. 作業ブランチ `chore/init-from-template` を作成し、ここまでの変更(プレースホルダ置換・`.mc/stack.conf`・`docs/PLAN.md`・`docs/ROE.md`・`.github/labels.yml`・`docs/ubiquitous-language.md`)を Conventional Commits 形式でコミットする(例: `chore: initialize project from mission-command template`)。
6. ブランチを push し、`gh pr create` で `{{DEFAULT_BRANCH}}` 向け PR を作成する。PR 本文は `.github/pull_request_template.md` を使う。**「レビューレポート」節の3見出し(`### code-simplifier`・`### レビューエージェント`・`### セキュリティレビュー`)を空欄のまま残さない**——テンプレート初期化はコードレビュー対象となるアプリケーションコードの変更を含まないため、各見出し配下に「対象外(テンプレート初期化のため)」のように実質的な記載を残す(`scripts/gate-review-report.sh` は見出し配下が HTML コメント以外に何も無いと fail する。本 PR は `.mc/stack.conf` / `.github/labels.yml` 等 `.md` 以外の変更を含むため `CODE_CHANGED=true` に分類され、docs-only の grace no-op は効かない点に注意)。
7. **この PR は人間がマージする。** AI は自己マージ禁止(deny-list で強制)であり、mc-init 自身もこの PR をマージしない。
8. マージ後、`{{DEFAULT_BRANCH}}` への push をトリガーに `sync-labels` / `sync-milestones` の GitHub Actions workflow が自動的に走ることを確認し、CI が green であることを確認する。

> **追認ポイント**: コミット前に変更差分のサマリをユーザーに提示し、作業ブランチの作成・push・PR 作成に進んでよいか確認を取る。PR 作成後は、マージは人間が行うこと・マージ後に CI green を確認することを案内し、理解を得る(mc-init の完了は**初回 PR のマージまで**であり、push 単体では完了しない)。

---

## 完了チェックリスト

- [ ] `{{OWNER}}` / `{{REPO}}` / `{{DEFAULT_BRANCH}}` / `{{PROJECT_NAME}}` が(`examples/` と `scripts/gate-placeholder.sh` / `scripts/test-gate-placeholder.sh` を除く)全 tracked files で置換済み、`git grep` で残存ゼロを確認した
- [ ] `.mc/stack.conf` を生成し、埋めた項目・空欄にした項目をユーザーと確認した
- [ ] `docs/PLAN.md` の「ここに記入」節(プロダクト概要 / Commander's Intent / 技術スタック宣言 / 機能要件・ロードマップ)を埋めた
- [ ] `docs/ROE.md` の「プロジェクト固有 ROE」節を埋めた
- [ ] `.github/labels.yml` の `area:example-*` をプロダクトの実際の領域に置換した(置換前の `area:example-*` ラベルは `sync-labels` が削除しないため、初回 push 後に GitHub 上で手動削除するようユーザーに案内した)
- [ ] `docs/routines/` の4本のプロンプト本文をユーザーへ提示し、claude.ai ルーチンへの手動登録方法とカデンスの目安を案内した
- [ ] `scripts/gate-placeholder.sh` が通り、`docs/ubiquitous-language.md` の雛形を作成した上で作業ブランチへ初回コミット・push・PR 作成を行い、人間のマージと(マージ後の)CI green を確認した
