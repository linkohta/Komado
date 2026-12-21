---
name: setup-project
description: テンプレートから作ったリポジトリを、このプロジェクト用に初期設定する。CLAUDE.md の TODO・README・CI・.gitignore を埋め、種類に合うオプションのルールを置く。
disable-model-invocation: true
argument-hint: "[プロジェクトの説明（任意）]"
---

# プロジェクトの初期設定

このリポジトリは ClaudeProjectTemplate から作られている。テンプレートのままの箇所を、このプロジェクト用に書き換える。

引数: $ARGUMENTS

## 手順

1. 次のことをユーザーに日本語で確認する。引数やリポジトリの中身から分かるものは聞かずに埋め、推測した値は「推測です」と添えて確認する。
   - 何を作るか、誰が使うか、主目的
   - 言語・フレームワーク・ランタイムとそのバージョン
   - 開発起動・ビルド・コミット前のチェック（lint・format・型チェック・テスト）のコマンド
   - 対象 OS（CI をどの OS で走らせるか）
   - デフォルトブランチ名（既定は `master`。`main` のリポジトリなら、そのまま `main` を使う）
   - オプションのルールを使う種類のプロジェクトか（`.claude/template-files.txt` の `option` 区分。今は Google Play で配信する Android アプリ）
2. `CLAUDE.md` の `<!-- TODO -->` をすべて埋め、テンプレートの説明コメントを消す。共通ルール（`.claude/rules/`）と同じことは書かない。
3. `README.md` を、テンプレートの使い方からこのプロジェクトの説明（概要・機能・セットアップ・使い方・ライセンス）に書き換える。
4. `.github/workflows/ci.yml` の `project-checks` ジョブに、手順 1 のチェックコマンドを入れる（言語のセットアップ用 action も足す）。対象 OS に合わせて `runs-on` を変える。Claude Code の設定の検査（`.github/workflows/claude-config.yml`）はテンプレートの管理ファイルなので書き換えない。
5. `.gitignore` の末尾の「プロジェクト固有」欄に、その言語・ツールの生成物（`node_modules/`、`target/`、`build/`、`__pycache__/` など）を足す。
6. 言語ごとに `.claude/settings.json` の `permissions.allow` へ、よく使う安全なコマンド（例: `Bash(npm run test *)`、`Bash(cargo test *)`）を足す。Windows で PowerShell ツールを使う人がいる場合に備え、同じコマンドを `PowerShell(npm run test *)` の形でも足す。
7. LICENSE がプロジェクトの方針と合っているかユーザーに確認する（テンプレートは Apache-2.0）。
8. 次のチェック項目を確かめる。
   - パッケージングの設定（electron-builder の `files`、`.npmignore`、`package.json` の `files`、Cargo の `include` / `exclude` など）がリポジトリ全体を含む方式なら、`.claude/`・`.github/`・`docs/`・`CLAUDE.md` を除外する。配布物に混ざるため。
   - CI が直接実行する起動スクリプト（`gradlew`・`mvnw` など）が、`git ls-files -s` で `100755` になっているか。`100644` なら `git update-index --chmod=+x <ファイル>` で付ける。Windows で作ると実行権限が落ち、CI が exit code 126 で失敗するため。
9. 手順 1 でオプションの種類に当てはまったら、`.claude/template-files.txt` の `option` 区分のうち、その種類の元（`.claude/optional/<種類>/`）にあるものを置き先へコピーする。中身は書き換えない。
   - Android アプリなら、`.claude/rules/android-release.md` に従って、`.gitignore` に署名鍵を足し、`build.gradle.kts` に署名の設定を入れ、CLAUDE.md の「コマンド」に `versionName`・`versionCode` の記載箇所を書く。
   - GitHub Secrets（Android なら `android-release.md` の「署名」の表）はユーザーが設定する。設定する名前と、Settings → Secrets and variables → Actions の URL（`https://github.com/<owner>/<repo>/settings/secrets/actions`）を伝える。
10. 変更を `chore/setup-project` ブランチでコミットし、`/create-pr` で PR を出す。

## 注意

- `.claude/template-files.txt` の `copy` 区分のファイル（`.claude/rules/` など）は書き換えない。テンプレートの更新（`/sync-template`）で上書きされるため、変えたいルールは CLAUDE.md の「プロジェクト固有のルール」に書く。
- `.claude/template-version` は作った時点のテンプレートの版なので、そのまま残す。
- テンプレート自体の改善点に気づいたら、このリポジトリではなく ClaudeProjectTemplate への提案としてユーザーに伝える。
