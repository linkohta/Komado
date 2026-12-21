#!/usr/bin/env bash
# Claude Code の設定ファイルが壊れていないかを確かめる。
# 壊れた settings.json や frontmatter の無いスキルは Claude Code に黙って無視されることがあり、
# ルールが効いていないことに気づきにくいため、CI で検査する。
#
# 使い方: bash .github/scripts/check-claude-config.sh（リポジトリのルートで実行）

set -euo pipefail

status=0
# settings.json が JSON として読めたときだけ 1 にし、中身を見る後続の検査の条件にする。
settings_valid=0

fail() {
  echo "NG: $1" >&2
  status=1
}

# settings.json は JSON として読めること（settings.local.json は個人用なので対象外）。
for file in .claude/settings.json .mcp.json; do
  if [ -f "$file" ]; then
    if jq empty "$file" >/dev/null 2>&1; then
      echo "OK: $file"
      [ "$file" = .claude/settings.json ] && settings_valid=1
    else
      fail "$file が JSON として読めません"
    fi
  fi
done

# frontmatter の指定キーがあるかを調べる。最初の行が --- で、次の --- までの間に「キー:」があること。
has_frontmatter_key() {
  local file="$1" key="$2"
  awk -v key="$key" '
    NR == 1 { if ($0 != "---") exit 1; next }
    $0 == "---" { exit found ? 0 : 1 }
    $0 ~ "^" key ":" { found = 1 }
    END { if (NR < 2) exit 1 }
  ' "$file"
}

# スキルとサブエージェントには name と description が要る。
shopt -s nullglob
for file in .claude/skills/*/SKILL.md .claude/agents/*.md; do
  for key in name description; do
    if ! has_frontmatter_key "$file" "$key"; then
      fail "$file の frontmatter に $key がありません"
    fi
  done
  echo "OK: $file"
done

# スキルの name はフォルダ名と一致させる（/コマンド名がずれないように）。
for file in .claude/skills/*/SKILL.md; do
  dir="$(basename "$(dirname "$file")")"
  name="$(awk 'NR > 1 && /^name:/ { sub(/^name:[[:space:]]*/, ""); print; exit }' "$file")"
  if [ "$name" != "$dir" ]; then
    fail "$file の name（$name）がフォルダ名（$dir）と一致しません"
  fi
done

# .env.* の読み取りを禁止しているなら、サンプルの .env.example は読めるように除外していること。
# Claude Code の deny は allow より先に評価されるので、allow に足しても読めるようにはならない。
# deny の中で .env.* より後ろに gitignore の否定パターン（!.env.example）を置く必要がある。
if [ "$settings_valid" = 1 ]; then
  if ! jq -e '
    (.permissions.deny // []) as $deny
    | ([$deny | to_entries[] | select(.value | test("^Read\\(.*\\.env\\.\\*\\)$")) | .key] | max) as $last
    | $last == null
      or ([$deny | to_entries[] | select(.value == "Read(!.env.example)") | .key] | max // -1) > $last
  ' .claude/settings.json >/dev/null; then
    fail "settings.json の deny で .env.example まで読めなくなっています（.env.* の後ろに Read(!.env.example) を置く）"
  else
    echo "OK: .env.example は deny の対象外"
  fi
fi

# settings.json のフックが参照するスクリプトが存在すること。
# PowerShell 版のフックは exec form（command に powershell.exe、args にスクリプトのパス）なので args も見る。
if [ "$settings_valid" = 1 ]; then
  while IFS= read -r script; do
    path="${script#\$\{CLAUDE_PROJECT_DIR\}/}"
    if [ ! -f "$path" ]; then
      fail "settings.json のフックが参照する $path がありません"
    fi
  done < <(jq -r '.. | objects | select(has("command")) | .command, (.args // [])[]' .claude/settings.json \
    | grep -oE '\$\{CLAUDE_PROJECT_DIR\}/[^" ]+' || true)
fi

# テンプレートの管理ファイルの一覧（template-files.txt）の copy 区分のファイルと option 区分の元がそろっていること。
# 取り込みや /sync-template で漏れたファイルがあると、そのルールやフックが黙って効かなくなるため。
# option 区分の置き先は、置いてあれば元と同じ内容であること（元だけ更新して置き先が古いまま残るのを防ぐ）。
if [ -f .claude/template-files.txt ]; then
  list_ok=1
  # 最後の行に改行が無くても読み落とさないよう、read が失敗しても kind が読めていれば続ける。
  while read -r kind path dest _ || [ -n "${kind:-}" ]; do
    # Windows で CRLF になっていても読めるようにする。
    kind="${kind%$'\r'}"
    path="${path%$'\r'}"
    dest="${dest%$'\r'}"
    case "$kind" in '' | '#'*) continue ;; esac
    if [ "$kind" != copy ] && [ "$kind" != merge ] && [ "$kind" != option ]; then
      fail ".claude/template-files.txt の区分 $kind は copy・merge・option のどれかにしてください"
      list_ok=0
    elif [ "$kind" = option ] && [ -z "$dest" ]; then
      fail ".claude/template-files.txt の option $path に置き先がありません"
      list_ok=0
    elif [ "$kind" != merge ] && [ ! -f "$path" ]; then
      fail ".claude/template-files.txt の $path がありません"
      list_ok=0
    elif [ "$kind" = option ] && [ -f "$dest" ] && ! cmp -s "$path" "$dest"; then
      fail "$dest が $path と違います（$path からコピーし直してください）"
      list_ok=0
    fi
  done < .claude/template-files.txt
  [ "$list_ok" = 1 ] && echo "OK: .claude/template-files.txt"
fi

# 取り込んだテンプレートの版（template-version）は「1.2.0」の形であること。/sync-template が差分の起点に使う。
if [ -f .claude/template-version ]; then
  version="$(tr -d '\r\n' < .claude/template-version)"
  if [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "OK: .claude/template-version（$version）"
  else
    fail ".claude/template-version（$version）は 1.2.0 の形で書いてください"
  fi
fi

# CI が直接実行する起動スクリプト（gradlew・mvnw）に実行権限があること。
# Windows で作ったリポジトリでは 100644 でコミットされやすく、CI が exit code 126 で落ちるため。
while read -r mode _ _ path; do
  if [ "$mode" != 100755 ]; then
    fail "$path に実行権限がありません（git update-index --chmod=+x $path）"
  fi
done < <(git ls-files -s | awk '{ n = split($4, p, "/"); if (p[n] == "gradlew" || p[n] == "mvnw") print }')

exit "$status"
