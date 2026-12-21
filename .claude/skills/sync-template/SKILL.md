---
name: sync-template
description: ClaudeProjectTemplate の新しい版をこのリポジトリに取り込む。管理ファイルを更新し、取り込んだ版を記録して PR を作る。
disable-model-invocation: true
argument-hint: "[取り込む版（例: 1.2.0。省略すると最新）]"
---

# テンプレートの更新を取り込む

このリポジトリは ClaudeProjectTemplate（`masterlink193/ClaudeProjectTemplate`）から作られている、またはそれを取り込んでいる。
テンプレートの新しい版を取り込み、`.claude/template-version` を更新する。

引数: $ARGUMENTS

## 手順

1. 版を決める。
   - 今の版: `.claude/template-version`。無ければ v1.0.0 より前に取り込んだものとして扱い、「今の版の中身」の比較は飛ばす。
   - 取り込む版: 引数があればその版、無ければテンプレートの最新のタグ（`git ls-remote --tags https://github.com/masterlink193/ClaudeProjectTemplate.git 'v*'` の中で最も新しいもの）。
   - 今の版と同じなら、取り込むものは無いとユーザーに伝えて終わる。
2. 取り込む版（と、あれば今の版）のテンプレートを一時ディレクトリに取得する（`git clone --depth 1 --branch v<版> https://github.com/masterlink193/ClaudeProjectTemplate.git <一時ディレクトリ>`）。リポジトリの中には置かない。
3. テンプレートの `CHANGELOG.md` から、今の版より後・取り込む版までの項目を読み、ユーザーに要約して伝える。MAJOR の版をまたぐ場合は「移行手順」も示し、手順 4〜5 と合わせて行う。
4. 取り込む版の `.claude/template-files.txt` に従ってファイルを更新する。
   - `copy`: テンプレートのファイルで上書きする。このリポジトリで書き換えられていた場合（今の版のテンプレートと内容が違う場合）は、上書きする前に差分をユーザーに示し、残したい内容は CLAUDE.md の「プロジェクト固有のルール」に移す。
   - `merge`: 今の版から取り込む版までのテンプレート側の差分を、このリポジトリのファイルに当てる。プロジェクトで足した行（`settings.json` の許可、`.gitignore` の「プロジェクト固有」欄など）は消さない。今の版が分からないときは、取り込む版のテンプレートとの差分を示し、どれを取り込むかユーザーに確かめる。
   - `option`: 元は `copy` と同じく上書きする。置き先がこのリポジトリにあれば、それも新しい元で上書きする（置き先が無ければ置かない）。取り込む版で新しい種類が増えていて、このリポジトリが当てはまりそうなら、置くかをユーザーに確かめる。
   - 今の版の一覧にあって取り込む版の一覧に無いファイルは、テンプレートから消えたもの。消してよいかユーザーに確かめる。
5. `.claude/template-version` に取り込んだ版（`v` を付けない `1.2.0` の形）を書く。
6. `bash .github/scripts/check-claude-config.sh` と `bash .github/scripts/test-hooks.sh` を実行し、通ることを確かめる。
7. 取り込んだ版で CLAUDE.md のテンプレート（見出しや説明）が変わっていれば、このリポジトリの CLAUDE.md を合わせるかユーザーに確かめる。CLAUDE.md・README.md は管理ファイルではないので、黙って書き換えない。
8. `chore/sync-template-<版>` ブランチでコミットし、`/create-pr` で PR を作る。PR の説明には、取り込んだ版の範囲、CHANGELOG の要約、`copy` で上書きして消えたプロジェクト側の変更、`merge` で取り込まなかった差分を書く。

## 注意

- テンプレートを手元に取得できない（ネットワークや権限の問題）ときは、推測でファイルを書かずにユーザーに伝えて止まる。
- テンプレート自体の不具合や改善点に気づいたら、このリポジトリでは直さず、ClaudeProjectTemplate への提案としてユーザーに伝える。
