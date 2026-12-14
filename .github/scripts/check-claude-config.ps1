# Claude Code の設定ファイルが壊れていないかを確かめる（PowerShell 版）。
# check-claude-config.sh と同じ検査を、jq や Git Bash の無い Windows でも手元で実行できるように持つ。
# 検査を足すときは両方のファイルを揃えて直す（CI で両方を実行している）。
#
# 使い方: powershell -NoProfile -ExecutionPolicy Bypass -File .github/scripts/check-claude-config.ps1
#   （リポジトリのルートで実行。pwsh でも動く）
#
# Windows PowerShell 5.1 で日本語が化けないよう、このファイルは BOM 付き UTF-8 で保存する。

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$script:status = 0

function Write-Fail {
  param([string]$Message)
  [Console]::Error.WriteLine("NG: $Message")
  $script:status = 1
}

# ファイルを UTF-8 として読む。Windows PowerShell 5.1 の Get-Content は既定で ANSI として読むため明示する。
function Read-Utf8 {
  param([string]$Path)
  return [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $Path).Path, [System.Text.Encoding]::UTF8)
}

# settings.json は JSON として読めること（settings.local.json は個人用なので対象外）。
$settings = $null
foreach ($file in @('.claude/settings.json', '.mcp.json')) {
  if (Test-Path -LiteralPath $file -PathType Leaf) {
    try {
      $parsed = (Read-Utf8 $file) | ConvertFrom-Json
      if ($file -eq '.claude/settings.json') { $settings = $parsed }
      Write-Output "OK: $file"
    } catch {
      Write-Fail "$file が JSON として読めません"
    }
  }
}

# frontmatter の指定キーを集める。最初の行が --- で、次の --- までの間にある「キー:」の一覧を返す。
# 閉じの --- が無ければ frontmatter が無いものとして空を返す。
function Get-FrontmatterKey {
  param([string]$Path)
  $lines = (Read-Utf8 $Path) -split "\r?\n"
  if ($lines.Count -lt 2 -or $lines[0] -ne '---') { return @() }
  $keys = @()
  for ($i = 1; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -eq '---') { return $keys }
    if ($lines[$i] -match '^([^:\s]+):') { $keys += $Matches[1] }
  }
  return @()
}

# スキルとサブエージェントには name と description が要る。
$skillFiles = @(Get-ChildItem -Path '.claude/skills/*/SKILL.md' -ErrorAction SilentlyContinue)
$agentFiles = @(Get-ChildItem -Path '.claude/agents/*.md' -ErrorAction SilentlyContinue)
foreach ($item in ($skillFiles + $agentFiles)) {
  $relative = Resolve-Path -LiteralPath $item.FullName -Relative
  $keys = Get-FrontmatterKey $item.FullName
  foreach ($key in @('name', 'description')) {
    if ($keys -notcontains $key) {
      Write-Fail "$relative の frontmatter に $key がありません"
    }
  }
  Write-Output "OK: $relative"
}

# スキルの name はフォルダ名と一致させる（/コマンド名がずれないように）。
foreach ($item in $skillFiles) {
  $dir = $item.Directory.Name
  $name = ''
  foreach ($line in ((Read-Utf8 $item.FullName) -split "\r?\n" | Select-Object -Skip 1)) {
    if ($line -match '^name:\s*(.*)$') { $name = $Matches[1].Trim(); break }
  }
  if ($name -ne $dir) {
    $relative = Resolve-Path -LiteralPath $item.FullName -Relative
    Write-Fail "$relative の name（$name）がフォルダ名（$dir）と一致しません"
  }
}

# .env.* の読み取りを禁止しているなら、サンプルの .env.example は読めるように除外していること。
# Claude Code の deny は allow より先に評価されるので、allow に足しても読めるようにはならない。
# deny の中で .env.* より後ろに gitignore の否定パターン（!.env.example）を置く必要がある。
if ($null -ne $settings) {
  $deny = @()
  if ($null -ne $settings.permissions -and $null -ne $settings.permissions.deny) {
    $deny = @($settings.permissions.deny)
  }
  $lastEnvRule = -1
  $lastCarveOut = -1
  for ($i = 0; $i -lt $deny.Count; $i++) {
    if ($deny[$i] -match '^Read\(.*\.env\.\*\)$') { $lastEnvRule = $i }
    if ($deny[$i] -eq 'Read(!.env.example)') { $lastCarveOut = $i }
  }
  if ($lastEnvRule -ge 0 -and $lastCarveOut -le $lastEnvRule) {
    Write-Fail 'settings.json の deny で .env.example まで読めなくなっています（.env.* の後ろに Read(!.env.example) を置く）'
  } else {
    Write-Output 'OK: .env.example は deny の対象外'
  }
}

# settings.json のフックが参照するスクリプトが存在すること。
# PowerShell 版のフックは exec form（command に powershell.exe、args にスクリプトのパス）なので args も見る。
function Get-HookCommandText {
  param($Node)
  if ($Node -is [System.Array]) {
    foreach ($child in $Node) { Get-HookCommandText $child }
  } elseif ($Node -is [System.Management.Automation.PSCustomObject]) {
    $names = @($Node.PSObject.Properties.Name)
    if ($names -contains 'command') {
      [string]$Node.command
      if ($names -contains 'args') { foreach ($arg in @($Node.args)) { [string]$arg } }
    }
    foreach ($property in $Node.PSObject.Properties) { Get-HookCommandText $property.Value }
  }
}

if ($null -ne $settings) {
  foreach ($text in @(Get-HookCommandText $settings)) {
    foreach ($match in [regex]::Matches($text, '\$\{CLAUDE_PROJECT_DIR\}/[^" ]+')) {
      $path = $match.Value.Substring('${CLAUDE_PROJECT_DIR}/'.Length)
      if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Fail "settings.json のフックが参照する $path がありません"
      }
    }
  }
}

exit $script:status
