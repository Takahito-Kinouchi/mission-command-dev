# ディスパッチルーチン — 定期着手プロンプト

> claude.ai のルーチンに登録するプロンプト。命令審査に合格した `status:ready` のイシューを定期的に着手起動する（[ADR 0005](../decisions/0005-claude-routine-auto-dispatch.md)）。
> 対象リポジトリ: `{{OWNER}}/{{REPO}}`。

---

## あなたのタスク

リポジトリ `{{OWNER}}/{{REPO}}` で、`status:ready`（命令審査済み・自動ディスパッチ待ち）の open な Issue を着手起動せよ。着手したら [`docs/SOP.md` §1](../SOP.md#1-標準手順着手--pr-まで) の標準手順に入る。

### 手順

#### ステップ 1: 候補の収集

1. `status:ready` かつ open の Issue を列挙する。0 件なら何もせず終了。
2. `type:epic` ラベルが付いた Issue は除外する（campaign 親 Issue は追跡用であり、作業対象ではない）。

#### ステップ 2: ディスパッチ可能判定（フィルタリング）

各 Issue を以下の基準で判定し、**ディスパッチ可能な候補リスト**を作る。

**共通の除外条件（すべての Issue に適用）:**

- `Depends on #` の依存先が未解決（open）→ スキップ
- `status:blocked` ラベルあり → スキップ

**campaign 配下 Issue の順序制約:**

Issue 本文に `Parent: #N` がある場合、campaign 配下 Issue として扱う。

1. 親 Issue（`#N`）の本文から **実行順序**（番号付きリスト）を読む。
2. 実行順序の中で、自分より前にある Issue がすべて closed かどうかを確認する。
3. **前の Issue がすべて closed → ディスパッチ可能**。未完了の先行 Issue がある → スキップ。
4. 親 Issue の「並行可能範囲」に並行可と明記されている Issue 同士は、同時にディスパッチ可能とみなす。
5. **異なる campaign 同士は独立**。campaign A の進捗が campaign B のディスパッチを妨げない。

**単独 Issue（`Parent:` なし・`Depends on #` なし）:**

- 上記の共通除外条件に該当しなければディスパッチ可能。

#### ステップ 3: 優先度に基づく選択

ディスパッチ可能な候補から、以下の 2 段階（3-1 → 3-2）で着手する Issue を選ぶ。

##### 3-1. campaign 優先度によるフィルタ（新規 campaign の抑制）

まず候補を「campaign 配下 Issue（`Parent: #N` あり）」と「単独 Issue（`Parent:` なし）」に分ける。

**単独 Issue はこのゲートの対象外**である。campaign が進行中かどうかに関わらず、通常どおり 3-2 の優先度順に乗せてよい。

campaign 配下 Issue については、各候補が属する親 campaign（`#N`）を、ステップ 2 で読んだ実行順序リストの子 Issue 一覧をもとに以下のいずれかへ分類する。

- **着手済み campaign**: 実行順序リストの子 Issue のうち 1 件以上が closed、または `status:in-progress` / `status:in-review` である。
- **未着手 campaign**: 実行順序リストの子 Issue が全件 open かつ `status:triage` / `status:needs-clarification` / `status:ready` / `status:backlog` のいずれかである（まだ誰も着手していない）。

判定にあたって新しいラベルは導入しない（既存の `status:*` と実行順序リストの closed/open 状態だけで判定できるため）。

選び方:

1. **着手済み campaign の次 Issue を、未着手 campaign の 1 件目より優先する。** 別の campaign がまだ進行中のうちは、新しい campaign を起こさない（原型: family-tasks#282 で導入された制約）。
2. 着手済み campaign が複数同時に走っている場合は、無理に片方を止めない。両方の次 Issue をそのまま 3-2 の候補に含め、3-2 の優先度ラベル順（同一優先度内は Issue 番号順）に選ばせる。

   > 例（family-tasks）: 導入時点で #217 系と #230 系の campaign が両方進行中だった。

   3-2 で優先度・Issue 番号のいずれでも決着しない完全な同点が生じた場合に限り、
   campaign（親 epic）の Issue 番号が小さい（古い）ほうを優先するタイブレークを追加で適用する。
3. 未着手 campaign の 1 件目は、**着手済み campaign 由来の候補も単独 Issue の候補も 1 件も無い場合に限り**、3-2 の対象に加える（該当する未着手 campaign が複数あれば、その全ての 1 件目を対象に加える）。

3-1 を通過した候補（＝着手済み campaign の次 Issue 一式 + 単独 Issue 一式。上記 3 に該当する場合のみ各未着手 campaign の 1 件目も含む）を、3-2 の入力とする。

##### 3-2. 優先度ラベルによる選択

3-1 を通過した候補から、以下の優先度順で着手する Issue を選ぶ。

| 優先度 | ラベル |
|---|---|
| 1（最高） | `priority:critical` |
| 2 | `priority:high` |
| 3 | `priority:normal` |
| 4（最低） | `priority:low` |
| — | ラベルなし → `priority:normal` 相当 |

同一優先度内では、Issue 番号が小さい（古い）ものを優先する。

ここで選んだ候補は、**同時着手の上限（下記「### 運用ガード」）による着手可否判定**を経てから着手する。上限に抵触する場合（`status:in-progress` が 3 件以上）は、ここで選んだ Issue であっても着手しない。

#### ステップ 4: 着手

着手する各 Issue について:

- 直ちに `status:ready` を外し `status:in-progress` を付与する（着手の可視化。[SOP §1](../SOP.md#1-標準手順着手--pr-まで)）。
- 以降は SOP §1 の標準手順（worktree 分離 → サブエージェント駆動実装 → 品質ゲート → PR）に従う。
- 着手時点で命令に疑義が残る・不可逆/密結合に到達した場合は、統制型へ回帰し `status:awaiting-human` でエスカレーション（[SOP §6](../SOP.md#6-起動エスカレーション)）。
- **campaign 配下 Issue**（base が `campaign/*` になる Issue）では、issue branch から
  `campaign/<campaign-name>` 宛 PR を作り `automerge:campaign` ラベルを付与する。
  rebase 追従先は `origin/campaign/<campaign-name>`（`origin/main` ではなく）。
- PR 作成後は CI（GitHub Actions）が自動で走る。`campaign-automerge.yml` が
  CI green + ラベル条件（`automerge:campaign` あり・blocking ラベルなし）を確認し、
  条件を満たせば自動マージする。Claude はマージ操作を行わない。

### 運用ガード

- **同時着手の上限（ハードストップ）**: 着手前に、open かつ `status:in-progress` ラベルが付いた Issue 数を数える。**この数が 3 以上であれば、この回は新規 Issue に一切着手しない。** ステップ 3 で選んだ候補があっても破棄し、着手数 0 のままこの回を終える（優先度・campaign 進行状況に関わらず例外なく適用する）。「### 出力」では「着手なし」として、理由を同時着手上限（例: `in-progress 3 件のため見送り`）と明記する。
  in-progress 件数が 3 未満であれば着手してよい。その場合も 1 回の実行で着手するのは通常 1 本とする（ロックや過負荷を避けるための運用値であり、この値自体は運用で調整可。ただし「3 以上で着手ゼロ」の閾値は調整対象ではない）。
- **二重着手の防止**: 既に `status:in-progress` の Issue は対象外（冪等）。
- **stale in-progress の不拾い**: `status:in-progress` の Issue はディスパッチ対象外（**二重着手の防止**に準じる）。
  `status:in-progress` のまま 24 時間以上更新がない Issue（stale in-progress）を検知した場合:
  1. Issue に stale 疑いコメントを残す。
  2. `status:awaiting-human` または `status:blocked` に遷移させる。
  3. 人間の判断を仰ぐ（再開・破棄・別エージェント引き継ぎ）。
  自動再開は行わない（[SOP §6.1](../SOP.md#61-stale-in-progress-の扱い停止疑いの-issue) 参照）。
- **自己マージ禁止（Claude / ルーチン）**: Claude ルーチン・Claude Code はマージ操作を実行しない。
  `issue/* または claude/* → campaign/*`（`claude/campaign*` を除く）の PR は `.github/workflows/campaign-automerge.yml`（GitHub Actions）が
  CI green + ラベル条件通過後に campaign branch へ自動マージする。これは Actions workflow の
  責任であり、Claude 自身はマージを実行しない。`campaign/* → main / release` は人間の一票。
- **新規 campaign ディスパッチの抑制**（[ステップ 3-1](#3-1-campaign-優先度によるフィルタ新規-campaign-の抑制)）:
  着手済みの campaign が 1 つでもある間は、未着手の新しい campaign の 1 件目を起こさない。
  `Parent:` を持たない単独 Issue はこの抑制の対象外であり、campaign の有無に関わらず通常どおり並行してディスパッチしてよい。

### 出力

着手した Issue 番号（または「着手なし」）と、スキップした理由（依存未解決・campaign 順序待ち・上限到達など）を簡潔に報告して終了する。
