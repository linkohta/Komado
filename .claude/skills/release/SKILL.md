---
name: release
description: 前回のリリース以降にマージされた PR から SemVer の上げ幅を決め、リリース用の PR とタグを作る。ユーザーの指示があったときだけ使う。
disable-model-invocation: true
argument-hint: "[バージョン（任意。省略時は上げ幅を判定する）]"
---

# リリース

方針は `.claude/rules/versioning.md` に従う。

引数: $ARGUMENTS

## 手順

1. 最新のリリースタグを調べる（`git describe --tags --abbrev=0`）。タグが無ければ初回リリースとしてユーザーにバージョンを確認する。
2. `git log --first-parent --oneline <前回のタグ>..<デフォルトブランチ>` で、前回のリリース以降にマージされた PR を一覧にする。
3. 各 PR の中身を見て MAJOR / MINOR / PATCH / 上げない に分類する。ブランチ名の prefix は目安にとどめ、中身で決める。迷ったら大きい方にする。
   - すべて「上げない」ならリリースしない旨をユーザーに伝えて止まる。
4. 分類と上げ幅をユーザーに示し、承認を得る。
5. デフォルトブランチから `chore/release-<バージョン>` を切り、バージョンの記載（`package.json`、`Cargo.toml`、`pyproject.toml`、`build.gradle.kts` など。CLAUDE.md の記載に従う）だけを書き換える。バージョン以外の変更は混ぜない。
6. PR の説明に、前回のリリース以降の PR を区分ごとに並べ、その上げ幅にした理由を書いて PR を作る（`/create-pr`）。
7. マージされたら、デフォルトブランチのマージコミットに注釈付きタグを付けて push する。
   - `git tag -a v<バージョン> -m "v<バージョン>" <マージコミット>`
   - `git push origin v<バージョン>`
8. タグでリリース用のワークフローが動くプロジェクトなら、その結果を確認してユーザーに伝える。
