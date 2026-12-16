#Requires -Version 7.0
<#
.SYNOPSIS
  Validate CI pipeline YAML: GitHub Actions, AWS CodeBuild buildspecs and Azure Pipelines.
.DESCRIPTION
  Default files: .github/workflows/*.yml, **/buildspec*.yml, azure-pipelines*.yml, .pipelines/**/*.yml
.EXAMPLE
  pwsh scripts/Test-PipelineYaml.ps1 -ChangedOnly
  pwsh scripts/Test-PipelineYaml.ps1 -Path .github/workflows/backend.yml
#>
[CmdletBinding()]
param(
    [string[]]$Path = @(),
    [switch]$ChangedOnly,
    [string]$Base = 'origin/main',
    [switch]$Strict,
    [switch]$Help
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
Import-Module (Join-Path $PSScriptRoot 'lib/Common.psm1') -Force
Set-ValidationStrict $Strict.IsPresent

$pipelineRe = '(^|/)\.github/workflows/[^/]+\.ya?ml$|(^|/)buildspec[^/]*\.ya?ml$|(^|/)azure-pipelines[^/]*\.ya?ml$|(^|/)\.pipelines/.+\.ya?ml$'
$root = (Get-Location).Path
function Get-Rel([string]$p) { [IO.Path]::GetRelativePath($root, $p) -replace '\\', '/' }

$files = @()
if ($Path.Count -gt 0) {
    foreach ($p in $Path) {
        if (Test-Path $p -PathType Container) { $files += @(Get-ChildItem $p -Recurse -File -Include *.yml, *.yaml | Where-Object FullName -NotMatch 'node_modules' | ForEach-Object { Get-Rel $_.FullName }) }
        elseif (Test-Path $p -PathType Leaf) { $files += Get-Rel (Resolve-Path $p).Path }
        else { Write-Error "Path not found: $p" -ErrorAction Continue; exit 2 }
    }
}
else {
    $files = @(Get-ChildItem -Recurse -File -Force -Include *.yml, *.yaml | Where-Object { $_.FullName -notmatch '[\\/](node_modules|\.git)[\\/]' } |
        ForEach-Object { Get-Rel $_.FullName } | Where-Object { $_ -match $pipelineRe } | Sort-Object)
}
if ($ChangedOnly) { $changed = @(Get-ChangedFiles $Base); $files = @($files | Where-Object { $changed -contains $_ }) }
if ($files.Count -eq 0) { Write-Info 'No pipeline files to validate'; Write-Summary 'Pipeline validation'; Exit-Validation }

$keyRe = 'AKIA[0-9A-Z]{16}|(?i:aws_secret_access_key)\s*[:=]\s*["'']?[A-Za-z0-9/+=]{40}'
$parsed = ConvertFrom-YamlFiles $files
if (-not (Test-Tool 'helm')) { Write-ValidationWarning 'skipped: YAML parse check (helm not installed)' }
$haveActionlint = Test-Tool 'actionlint'

foreach ($f in $files) {
    $e0 = Get-ErrorCount; $w0 = Get-WarningCount
    $text = [IO.File]::ReadAllText((Join-Path $root $f))
    $name = Split-Path $f -Leaf
    $kind = if ($f -match '\.github/workflows/') { 'github' } elseif ($name -like 'buildspec*') { 'buildspec' } elseif ($name -like 'azure-pipelines*' -or $f -match '(^|/)\.pipelines/') { 'ado' } else { 'other' }

    if (Test-Crlf $f) { Write-ValidationError 'CRLF line endings (convert to LF)' $f }
    if ($parsed.Errors.ContainsKey($f)) { Write-ValidationError "YAML parse error: $($parsed.Errors[$f])" $f }
    if ($text -match $keyRe) { Write-ValidationError 'static AWS access key in file (use OIDC / a secret store)' $f }

    switch ($kind) {
        'github' {
            if ($haveActionlint) {
                $out = actionlint -no-color $f 2>&1 | Out-String
                if ($LASTEXITCODE -ne 0) { Write-ValidationError "actionlint: $((($out -split "`n") | Select-Object -First 5) -join ' ')" $f }
            }
            if ($text -notmatch '(?m)^permissions:') { Write-ValidationWarning 'no top-level permissions: block (default token is broad)' $f }
            if ($text -match 'configure-aws-credentials' -and $text -notmatch 'id-token:\s*write') {
                Write-ValidationError "configure-aws-credentials without 'id-token: write' (OIDC will fail)" $f
            }
            foreach ($m in [regex]::Matches($text, '(?m)uses:\s*(\S+@(main|master))\s*$')) { Write-ValidationWarning "action pinned to a branch: $($m.Groups[1].Value)" $f }
        }
        'buildspec' {
            if ($text -notmatch '(?m)^version:\s*0\.2') { Write-ValidationError "buildspec must declare 'version: 0.2'" $f }
            if ($text -notmatch '(?m)^phases:') { Write-ValidationError "buildspec has no 'phases:' section" $f }
        }
        'ado' {
            $dir = Split-Path (Join-Path $root $f) -Parent
            foreach ($m in [regex]::Matches($text, '(?m)^[\s-]*template:\s*["'']?([^\s"''#]+)')) {
                $t = $m.Groups[1].Value
                if ($t -match '\$\{\{') { continue }
                if ($t -match '@') { Write-ValidationWarning "cross-repo template not checked: $t" $f; continue }
                $cand = if ($t.StartsWith('/')) { Join-Path $root $t.TrimStart('/') } else { Join-Path $dir $t }
                if (-not (Test-Path $cand -PathType Leaf)) { Write-ValidationError "template not found: $t (looked for $(Get-Rel $cand))" $f }
            }
        }
    }
    $e = (Get-ErrorCount) - $e0; $w = (Get-WarningCount) - $w0
    if ($e -eq 0) { Write-Ok "$f ($kind)"; Add-Result $f 'pass' $e $w } else { Add-Result $f 'FAIL' $e $w }
}
if (-not $haveActionlint) { Write-Info 'actionlint not installed; GitHub Actions semantic checks skipped (https://github.com/rhysd/actionlint)' }
Write-Summary 'Pipeline validation'
Exit-Validation
