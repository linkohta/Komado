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

1. 最新のリリースタグを調べる（`git describe --tags --abbrev=0`）。タグが無ければ初回リリースとしてユーザーにバージョンを確認する。今のバージョンが 3 つの数字になっていなければ、この機会に直す。
2. `git log --first-parent --oneline <前回のタグ>..<デフォルトブランチ>` で、前回のリリース以降にマージされた PR を一覧にする。
3. 各 PR の中身を見て MAJOR / MINOR / PATCH / 上げない に分類する。今のバージョンが `0.y.z` なら、上げ幅は `versioning.md` の 1.0.0 より前の決まりに従う。ブランチ名の prefix は目安にとどめ、中身で決める。迷ったら大きい方にする。
   - すべて「上げない」ならリリースしない旨をユーザーに伝えて止まる。
4. 分類と上げ幅をユーザーに示し、承認を得る。
5. デフォルトブランチから `chore/release-<バージョン>` を切り、バージョンの記載（`package.json`、`Cargo.toml`、`pyproject.toml`、`build.gradle.kts` など。CLAUDE.md の記載に従う）だけを書き換える。増え続ける番号（Android の `versionCode` など）があれば、それも必ず増やす。バージョン以外の変更は混ぜない。
6. PR の説明に、前回のリリース以降の PR を区分ごとに並べ、その上げ幅にした理由を書いて PR を作る（`/create-pr`）。`.claude/rules/` にリリースのチェックリストがあれば（Android の `android-release.md` など）、それも PR の説明に入れる。
7. マージされたら、デフォルトブランチのマージコミットにタグ `v<バージョン>` を付け、GitHub Releases にリリースを作る。リリースノートは手順 6 の区分ごとの PR の一覧にする。
   - タグを push できる環境では、`git tag -a v<バージョン> -m "v<バージョン>" <マージコミット>` と `git push origin v<バージョン>` でタグを付け、`gh release create v<バージョン> --verify-tag --title v<バージョン> --notes-file <リリースノート>` でリリースを作る。
   - タグを push できない環境（push できるブランチが決められているリモート環境など）では、git のコマンドを渡さず、GitHub の「新しいリリース」画面の URL をユーザーに渡して「Publish release」を押してもらう。タグは公開したときに GitHub が作る。ユーザーの端末のシェル（`&&` が使えない等）や push の権限に左右されないため。
     - URL: `https://github.com/<owner>/<repo>/releases/new?tag=v<バージョン>&target=<デフォルトブランチ>&title=v<バージョン>&body=<URL エンコードしたリリースノート>`
     - `target` にはブランチ名を渡すので、ブランチの先頭がバージョンを上げたマージコミットであることを確かめ、ほかの PR をマージする前に公開してもらうよう伝える。
     - リリースノートが長くて URL が開けない場合に備え、同じ本文もファイルなどで渡す。
8. タグでリリース用のワークフローが動くプロジェクトなら、その結果（成果物がリリースに付いたか）を確認する。
9. 結果（タグ・リリースの URL）をユーザーに伝える。`.claude/rules/` にストアなどへの配信の手順があれば（Android の `android-release.md` の「Play への配信」など）、その手順と必要なもの（ストアに出すリリースノートなど）もあわせて渡す。
