# セルフホストランナー 運用手順書

*原型プロジェクト family-tasks で作成された運用手順書。本テンプレートの workflows は既定で
`ubuntu-latest`（GitHub ホスト）で動くため、セルフホストランナーの導入は**任意**（private で
CI 分数を節約したい場合の選択肢）。導入する場合は各 workflow の `runs-on` を差し替える。*

> 自 PC に GitHub Actions のセルフホストランナーを登録・常駐化し、**private を維持したまま**
> CI を分数無制限で回すための手順。決定の根拠は [`docs/decisions/0006-self-hosted-runner-vs-public.md`](../decisions/0006-self-hosted-runner-vs-public.md)。
> 関連 ROE: 機密情報をコミット/ログ露出しない（[`docs/ROE.md` §2](../ROE.md)）。

この文書は**ローカル環境の Claude Code がこれを参照して設定を実行できる**粒度で書く。
実際の登録作業は別 Issue（命令様式）で割り当てる。

---

## 0. 前提・安全方針

- **private リポジトリ専用**。public 化したリポジトリでセルフホストランナーを使ってはならない
  （fork PR が自 PC で任意コードを実行しうる。[ADR 0006](../decisions/0006-self-hosted-runner-vs-public.md)）。
- ランナーは **Docker コンテナで実行**する（macOS 環境を汚染しない・可逆）。
  `myoung34/github-runner:ubuntu-jammy` イメージを使用。
