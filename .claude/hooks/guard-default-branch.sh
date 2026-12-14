#!/usr/bin/env bash
# デフォルトブランチ（main / master）への直接のコミット・push を止める PreToolUse フック。
# CLAUDE.md や .claude/rules/git.md に書くだけでは守られないことがあるため、settings.json の hooks で強制する。
#
# 使い方: guard-default-branch.sh commit|push
#   標準入力に Claude Code のフック入力（JSON）を受け取る。
#   止めるときは終了コード 2 で終わり、標準エラーの文面が Claude に返る。
#
# jq が無い環境（Windows の Git Bash など）でも動くよう、jq は必須にしていない。

set -u

mode="${1:-}"
input="$(cat)"

# 実行しようとしているコマンド文字列を取り出す。jq が無ければ JSON 全体を対象にする
# （判定は「コマンドにデフォルトブランチ名が含まれるか」だけなので、それで足りる）。
if command -v jq >/dev/null 2>&1; then
  cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null || printf '%s' "$input")"
else
  cmd="$input"
fi

# git リポジトリの外なら判定しない。
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# origin の HEAD からデフォルトブランチ名を求める。取れなければ main と master の両方を守る。
default_branch="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
if [ -n "$default_branch" ]; then
  protected="$default_branch"
else
  protected="main master"
fi

current_branch="$(git branch --show-current 2>/dev/null)"

block() {
  echo "ブロック: $1" >&2
  echo "作業用ブランチ（feature/・fix/・refactor/・docs/・chore/）を切ってから作業してください（.claude/rules/git.md）。" >&2
  exit 2
}

for branch in $protected; do
  case "$mode" in
    commit)
      if [ "$current_branch" = "$branch" ]; then
        block "デフォルトブランチ '$branch' に直接コミットしようとしています。"
      fi
      ;;
    push)
      # 現在のブランチがデフォルトブランチのまま push する場合。
      if [ "$current_branch" = "$branch" ]; then
        block "デフォルトブランチ '$branch' から push しようとしています。"
      fi
      # push 先としてデフォルトブランチを明示している場合（例: git push origin main / HEAD:main）。
      if printf '%s' "$cmd" | grep -Eq "git push.*[[:space:]:]${branch}([[:space:]\"']|\$)"; then
        block "デフォルトブランチ '$branch' へ push しようとしています。"
      fi
      ;;
  esac
done

exit 0
