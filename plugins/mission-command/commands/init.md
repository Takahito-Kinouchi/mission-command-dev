---
description: テンプレート導入直後のプロジェクト初期化(プレースホルダ置換〜初回 push まで)を対話的に実行する
---

# /mission-command:init

`mc-init` skill を呼び出し、その手順にそのまま従うこと。

1. `mc-init` skill を invoke する。
2. skill が定義する STEP 1〜7 を順に実行し、各ステップの追認ポイントでユーザーに確認を取ってから次へ進む。
3. 手順を独自に省略・並べ替え・先読みしない — 判断や具体的な手順は `mc-init` skill 本体の記述を正とする。
