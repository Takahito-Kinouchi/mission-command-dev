# decisions（ADR-lite）— 経緯について

これらの ADR は本フレームワークの**原型プロジェクト（family-tasks）**における意思決定記録である。Issue 番号・リポジトリ名・数値は当時のまま残している。**採用者のプロジェクトに合わせて書き直すものではなく**、各機構が「なぜこの設計になったか」の経緯資料として読む。

- 本文は verbatim（原文のまま）保持する。リポジトリ移設に伴い解決できなくなった相対リンクのみ修正・de-link した。
- Issue 番号・リポジトリ名（`family-tasks` 等）・日付・数値はすべて **family-tasks 内部の履歴情報**であり、本フレームワークの Issue やリポジトリを指すものではない。
- 番号 0003 は歴史的経緯により **2 件重複**している（`0003-manual-invocation-no-auto-trigger.md` と `0003-roe-sop-self-improvement-feedback.md`）。family-tasks 側で発生した重複をそのまま保持しており、本リポジトリでの誤記ではない。
- 元リポジトリの ADR のうち、アプリ固有の意思決定は本フレームワークに持ち込む対象外として**除外**した:
  - `0007`（Material Design 3 の採用） — UI デザインシステムの選定というアプリ固有の意思決定のため。
  - `0014-cooking-batch`（料理バッチのドメインモデル） — family-tasks のアプリドメインモデルに関する意思決定のため。
  - 上記の欠番・番号スキップは意図的なものであり、移設時の欠落ではない。

## 索引

| 番号 | タイトル | 一行要旨 | 関連機構 |
|---|---|---|---|
| [0001](./0001-no-per-issue-roe.md) | イシュー単位のローカル ROE は設けない | ROE は repo 全体の単一レイヤーとし、イシューごとのローカル ROE は設けない | ROE |
| [0002](./0002-branch-protection-on-github-free.md) | GitHub 無料プランでの機械強制 ROE | ネイティブのブランチ保護が使えない前提で、擬似的な機械強制の仕組みを組む | ROE / branch-protection |
| [0003](./0003-manual-invocation-no-auto-trigger.md) | Claude の起動は手動（後に ADR 0005 で上書き） | イシューイベント／API による自動起動はしないと決定（歴史。現行は ADR 0005） | 起動フロー |
| [0003](./0003-roe-sop-self-improvement-feedback.md) | ROE/SOP の自己改善（意見具申）フローを導入する | 現場が枠の不備を指揮官へ具申する経路を制度化する | SOP §8 自己改善 |
| [0004](./0004-drop-reversibility-coupling-from-template.md) | イシューテンプレートから可逆性・結合度の選択を廃止する | 命令に渡すのは指揮様式の判定結果のみとし、根拠の重複入力をなくす | 命令テンプレ |
| [0005](./0005-claude-routine-auto-dispatch.md) | claude.ai のルーチンで命令審査とディスパッチを自動化する | ADR 0003 を上書きし、routine 機能経由の自動化に切り替える | ディスパッチルーチン |
| [0006](./0006-self-hosted-runner-vs-public.md) | private + セルフホストランナーを採る | GitHub Actions 分数枯渇への恒久対策として public 化ではなくセルフホストランナーを選ぶ | CI ランナー |
| [0008](./0008-campaign-automerge-workflow.md) | campaign/* 宛 PR の条件付き自動マージ workflow | GitHub Free での擬似ブランチ保護を GitHub Actions で実装する | campaign automerge |
| [0009](./0009-campaign-automerge-exception.md) | campaign automerge における自己マージ禁止の限定例外 | issue → campaign の自動マージに限り自己マージ禁止の例外を認める | campaign automerge |
| [0010](./0010-campaign-automerge-cascade-ready.md) | マージ後の次イシュー自動 status:ready 遷移（cascade） | automerge 後に次イシューを自動的にディスパッチ対象へ進める | cascade / ラベル遷移 |
| [0011](./0011-pr-review-routine.md) | PR レビュールーチンを追加する | Opus によるコードレビューを PR コメントとして自動投稿する | PRレビュールーチン |
| [0012](./0012-campaign-to-main-pr-autocreate.md) | campaign → main PR の自動生成 | キャンペーン完了時に main 向け PR を自動生成する | campaign → main |
| [0013](./0013-complexity-refactor-routine.md) | 複雑度計測 + リファクタリング起票ルーチンを追加する | 複雑度ホットスポットを検出しリファクタリング Issue を自動起票する | 複雑度リファクタリングルーチン |
| [0014](./0014-campaign-main-sync.md) | campaign ブランチの main 追従同期 | campaign ブランチを定期的に main へ追従させ乖離を防ぐ | campaign / main sync |

## 除外した ADR（本フレームワークには持ち込まない）

| 番号 | タイトル（原題） | 除外理由 |
|---|---|---|
| 0007 | Material Design 3 の採用 | UI デザインシステムの選定はアプリ固有の意思決定であり、フレームワークの機構ではない |
| 0014-cooking-batch | 料理バッチのドメインモデル | family-tasks アプリのドメインモデルに関する意思決定であり、フレームワークの機構ではない |
