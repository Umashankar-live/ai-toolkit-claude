#Requires -Version 7.0
<#
.SYNOPSIS
  Point git at the repository's .githooks folder and mark the hook and bash scripts executable in git.
.DESCRIPTION
  On Windows the pre-commit hook runs through Git for Windows' bash, which is installed with Git.
#>
[CmdletBinding()]
param([switch]$Help)
$ErrorActionPreference = 'Stop'
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
$root = git rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0) { Write-Error 'Not inside a git repository' -ErrorAction Continue; exit 2 }
Push-Location $root
try {
    git config core.hooksPath .githooks
    $exec = @('.githooks/pre-commit') + @(Get-ChildItem scripts -Filter *.sh | ForEach-Object { "scripts/$($_.Name)" })
    $tracked = @(git ls-files -- @exec)
    if ($tracked.Count) { git update-index --chmod=+x -- @tracked }
    Write-Host 'Hooks installed: core.hooksPath=.githooks (bypass once with git commit --no-verify)'
}
finally { Pop-Location }
