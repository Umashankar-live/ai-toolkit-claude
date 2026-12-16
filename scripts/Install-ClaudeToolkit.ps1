#Requires -Version 7
<#
.SYNOPSIS
  Copy the Claude Code DevOps toolkit into a project repository.
.DESCRIPTION
  Copies CLAUDE.md, .mcp.json, .claude/ (agents, skills, commands, rules, hooks, settings), scripts/, templates/ and
  .githooks/ into the target repository. Existing files are never overwritten unless -Force is given: a different
  existing file is reported as SKIP. An existing, different CLAUDE.md is kept and the toolkit version is written as
  CLAUDE.devops.md instead. Run with -DryRun first to see what would happen.
  Exit codes: 0 done, 1 error, 2 usage error.
.EXAMPLE
  pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project -DryRun
  pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project
#>
[CmdletBinding()]
param(
  [string]$Target,
  [switch]$Force,
  [switch]$DryRun,
  [switch]$WithDocs,
  [switch]$Help
)
$ErrorActionPreference = 'Stop'

if ($Help -or -not $Target) {
  Get-Help $PSCommandPath -Detailed | Out-String | Write-Host
  exit ($Help ? 0 : 2)
}

$Source = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $Target -PathType Container)) { Write-Error "Target folder not found: $Target"; exit 2 }
$Target = (Resolve-Path $Target).Path
if ($Target -eq $Source) { Write-Error 'Target is the toolkit folder itself.'; exit 2 }
if (-not (Test-Path (Join-Path $Target '.git'))) { Write-Warning "$Target is not the root of a git repository. Continuing." }

$items = @('CLAUDE.md', '.mcp.json', '.claude', 'scripts', 'templates', '.githooks', '.gitattributes')
$exclude = @('.claude/settings.local.json')

$files = foreach ($item in $items) {
  $path = Join-Path $Source $item
  if (Test-Path $path -PathType Leaf) { Get-Item $path }
  elseif (Test-Path $path) { Get-ChildItem $path -Recurse -File -Force }
}
if ($WithDocs) {
  $files = @($files) + @(Get-ChildItem (Join-Path $Source 'docs') -Recurse -File)
}

$counts = [ordered]@{ ADD = 0; SAME = 0; SKIP = 0; OVERWRITE = 0 }
foreach ($f in $files) {
  $rel = [IO.Path]::GetRelativePath($Source, $f.FullName).Replace('\', '/')
  if ($exclude -contains $rel) { continue }
  $destRel = $WithDocs -and $rel.StartsWith('docs/') ? "docs/ai-toolkit-claude/$($rel.Substring(5))" : $rel
  $dest = Join-Path $Target $destRel
  $action = 'ADD'
  if (Test-Path $dest) {
    if ((Get-FileHash $dest).Hash -eq (Get-FileHash $f.FullName).Hash) { $action = 'SAME' }
    elseif ($Force) { $action = 'OVERWRITE' }
    elseif ($rel -eq 'CLAUDE.md') {
      $destRel = 'CLAUDE.devops.md'; $dest = Join-Path $Target $destRel; $action = 'ADD'
      if (Test-Path $dest) { $action = (Get-FileHash $dest).Hash -eq (Get-FileHash $f.FullName).Hash ? 'SAME' : 'SKIP' }
      Write-Host "NOTE  CLAUDE.md exists. Toolkit version goes to CLAUDE.devops.md - add the line '@CLAUDE.devops.md' to your CLAUDE.md."
    }
    else { $action = 'SKIP' }
  }
  $counts[$action]++
  if ($action -in 'SKIP', 'OVERWRITE' -or $DryRun) { Write-Host ('{0,-9} {1}' -f $action, $destRel) }
  if (-not $DryRun -and $action -in 'ADD', 'OVERWRITE') {
    New-Item -ItemType Directory -Force (Split-Path -Parent $dest) | Out-Null
    Copy-Item $f.FullName $dest -Force
  }
}

$gitignore = Join-Path $Target '.gitignore'
$line = '.claude/settings.local.json'
if (-not ((Test-Path $gitignore) -and (Select-String -Path $gitignore -SimpleMatch $line -Quiet))) {
  Write-Host "GITIGNORE add $line"
  if (-not $DryRun) { Add-Content -Path $gitignore -Value "`n# Claude Code personal settings`n$line" }
}

Write-Host ''
Write-Host ("{0}: {1}" -f ($DryRun ? 'Dry run (nothing written)' : 'Done'), (($counts.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '))
if ($counts.SKIP -gt 0) {
  Write-Host 'SKIP = a different file already exists. Merge it by hand, or rerun with -Force to overwrite.'
  Write-Host '       For .mcp.json and .claude/settings.json, merge the entries rather than overwriting.'
}
Write-Host ''
Write-Host 'Next steps (in the target repository):'
Write-Host '  1. Copy .claude/settings.local.example.json to .claude/settings.local.json and fill in your values'
Write-Host '  2. pwsh scripts/Test-ClaudeSetup.ps1'
Write-Host '  3. claude   ->  trust the folder, approve the MCP servers, then run /agents and /mcp'
Write-Host '  4. Review the changes with git status and commit them through a pull request'
exit 0
