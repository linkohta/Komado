# デフォルトブランチ（main / master）への直接のコミット・push を止める PreToolUse フック（PowerShell 版）。
# guard-default-branch.sh と同じ判定を、Git Bash の無い Windows で PowerShell ツールを使うときのために持つ。
# 判定を変えるときは両方のファイルを揃えて直す（.github/scripts/test-hooks.sh で両方を同じケースで検査している）。
#
# 使い方: powershell.exe -NoProfile -ExecutionPolicy Bypass -File guard-default-branch.ps1 commit|push
#   標準入力に Claude Code のフック入力（JSON）を受け取る。
#   止めるときは終了コード 2 で終わり、標準エラーの文面が Claude に返る。
#
# Windows PowerShell 5.1 は BOM の無い UTF-8 のスクリプトを ANSI（日本語環境では CP932）として読み、
# 日本語の文字列が化けるため、このファイルは BOM 付き UTF-8 で保存する。

param(
  [string]$Mode = ''
)

$ErrorActionPreference = 'Stop'

# 標準入力・標準エラーを UTF-8 にする。既定のコンソールのコードページのままだと、
# Claude に返す日本語のメッセージやコマンド中の日本語が化ける。
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$inputJson = [Console]::In.ReadToEnd()

# 実行しようとしているコマンド文字列を取り出す。JSON として読めなければ入力全体を対象にする
# （判定は「コマンドにデフォルトブランチ名が含まれるか」だけなので、それで足りる）。
$cmd = $inputJson
try {
  $parsed = $inputJson | ConvertFrom-Json
  if ($null -ne $parsed.tool_input -and $null -ne $parsed.tool_input.command) {
    $cmd = [string]$parsed.tool_input.command
  }
} catch {
  $cmd = $inputJson
}

function Invoke-Git {
  param([string[]]$GitArgs)
  # git が無い・リポジトリの外などで失敗しても、例外にせず空文字を返す（呼び出し側で判定する）。
  # Windows PowerShell 5.1 は ErrorActionPreference が Stop のまま外部コマンドの標準エラーを
  # リダイレクトすると例外にするため、この関数の中だけ Continue に戻す。
  $ErrorActionPreference = 'Continue'
  $output = & git @GitArgs 2>$null
  if ($LASTEXITCODE -ne 0) { return '' }
  return ([string]($output -join "`n")).Trim()
}

# git が無い、または git リポジトリの外なら判定しない。
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { exit 0 }
if ((Invoke-Git @('rev-parse', '--is-inside-work-tree')) -ne 'true') { exit 0 }

# origin の HEAD からデフォルトブランチ名を求める。取れなければ main と master の両方を守る。
$defaultBranch = (Invoke-Git @('symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD')) -replace '^origin/', ''
if ($defaultBranch) {
  $protected = @($defaultBranch)
} else {
  $protected = @('main', 'master')
}

$currentBranch = Invoke-Git @('branch', '--show-current')

function Exit-WithBlock {
  param([string]$Reason)
  [Console]::Error.WriteLine("ブロック: $Reason")
  [Console]::Error.WriteLine('作業用ブランチ（feature/・fix/・refactor/・docs/・chore/）を切ってから作業してください（.claude/rules/git.md）。')
  exit 2
}

foreach ($branch in $protected) {
  switch ($Mode) {
    'commit' {
      if ($currentBranch -eq $branch) {
        Exit-WithBlock "デフォルトブランチ '$branch' に直接コミットしようとしています。"
      }
    }
    'push' {
      # 現在のブランチがデフォルトブランチのまま push する場合。
      if ($currentBranch -eq $branch) {
        Exit-WithBlock "デフォルトブランチ '$branch' から push しようとしています。"
      }
      # push 先としてデフォルトブランチを明示している場合（例: git push origin main / HEAD:main）。
      $pattern = 'git push.*[\s:]' + [regex]::Escape($branch) + '([\s"'']|$)'
      if ($cmd -match $pattern) {
        Exit-WithBlock "デフォルトブランチ '$branch' へ push しようとしています。"
      }
    }
  }
}

exit 0
