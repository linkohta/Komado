---
name: create-pr
description: 現在の変更をチェックしてからコミットし、作業用ブランチを push して PR を作る。
disable-model-invocation: true
argument-hint: "[PR の目的（任意）]"
---

# PR を作る

引数: $ARGUMENTS

## 手順

1. `git status` と `git branch --show-current` で状況を確かめる。
   - デフォルトブランチにいる場合は、変更の内容に合った prefix（`feature/`・`fix/`・`refactor/`・`docs/`・`chore/`）で作業用ブランチを切る。実行環境がブランチ名を決めている場合はそれに従い、手順 6 で PR の説明の「備考」に本来の prefix を書く。
   - 起点がデフォルトブランチの最新でなければ、ユーザーに確認する（`.claude/rules/git.md`）。
2. CLAUDE.md の「コマンド」にあるコミット前のチェックをすべて実行する（テストの仕組みが無いプロジェクトでは、そこに書いてあるビルドなどの検証）。失敗したら直し、直せないものはユーザーに報告して止まる。
3. 変更を意味のある単位に分けてコミットする。リファクタリングと挙動の変更、整形だけの変更は別のコミットにする。メッセージは日本語で、1 行目に要約、本文に理由を書く。
4. 機能を追加・変更・削除した場合は、README.md と CLAUDE.md を同じ PR で更新したか確かめる（`.claude/rules/docs.md`）。
5. `git push -u origin <ブランチ名>` で push する。
6. `.github/pull_request_template.md` の見出しに沿って説明を書き、`gh pr create` で PR を作る。ベースはデフォルトブランチ。
7. PR の URL をユーザーに伝える。手で確認が必要な項目があれば、その一覧も添える。
