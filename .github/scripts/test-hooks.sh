#!/usr/bin/env bash
# .claude/hooks/ のフックを、bash 版と PowerShell 版の両方に同じケースを与えて検査する。
# 2 つの実装の判定がずれると、OS やシェルによってデフォルトブランチを守れたり守れなかったりするため。
#
# 使い方: bash .github/scripts/test-hooks.sh（リポジトリのルートで実行）
#   PowerShell（pwsh または powershell.exe）が無い環境では PowerShell 版を飛ばし、その旨を表示する。
#   git の操作はテストごとに作る一時ディレクトリの中だけで行い、終了時に消す。

set -euo pipefail

repo_root="$(pwd)"
hooks_dir="$repo_root/.claude/hooks"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

failures=0

# 検査する実装の一覧。PowerShell は Windows PowerShell（powershell.exe）より pwsh を優先する。
impls=(bash)
if command -v pwsh >/dev/null 2>&1; then
  impls+=(pwsh)
elif command -v powershell.exe >/dev/null 2>&1; then
  impls+=(powershell.exe)
else
  echo "SKIP: PowerShell が無いため PowerShell 版のフックは検査しません"
fi

# run_hook <実装> <モード>: 標準入力をそのままフックに渡す。
# PowerShell は Windows の既定の実行ポリシーでも動くよう、settings.json と同じく -ExecutionPolicy Bypass で起動する。
run_hook() {
  case "$1" in
    bash) bash "$hooks_dir/guard-default-branch.sh" "$2" ;;
    *) "$1" -NoProfile -ExecutionPolicy Bypass -File "$hooks_dir/guard-default-branch.ps1" "$2" ;;
  esac
}

# check <実装> <期待する終了コード> <実際の終了コード> <説明>
check() {
  if [ "$3" -eq "$2" ]; then
    echo "OK [$1] $4"
  else
    echo "NG [$1] $4: 終了コード $3（期待 $2）" >&2
    failures=$((failures + 1))
  fi
}

# 一時リポジトリを作る。$1 は origin の HEAD に設定するブランチ名（空なら設定しない）。
make_repo() {
  local dir="$1" origin_head="$2"
  rm -rf "$dir"
  git init -q -b main "$dir"
  git -C "$dir" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m init
  if [ -n "$origin_head" ]; then
    git -C "$dir" update-ref "refs/remotes/origin/$origin_head" HEAD
    git -C "$dir" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$origin_head"
  fi
}

# expect <期待する終了コード> <説明> <モード> <ブランチ> <コマンド>
expect() {
  local want="$1" desc="$2" mode="$3" branch="$4" command="$5"
  git -C "$work/repo" switch -q -C "$branch"
  local json
  json="$(jq -cn --arg c "$command" '{tool_name: "Bash", tool_input: {command: $c}}')"
  local impl got
  for impl in "${impls[@]}"; do
    set +e
    (cd "$work/repo" && printf '%s' "$json" | run_hook "$impl" "$mode" >/dev/null 2>&1)
    got=$?
    set -e
    check "$impl" "$want" "$got" "$desc"
  done
}

make_repo "$work/repo" main
expect 2 "main でのコミットを止める" commit main "git commit -m x"
expect 0 "作業用ブランチでのコミットは通す" commit feature/x "git commit -m x"
expect 2 "main からの push を止める" push main "git push"
expect 2 "push 先に main を指定したら止める" push feature/x "git push origin main"
expect 2 "push 先に HEAD:main を指定したら止める" push feature/x "git push origin HEAD:main"
expect 0 "作業用ブランチの push は通す" push feature/x "git push -u origin feature/x"
expect 0 "名前に main を含むだけのブランチは通す" push feature/main-menu "git push -u origin feature/main-menu"

# origin の HEAD が無いときは main と master の両方を守る。
make_repo "$work/repo" ""
expect 2 "origin の HEAD が無いとき master でのコミットを止める" commit master "git commit -m x"
expect 2 "origin の HEAD が無いとき master への push を止める" push feature/x "git push origin master"

# git リポジトリの外では判定しない。
mkdir -p "$work/outside"
for impl in "${impls[@]}"; do
  set +e
  (cd "$work/outside" && printf '{}' | GIT_CEILING_DIRECTORIES="$work" run_hook "$impl" commit >/dev/null 2>&1)
  got=$?
  set -e
  check "$impl" 0 "$got" "git リポジトリの外では判定しない"
done

if [ "$failures" -gt 0 ]; then
  echo "$failures 件失敗しました" >&2
  exit 1
fi
