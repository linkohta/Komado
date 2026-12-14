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

exit "$status"
