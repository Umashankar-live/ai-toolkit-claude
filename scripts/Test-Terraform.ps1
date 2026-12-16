#Requires -Version 7.0
<#
.SYNOPSIS
  Validate Terraform: fmt, init -backend=false + validate, tflint, checkov/trivy config and static checks.
.DESCRIPTION
  Never runs plan/apply and never touches remote state.
.EXAMPLE
  pwsh scripts/Test-Terraform.ps1 -ChangedOnly
#>
[CmdletBinding()]
param(
    [string]$Path = 'infra/terraform',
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
if (-not (Test-Path $Path -PathType Container)) { Write-Error "Path not found: $Path" -ErrorAction Continue; exit 2 }

$root = (Get-Location).Path
function Get-Rel([string]$p) { [IO.Path]::GetRelativePath($root, $p) -replace '\\', '/' }
$dirs = @(Get-ChildItem $Path -Recurse -File -Filter *.tf | Where-Object FullName -NotMatch '[\\/]\.terraform[\\/]' |
    ForEach-Object { Get-Rel $_.DirectoryName } | Sort-Object -Unique)
if ($ChangedOnly) {
    $changed = @(Get-ChangedFiles $Base)
    $dirs = @($dirs | Where-Object { $d = $_; $changed | Where-Object { $_ -like "$d/*" } })
}
if ($dirs.Count -eq 0) { Write-Info 'No Terraform directories to validate'; Write-Summary 'Terraform validation'; Exit-Validation }

$haveTf = Assert-Tool 'terraform' 'https://developer.hashicorp.com/terraform/install'
$haveTflint = Test-Tool 'tflint'
if (-not $haveTflint) { Write-Info 'tflint not installed; lint skipped (https://github.com/terraform-linters/tflint)' }
$scanner = if (Test-Tool 'checkov') { 'checkov' } elseif (Test-Tool 'trivy') { 'trivy' } else { $null }
if (-not $scanner) { Write-ValidationWarning 'skipped: security scan (install checkov or trivy)' }
function Get-Head([string]$Text, [int]$N = 5, [string]$Pattern = '.') { (($Text -split "`n") | Where-Object { $_ -match $Pattern } | Select-Object -First $N) -join ' ' }

if ($haveTf) {
    $out = terraform fmt -check -recursive $Path 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { Write-ValidationError "terraform fmt: unformatted files: $(Get-Head $out 10) (run terraform fmt -recursive)" $Path }
}

foreach ($d in $dirs) {
    $e0 = Get-ErrorCount; $w0 = Get-WarningCount
    $tfFiles = @(Get-ChildItem $d -File -Filter *.tf)
    $all = ''
    foreach ($tf in $tfFiles) {
        $rel = Get-Rel $tf.FullName
        $text = [IO.File]::ReadAllText($tf.FullName); $all += $text
        if (Test-Crlf $rel) { Write-ValidationError 'CRLF line endings (convert to LF)' $rel }
        if ($text -match '(?m)^\s*(access_key|secret_key)\s*=\s*"[^"$]' -or $text -match 'AKIA[0-9A-Z]{16}') {
            Write-ValidationError 'hardcoded AWS credentials (use profiles, OIDC or IRSA)' $rel
        }
        foreach ($m in [regex]::Matches($text, '(?ms)^\s*module\s+"([^"]+)"\s*\{(.*?)^\}')) {
            $body = $m.Groups[2].Value
            if ($body -match '(?m)^\s*source\s*=\s*"([^"]+)"') {
                $src = $Matches[1]
                if ($src -notmatch '^(\.|/|git::|github\.com|s3::)' -and $body -notmatch '(?m)^\s*version\s*=') {
                    Write-ValidationWarning "registry module $($m.Groups[1].Value) has no version pin" $rel
                }
            }
        }
    }
    if ($all -match 'backend\s*"' -and $all -notmatch 'required_version') { Write-ValidationWarning 'root module without terraform required_version' $d }
    if ($haveTf) {
        $out = terraform "-chdir=$d" init -backend=false -input=false -no-color 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { Write-ValidationError "terraform init failed: $(Get-Head $out 3 'Error')" $d }
        else {
            $out = terraform "-chdir=$d" validate -no-color 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0) { Write-ValidationError "terraform validate: $(Get-Head $out 6)" $d }
        }
    }
    if ($haveTflint) {
        $out = tflint "--chdir=$d" --no-color 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { Write-ValidationError "tflint: $(Get-Head $out)" $d }
    }
    if ($scanner -eq 'checkov') {
        $out = checkov -d $d --quiet --compact --framework terraform 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { Write-ValidationError "checkov: $(Get-Head $out 6 'Check:|FAILED')" $d }
    }
    elseif ($scanner -eq 'trivy') {
        $out = trivy config --exit-code 1 --severity HIGH,CRITICAL --quiet $d 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { Write-ValidationError "trivy config: $(Get-Head $out 6 'HIGH|CRITICAL')" $d }
    }
    $e = (Get-ErrorCount) - $e0; $w = (Get-WarningCount) - $w0
    if ($e -eq 0) { Write-Ok $d; Add-Result $d 'pass' $e $w } else { Add-Result $d 'FAIL' $e $w }
}
Write-Summary 'Terraform validation'
Exit-Validation
