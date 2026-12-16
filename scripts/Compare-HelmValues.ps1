#Requires -Version 7.0
<#
.SYNOPSIS
  Report Helm values keys present in some environment files (values-<env>.yaml) but missing from others.
.EXAMPLE
  pwsh scripts/Compare-HelmValues.ps1 -Chart backend -FailOnDrift
#>
[CmdletBinding()]
param(
    [string]$ChartsDir = 'deploy/helm',
    [string]$Chart,
    [string[]]$Envs,
    [switch]$FailOnDrift,
    [switch]$Strict,
    [switch]$Help
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
Import-Module (Join-Path $PSScriptRoot 'lib/Common.psm1') -Force
Set-ValidationStrict $Strict.IsPresent

if (-not (Assert-Tool 'helm' 'https://helm.sh/docs/intro/install/')) { Write-Summary 'Values parity'; Exit-Validation }
if (-not (Test-Path $ChartsDir)) { Write-Error "Charts dir not found: $ChartsDir" -ErrorAction Continue; exit 2 }
if ($Envs -and $Envs.Count -eq 1 -and $Envs[0] -match ',') { $Envs = $Envs[0] -split ',' }

function Get-FlatKeys($Node, [string]$Prefix = '') {
    if ($Node -is [System.Collections.IDictionary] -and $Node.Count -gt 0) {
        foreach ($k in $Node.Keys) { Get-FlatKeys $Node[$k] "$Prefix$k." }
    }
    elseif ($Prefix) { $Prefix.TrimEnd('.') }
}

$charts = @(Get-ChildItem $ChartsDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'Chart.yaml') })
if ($Chart) { $charts = @($charts | Where-Object Name -EQ $Chart) }

foreach ($c in $charts) {
    $envList = @(if ($Envs) { $Envs } else {
        Get-ChildItem $c.FullName -Filter 'values-*.yaml' | ForEach-Object { $_.BaseName -replace '^values-', '' }
    })
    if ($envList.Count -lt 2) { Write-Info "$($c.Name): fewer than 2 env files, skipped"; continue }
    $e0 = Get-ErrorCount; $w0 = Get-WarningCount
    $files = @{}
    foreach ($e in $envList) {
        $f = Join-Path $c.FullName "values-$e.yaml"
        if (Test-Path $f) { $files[$e] = $f } else { Write-ValidationError "missing values file for env '$e'" $f }
    }
    $parsed = ConvertFrom-YamlFiles @($files.Values)
    foreach ($p in $parsed.Errors.Keys) { Write-ValidationError "YAML parse error: $($parsed.Errors[$p])" $p }
    $keys = @{}
    foreach ($e in $files.Keys) {
        $obj = $parsed.Objects[$files[$e]]
        $keys[$e] = [System.Collections.Generic.HashSet[string]]::new([string[]]@(if ($obj) { Get-FlatKeys $obj }))
    }
    $union = [System.Collections.Generic.SortedSet[string]]::new()
    foreach ($s in $keys.Values) { $union.UnionWith($s) }
    foreach ($e in $envList) {
        if (-not $keys.ContainsKey($e)) { continue }
        foreach ($k in $union) {
            if ($keys[$e].Contains($k)) { continue }
            $msg = "$($c.Name): key '$k' missing in $e"
            if ($FailOnDrift) { Write-ValidationError $msg $files[$e] } else { Write-ValidationWarning $msg $files[$e] }
        }
    }
    $ec = (Get-ErrorCount) - $e0; $wc = (Get-WarningCount) - $w0
    if ($ec -eq 0 -and $wc -eq 0) { Write-Ok "$($c.Name): $($envList -join ', ') in parity"; Add-Result $c.Name 'pass' 0 0 }
    elseif ($ec -eq 0) { Add-Result $c.Name 'drift' $ec $wc }
    else { Add-Result $c.Name 'FAIL' $ec $wc }
}
Write-Summary 'Values parity'
Exit-Validation