- ジョブ隔離は Docker ランナーコンテナ自体が担う（workflow 側の `container:` は不要）。
- 登録は **GitHub PAT**（`ACCESS_TOKEN`）方式を使い、起動ごとに自動再登録する。
- **PAT・トークン類は `.env` ファイルに記載し git 管理外**に置く（[`docs/ROE.md` §2](../ROE.md)）。
- 既定で **5並列**（`deploy.replicas: 5`）。**同時実行ジョブ数 = 起動レプリカ数**なので、
  PC の CPU/RAM と相談して台数を増減する（[§7 限界](#7-限界)）。
- pnpm のコンテンツアドレス指向ストア（例: `/cache/pnpm-store`）も、work tree と同様に
  **レプリカ間で共有マウントしてはならない**。並列ジョブが同一ストアへ同時書き込みすると
  ファイルが破壊される（詳細は [§2](#2-docker-compose-設定) / [§8](#8-トラブルシュート-ランナーが動かないとき)）。

---

## 1. GitHub PAT の発行

1. GitHub → **Settings → Developer settings → Personal access tokens → Fine-grained tokens**。
2. **Repository access**: `family-tasks` のみ選択。
3. **Permissions**: `Actions` → `Read and write`（ランナー登録 API に必要）。
4. トークン（`github_pat_...`）を発行・控え、設定後は安全に保管する。

---

## 2. docker-compose 設定

リポジトリ**外**の `~/actions-runner/` ディレクトリに以下を配置する（git 管理外）。

**`~/actions-runner/docker-compose.yml`**:

```yaml
services:
  runner:
    image: myoung34/github-runner:ubuntu-jammy
    restart: unless-stopped
    deploy:
      replicas: 5
    environment:
      - REPO_URL=https://github.com/{{OWNER}}/{{REPO}}
      - ACCESS_TOKEN=${GITHUB_PAT}
      - RUNNER_NAME_PREFIX=mac-docker-runner
      - LABELS=self-hosted,linux
      - EPHEMERAL=true
      - RUNNER_WORKDIR=/tmp/runner/work
```

**`~/actions-runner/.env`**（秘匿・git 管理外）:

```sh
GITHUB_PAT=github_pat_XXXXX
```

- `ACCESS_TOKEN` … PAT を使って起動時に自動登録 API を呼ぶ。ワンタイムトークン不要。
- `deploy.replicas: 5` … ランナーを5レプリカ起動する（Docker Compose v2 は非 swarm でも
  `deploy.replicas` を honor）。**同時実行ジョブ数 = レプリカ数**。台数は環境に合わせて増減する。
- `RUNNER_NAME_PREFIX=mac-docker-runner` … 各レプリカに一意名を自動採番させる
  （`RUNNER_NAME` で固定するとレプリカ間で名前衝突するため prefix を使う）。
- `EPHEMERAL=true` … 1ジョブ実行後に自動解除。`restart: unless-stopped` で再登録ループ。
- `LABELS=self-hosted,linux` … workflow の `runs-on: [self-hosted, linux]` と一致させる。
- ホスト共有の `volumes:` は**置かない**。レプリカが同一 work tree を共有すると並列ジョブが
  互いを破壊するため、各コンテナ内の `RUNNER_WORKDIR` に隔離する（`EPHEMERAL=true` で都度破棄）。
  この禁止は work tree に限らない。**pnpm のコンテンツアドレス指向ストア
  （例: ホスト側 `/cache/pnpm-store` を全レプリカへ共有マウントする構成）も同じ理由で禁止**。
  `push:main` で `ci.yml`（3 ジョブ）と `deploy.yml`（1 ジョブ）が同時に
  `pnpm install --frozen-lockfile` を実行すると、複数レプリカが同一ストアへ並行書き込みし、
  他レプリカが書き込み中のファイルを読もうとして
  `ERR_PNPM_ENOENT ... copyfile <store>/files/...` で失敗する
  （詳細な症状と復旧手順は [§8](#8-トラブルシュート-ランナーが動かないとき)）。
  ジョブをまたぐキャッシュが必要な場合は、ホスト共有ではなく
  `actions/setup-node` の `cache: pnpm`（ジョブ単位で完結する GitHub Actions 公式のキャッシュ
  機構）を使う。本リポジトリの `ci.yml` / `deploy.yml` の install ステップは既にこれを使っている。

---

## 3. 起動・常駐化

```sh
mkdir -p ~/actions-runner

# 起動（初回 or 手動）。deploy.replicas を honor して5台のレプリカが起動する。
docker compose -f ~/actions-runner/docker-compose.yml \
  --env-file ~/actions-runner/.env up -d

# 台数をアドホックに変えたいとき（compose の replicas を一時的に上書き）。
docker compose -f ~/actions-runner/docker-compose.yml \
  --env-file ~/actions-runner/.env up -d --scale runner=3

# ログ確認（全レプリカ分を集約表示）
docker compose -f ~/actions-runner/docker-compose.yml logs runner
```

**macOS ブート時の自動起動（launchd）**:

`~/Library/LaunchAgents/com.github.actions.runner.plist` を作成:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.github.actions.runner</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/local/bin/docker</string>
    <string>compose</string>
    <string>-f</string>
    <string>/Users/takahitokinouchi/actions-runner/docker-compose.yml</string>
    <string>--env-file</string>
    <string>/Users/takahitokinouchi/actions-runner/.env</string>
    <string>up</string>
    <string>-d</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
```

```sh
launchctl load ~/Library/LaunchAgents/com.github.actions.runner.plist
```

**運用ルール（必須）**:

- **PC のスリープを無効化**（`sudo pmset -a sleep 0 disksleep 0`）。
- **Docker Desktop をログイン時に自動起動** ON にする（System Settings → General → Login Items）。

---

## 4. アーキテクチャ上の注意

- `myoung34/github-runner:ubuntu-jammy` は `linux/amd64`。Apple Silicon 上では Rosetta 経由で動作する。
  ARM ネイティブで動かす場合は `ubuntu-jammy-arm64` タグが存在するか確認する。
- workflow 側に `container:` は不要（Docker ランナーコンテナが隔離層を担う）。
- `actions/setup-node` / `pnpm/action-setup` は Docker 内の Ubuntu 22.04 上で動作する。
- `sync-labels` / `sync-milestones` ワークフローも self-hosted ランナーを使う。

---

## 5. 疎通確認（受け入れ）

1. Settings → Actions → Runners に **5台のランナーが Online** 表示。
2. ダミー PR を1本作り、**PR トリガで全ジョブがセルフホストで緑**になる
   （複数ジョブが**並列**で拾われることを確認）。
3. `gitleaks` / `lychee`（link-check）/ `pnpm` が Docker ランナー内で動作する。
4. 履歴・ログ・PR コメントに PAT が残っていない。

---

## 6. 解除・ロールバック（可逆性の担保）

```sh
# コンテナ停止・削除
docker compose -f ~/actions-runner/docker-compose.yml down

# launchd 解除
launchctl unload ~/Library/LaunchAgents/com.github.actions.runner.plist

# GitHub 側のランナー登録は自動解除される（EPHEMERAL=true のため）
# 残存する場合は Settings → Actions → Runners から手動削除
```

- 解除後は `ci.yml` と `sync-*.yml` の `runs-on` を `ubuntu-latest` に戻せば GitHub ホストランナー運用へ復帰できる
  （public 化と違い**可逆**）。

---

## 7. 限界

- **PC 稼働中のみ** CI が回る（PC 停止＝CI 停止）。
- 既定 **5レプリカで最大5ジョブ並列**。1台の PC リソース（CPU/RAM）を各ジョブが分け合うため、
  重いジョブ（`pnpm install` / Playwright 等）が重なると遅くなる。台数は `deploy.replicas` /
  `--scale` で調整する。
- Free + private のままなのでネイティブのブランチ保護 / Ruleset は使えない（[ADR 0002](../decisions/0002-branch-protection-on-github-free.md)）。

---

## 8. トラブルシュート: ランナーが動かないとき

CI がいつまでも `Queued`（待機）のまま進まない・ジョブが拾われない場合、まず
ランナーが Online か、登録トークンが失効していないかを疑う。

### よくある原因: 認証トークンの失効

`~/actions-runner/.env` には登録用トークン（`gh` の OAuth トークンを利用している場合は
`GITHUB_TOKEN`）を記載している。**`gh auth login` で再ログインするとこのトークンは変わる**ため、
`.env` の値が古いままだとランナーが登録 API を呼べず Online にならない。

再ログイン後は `.env` を最新トークンで更新し、コンテナを入れ替える:

```sh
printf 'GITHUB_TOKEN=%s\n' "$(gh auth token)" > ~/actions-runner/.env \
  && docker compose -f ~/actions-runner/docker-compose.yml down \
  && docker compose -f ~/actions-runner/docker-compose.yml \
       --env-file ~/actions-runner/.env up -d
```

- `gh auth token` … 現在ログイン中のアカウントの有効なトークンを取得。
- `> ~/actions-runner/.env` … `.env` を最新トークンで上書き（**git 管理外**を維持。[`docs/ROE.md` §2](../ROE.md)）。
- `down` → `up -d` … 新トークンを読み込ませるためコンテナを再生成する。

### よくある原因: 共有 pnpm store のレプリカ間競合（push:main でのみ install が失敗する）

`deploy`/`ci` ジョブのログに次のようなエラーが出て `pnpm install --frozen-lockfile` が失敗し、
かつ **`push:main`（自動起動）でだけ発生し、`workflow_dispatch`（手動起動）では発生しない**場合は、
ランナーレプリカ間で共有された pnpm ストアの競合を疑う。

```text
ERR_PNPM_ENOENT  ENOENT: no such file or directory, copyfile '<store>/files/xx/xxxxx...-...' -> '...'
```

**根本原因**: `~/actions-runner/docker-compose.yml` がホスト共有の pnpm コンテンツアドレス指向
ストア（例: `/cache/pnpm-store`）を全レプリカへマウントしていると、`push:main` で起動する
`ci.yml`（3 ジョブ）と `deploy.yml`（1 ジョブ）が別々のレプリカ上で同時に
`pnpm install --frozen-lockfile` を実行し、同一ストアへ並行して読み書きする。片方のレプリカが
書き込み中のファイルをもう片方がコピーしようとして `ENOENT` になる。`workflow_dispatch` は
`deploy` ジョブ単体しか動かさず並行 install が発生しないため、この経路では再現しない
（[§0](#0-前提安全方針) / [§2](#2-docker-compose-設定) 参照）。

**復旧手順**（ホスト側 `~/actions-runner/docker-compose.yml` の修正が必要。本リポジトリ外の
運用者の PC 上での作業）:

1. `~/actions-runner/docker-compose.yml` からホスト共有の pnpm ストアを指す `volumes:` エントリ
   （例: `/cache/pnpm-store:...`）を削除する。
2. コンテナを再生成する:

   ```sh
   docker compose -f ~/actions-runner/docker-compose.yml down \
     && docker compose -f ~/actions-runner/docker-compose.yml \
          --env-file ~/actions-runner/.env up -d
   ```

3. `push:main` を3回連続で実行し、`ci.yml` / `deploy.yml` の install ステップがいずれも
   `ERR_PNPM_ENOENT` を出さず緑になることを確認する。

ジョブをまたぐ pnpm キャッシュ自体は、ホスト共有ストアを使わなくても
`actions/setup-node` の `cache: pnpm`（ジョブ単位・GitHub Actions 公式機構）で得られる。
本リポジトリの `ci.yml` / `deploy.yml` は既にこれを使っているため、削除後もキャッシュ効果は失われない。

### 切り分けチェックリスト

1. `docker compose -f ~/actions-runner/docker-compose.yml ps` でコンテナが起動しているか。
2. `docker compose -f ~/actions-runner/docker-compose.yml logs runner` に認証エラー
   （`401` / `403` / `token` 関連）が出ていないか。出ていれば上記のトークン更新を実施。
3. Settings → Actions → Runners でランナーが **Online** か（Offline ならトークン失効か PC 停止）。
4. workflow の `runs-on` ラベルと `.env` / compose の `LABELS` が一致しているか。
5. Docker Desktop / PC が起動しているか（[§7 限界](#7-限界) のとおり PC 稼働中のみ CI が回る）。

> トークンを更新しても解消しない場合は §6 でいったん解除し、`ci.yml` の `runs-on` を
> `ci.yml` と `sync-*.yml` の `runs-on` を `ubuntu-latest` に戻して GitHub ホストランナーへ一時退避できる（可逆）。
