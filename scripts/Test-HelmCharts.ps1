#Requires -Version 7.0
<#
.SYNOPSIS
  Lint, render and audit Helm charts for every environment values file (values-<env>.yaml).
.EXAMPLE
  pwsh scripts/Test-HelmCharts.ps1 -ChangedOnly
  pwsh scripts/Test-HelmCharts.ps1 -Chart backend -Set 'image.tag=abc123'
#>
[CmdletBinding()]
param(
    [string]$ChartsDir = 'deploy/helm',
    [string]$Chart,
    [switch]$ChangedOnly,
    [string]$Base = 'origin/main',
    [string[]]$Set = @(),
    [string]$AllowedRegistry = '^[0-9]{12}\.dkr\.ecr\.[a-z0-9-]+\.amazonaws\.com/',
    [switch]$Strict,
    [switch]$Help
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
Import-Module (Join-Path $PSScriptRoot 'lib/Common.psm1') -Force
Set-ValidationStrict $Strict.IsPresent

if (-not (Assert-Tool 'helm' 'https://helm.sh/docs/intro/install/')) { Write-Summary 'Helm validation'; Exit-Validation }
if (-not (Test-Path $ChartsDir)) { Write-Error "Charts dir not found: $ChartsDir" -ErrorAction Continue; exit 2 }

$charts = @(Get-ChildItem $ChartsDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'Chart.yaml') })
if ($Chart) { $charts = @($charts | Where-Object Name -EQ $Chart) }
if ($ChangedOnly) {
    $changed = @(Get-ChangedFiles $Base)
    $prefix = ($ChartsDir -replace '\\', '/').TrimStart('./').TrimEnd('/')
    $charts = @($charts | Where-Object { $n = $_.Name; $changed | Where-Object { $_ -like "$prefix/$n/*" } })
}
if ($charts.Count -eq 0) { Write-Info 'No charts to validate'; Write-Summary 'Helm validation'; Exit-Validation }

$haveKubeconform = Test-Tool 'kubeconform'
if (-not $haveKubeconform) { Write-ValidationWarning 'skipped: kubeconform not installed (install: https://github.com/yannh/kubeconform)' }
$setArgs = @($Set | ForEach-Object { '--set', $_ })

function Invoke-Audit([string]$Rendered, [string]$ValuesFile, [bool]$EnvFile) {
    foreach ($m in [regex]::Matches($Rendered, '(?m)^[\s-]*image:\s*["'']?([^\s"'']+)')) {
        $img = $m.Groups[1].Value
        if ($EnvFile -and $img -notmatch $AllowedRegistry) {
            if ($img -like 'public.ecr.aws/*') { Write-ValidationWarning "image from public.ecr.aws (mirror to ECR): $img" $ValuesFile }
            else { Write-ValidationError "image not from the allowed ECR registry: $img" $ValuesFile }
        }
        if (($img -like '*:latest' -or ($img.Split('/')[-1] -notmatch ':')) -and $img -notmatch '@sha256:') {
            Write-ValidationWarning "untagged or :latest image: $img" $ValuesFile
        }
    }
    if ($Rendered -match 'privileged:\s*true') { Write-ValidationError 'privileged: true found' $ValuesFile }
    foreach ($doc in ($Rendered -split '(?m)^---')) {
        if ($doc -notmatch '(?m)^kind:\s*(Deployment|StatefulSet)') { continue }
        $name = if ($doc -match '(?m)^  name:\s*(\S+)') { $Matches[1] } else { '?' }
        foreach ($c in @(@('limits:', 'no resource limits'), @('requests:', 'no resource requests'), @('readinessProbe:', 'no readinessProbe'), @('livenessProbe:', 'no livenessProbe'), @('runAsNonRoot: true', 'runAsNonRoot not true'))) {
            if (-not $doc.Contains($c[0])) { Write-ValidationWarning "$($c[1]) in $name" $ValuesFile }
        }
    }
    foreach ($m in [regex]::Matches($Rendered, 'ingressClassName:\s*["'']?([^\s"'']+)')) {
        if ($m.Groups[1].Value -ne 'alb') { Write-ValidationWarning "Ingress class is '$($m.Groups[1].Value)' (expected alb)" $ValuesFile }
    }
}

foreach ($c in $charts) {
    $vfiles = @(Get-ChildItem $c.FullName -Filter 'values-*.yaml' | Select-Object -ExpandProperty FullName)
    $envFiles = $true
    if ($vfiles.Count -eq 0) { $vfiles = @(Join-Path $c.FullName 'values.yaml'); $envFiles = $false }
    foreach ($vf in $vfiles) {
        $e0 = Get-ErrorCount; $w0 = Get-WarningCount
        $label = "$($c.Name) ($(Split-Path $vf -Leaf))"
        $lint = helm lint --strict $c.FullName -f $vf @setArgs 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) {
            $msg = (($lint -split "`n") | Where-Object { $_ -match '\[ERROR\]|Error' } | Select-Object -First 5) -join ' '
            Write-ValidationError "helm lint failed: $msg" $vf
        }
        $rendered = helm template $c.Name $c.FullName -f $vf @setArgs 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) {
            Write-ValidationError "helm template failed: $((($rendered -split "`n") | Select-Object -First 5) -join ' ')" $vf
        }
        else {
            if ($haveKubeconform) {
                $kc = $rendered | kubeconform -strict -ignore-missing-schemas -summary 2>&1 | Out-String
                if ($LASTEXITCODE -ne 0) { Write-ValidationError "kubeconform: $((($kc -split "`n") | Select-Object -First 5) -join ' ')" $vf }
            }
            Invoke-Audit $rendered $vf $envFiles
        }
        $e = (Get-ErrorCount) - $e0; $w = (Get-WarningCount) - $w0
        if ($e -eq 0) { Write-Ok $label; Add-Result $label 'pass' $e $w } else { Add-Result $label 'FAIL' $e $w }
    }
}
Write-Summary 'Helm validation'
Exit-Validation
