# 0006 — GitHub Actions 分数枯渇への恒久対策: public 化ではなく private + セルフホストランナーを採る

*原型プロジェクト family-tasks での意思決定記録（[経緯について](./README.md)）。*

> 決定記録ログ（ADR-lite）。
> 関連: [`docs/decisions/0002-branch-protection-on-github-free.md`](./0002-branch-protection-on-github-free.md)（本決定はその「前提が変われば改訂する」を受けた更新）／[`docs/self-hosted-runner.md`](../ops/self-hosted-runner.md)（運用手順）／[`docs/ROE.md`](../ROE.md) §2/§5 ／ [`docs/PLAN.md`](../PLAN.md)

- **状態**: 採用（Accepted）
- **日付**: 2026-06-22
- **出自**: GitHub Actions の月次分数枯渇（family-tasks#58 で 6/30 まで Actions を無効化 / family-tasks#59 で 7/1 再有効化）。一時しのぎではなく分数上限そのものを外す恒久策の検討。

---

## 背景・論点

本リポジトリは **GitHub Free + private**。private リポジトリの Actions には月次分数の上限があり、
PR #57 のコスト削減（docs-only PR でコード系ジョブを skip 等）を経てもなお**分数が枯渇**した。
Issue #58 では全9ジョブがランナー未割当のまま約2秒で failure（runner_id 0・ログ404）となり、
6/30 まで Actions を無効化する事態に至った。分数は 7/1 にリセットされるが、運用を続ける限り
**同じ枯渇が再発する**。上限そのものを外す恒久策が要る。

検討対象は実質「2つの安全な端点」に絞られる。GitHub 公式は **セルフホストランナーは private
リポジトリでのみ使うことを推奨**している（public + セルフホストは、fork からの PR が
セルフホストマシン上で任意コードを実行しうるため危険）。したがって public とセルフホストは
**安全な形では排他**であり、選択肢は次の2つになる。

- **A. リポジトリを public 化** — GitHub ホストランナーの分数が無制限になる。
- **B. private を維持し、自 PC にセルフホストランナーを置く** — 自前ランナーは分数を消費しない。

## 調査で判明した事実

- **private + GitHub Free** は Actions に月次分数上限がある（標準 GitHub ホストランナー）。
- **public** リポジトリは標準 GitHub ホストランナーの Actions 分数が**無制限**。
- **セルフホストランナー**は GitHub ホストランナーの分数を**消費しない**（実行基盤は自前）。
- GitHub 公式ガイダンス: **セルフホストランナーは private リポジトリでのみ使うことを推奨**
  （public ではフォーク PR の任意コード実行リスクがある）。
- [ADR 0002](./0002-branch-protection-on-github-free.md) は **public 化を「家族向けアプリのコードを
  公開しない」方針で却下**し、Pro 昇格も却下したうえで「**前提が変われば本 ADR を改訂する**」と明記。
  セルフホストは ADR 0002 では評価されていない。

## 決定

**B. private 維持 + 自 PC セルフホストランナーを採用する。**

| 観点 | A. public 化 | B. セルフホスト(private) |
|---|---|---|
| 分数上限 | 無制限 | 無制限（自前ランナーは非課金） |
| 金銭コスト | $0 | $0（電気代のみ） |
| 可逆性 | **不可逆**（コード/全履歴/Issue/PR が永久公開・キャッシュ/fork/索引化） | 可逆（ランナー解除で原状回復） |
| プライバシー | 家族アプリのコード・ROE/SOP・Issue が全公開 | **private 維持**（ADR 0002 の意図を保全） |
| 秘密漏洩 | 過去/将来の混入が即スクレイプ対象 | private のまま |
| GitHub 推奨構成 | ホストランナーなら可 | **private + セルフホストは推奨構成** |
| 運用負荷 | ゼロ（無人） | **PC 常時起動・ランナー保守が必要** |
| 可用性 | 常時 | PC 依存（停止＝CI 停止） |
| ネイティブ保護 | private 制約解消（無料化） | 解消せず（Free+private のまま） |

決め手は **可逆性とプライバシー**。public 化は ADR 0002 の根幹（私的コードを公開しない）を
**不可逆に**覆す（公開後はキャッシュ/fork/索引化され取り消せない）。セルフホストは同じ目的
（分数上限の撤廃 / $0）を、その意図を保全したまま、GitHub の推奨構成で達成できる。
運用負荷（PC 常時起動・保守）は受容コストとして引き受ける。

## 影響

- 追加: 本 ADR、[`docs/self-hosted-runner.md`](../ops/self-hosted-runner.md)（登録・常駐化・安全化・解除の手順）。
- 変更: `.github/workflows/ci.yml` の全ジョブ `runs-on` を `[self-hosted, linux]` へ、各ジョブを
  コンテナ隔離（`container: node:22`）。`sync-labels.yml` / `sync-milestones.yml` も `runs-on` を統一。
- 変更: `docs/ROE.md` §5 脚注・[ADR 0002](./0002-branch-protection-on-github-free.md) 却下案欄から本 ADR へクロスリンク。
- **段取り**: `runs-on: self-hosted` はランナー未登録だとジョブが無限キューする。**ランナー登録・
  疎通確認の後に** runs-on 切替をマージする（自前ランナーは 7/1 を待たず非課金で回せる）。
- 実際のランナー設定は別 Issue でローカル環境の Claude Code に実行させる（`docs/self-hosted-runner.md` を正とする）。

## 却下した代替案

- **public 化**: 分数無制限・ネイティブ保護も無料化できるが、家族向けアプリのコード・全履歴・
  Issue/PR の**不可逆な公開**を伴い ADR 0002 の根幹を覆すため不採用。PC 常時起動運用が破綻した
  場合の**フォールバックとして保留**し、採るなら ADR 0002 を上書きする**人間専管の決定**として別途記録する。
- **GitHub Pro 昇格（月$4）**: 分数枠は増えるが無制限ではなく根本解決にならない。課金しない方針
  （ADR 0002）とも整合しないため不採用。
- **CI 軽量化のみで継続**: PR #57 で実施済みだが枯渇したため、軽量化だけでは恒久策にならない。
  セルフホスト採用後も軽量化は併存して有効。

## 非対象・限界

- セルフホストランナーは**自 PC 稼働中のみ** CI が回る（PC 停止＝CI 停止）。可用性は運用規律で担保。
- 単一ランナーはジョブを直列実行する。並列化が要るなら複数ランナーを登録する。
- Free + private のままなので、ネイティブのブランチ保護 / Ruleset は引き続き使えない
  （[ADR 0002](./0002-branch-protection-on-github-free.md) の擬似強制スキームを継続）。
- 本決定の前提（private 継続・自 PC 運用）が変われば本 ADR を改訂する。
