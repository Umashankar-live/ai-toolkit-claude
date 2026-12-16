Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:Errors = 0
$script:Warnings = 0
$script:Strict = $false
$script:Rows = [System.Collections.Generic.List[object]]::new()

function Set-ValidationStrict([bool]$Value) { $script:Strict = $Value }
function Get-ErrorCount { $script:Errors }
function Get-WarningCount { $script:Warnings }

function Get-CiName {
    if ($env:GITHUB_ACTIONS) { 'github' } elseif ($env:TF_BUILD) { 'ado' } elseif ($env:CODEBUILD_BUILD_ID) { 'codebuild' } else { 'local' }
}

function Write-Annotation([string]$Level, [string]$Message, [string]$File) {
    switch (Get-CiName) {
        'github' { Write-Host ("::{0}{1}::{2}" -f $Level, ($(if ($File) { " file=$File" } else { '' })), $Message) }
        'ado' { Write-Host ("##vso[task.logissue type={0}{1}]{2}" -f $Level, ($(if ($File) { ";sourcepath=$File" } else { '' })), $Message) }
        default {
            $prefix = if ($File) { "${File}: " } else { '' }
            if ($Level -eq 'error') { Write-Host "ERROR $prefix$Message" -ForegroundColor Red }
            else { Write-Host "WARN  $prefix$Message" -ForegroundColor Yellow }
        }
    }
}

function Write-ValidationError([string]$Message, [string]$File) { $script:Errors++; Write-Annotation 'error' $Message $File }
function Write-ValidationWarning([string]$Message, [string]$File) { $script:Warnings++; Write-Annotation 'warning' $Message $File }
function Write-Ok([string]$Message) { Write-Host "OK    $Message" -ForegroundColor Green }
function Write-Info([string]$Message) { Write-Host "INFO  $Message" }

function Test-Tool([string]$Name) { [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

# Returns $true when present; otherwise warns (error with -Strict) and returns $false.
function Assert-Tool([string]$Name, [string]$InstallHint) {
    if (Test-Tool $Name) { return $true }
    if ($script:Strict) { Write-ValidationError "$Name not installed (install: $InstallHint)" }
    else { Write-ValidationWarning "skipped: $Name not installed (install: $InstallHint)" }
    $false
}

function Get-ChangedFiles([string]$Base = 'origin/main') {
    $mb = $null
    foreach ($b in @($Base, 'main', 'HEAD~1')) {
        $mb = git merge-base HEAD $b 2>$null
        if ($LASTEXITCODE -eq 0 -and $mb) { break }
        $mb = $null
    }
    $files = @()
    if ($mb) { $files += git diff --name-only $mb HEAD 2>$null }
    $files += git diff --name-only --cached 2>$null
    $files += git diff --name-only 2>$null
    $files += git ls-files --others --exclude-standard 2>$null
    $files | Where-Object { $_ } | Sort-Object -Unique
}

function Test-Crlf([string]$Path) { [System.IO.File]::ReadAllText($Path).Contains("`r") }

# Parses YAML files with helm's fromYaml. Returns @{ <path> = <parsed object or $null>; } and errors in .Errors
function ConvertFrom-YamlFiles([string[]]$Paths) {
    $result = @{ Objects = @{}; Errors = @{} }
    if (-not $Paths -or -not (Test-Tool 'helm')) { return $result }
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("yp-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path "$tmp/in", "$tmp/templates" -Force | Out-Null
    Set-Content -Path "$tmp/Chart.yaml" -Value "apiVersion: v2`nname: yamlparse`nversion: 0.1.0`n" -NoNewline
    $sb = [System.Text.StringBuilder]::new()
    for ($i = 0; $i -lt $Paths.Count; $i++) {
        Copy-Item -LiteralPath $Paths[$i] -Destination "$tmp/in/f$i.yaml"
        [void]$sb.Append("#NPA $i`n{{ .Files.Get `"in/f$i.yaml`" | fromYaml | toJson }}`n")
    }
    [System.IO.File]::WriteAllText("$tmp/templates/out.yaml", $sb.ToString())
    $out = helm template yp $tmp 2>&1 | Out-String
    Remove-Item -Recurse -Force $tmp
    $idx = -1
    foreach ($line in ($out -split "`n")) {
        if ($line -match '^#NPA (\d+)') { $idx = [int]$Matches[1]; continue }
        if ($idx -ge 0 -and $line.Trim().StartsWith('{')) {
            $obj = $line | ConvertFrom-Json -AsHashtable
            if ($obj -is [hashtable] -and $obj.ContainsKey('Error') -and $obj.Count -eq 1) { $result.Errors[$Paths[$idx]] = $obj.Error }
            else { $result.Objects[$Paths[$idx]] = $obj }
            $idx = -1
        }
    }
    $result
}

$script:CiPatterns = @(
    @{ Re = 'AccessDenied|not authorized to perform|ExpiredToken|InvalidIdentityToken|AssumeRoleWithWebIdentity|Could not load credentials'; Category = 'AWS auth / OIDC'; Fix = 'Check the role trust policy (sub/aud), id-token: write and the role policy (skill aws-oidc-ci-auth)' }
    @{ Re = 'denied: User|repository .* does not exist|no basic auth credentials|RepositoryNotFoundException'; Category = 'ECR'; Fix = 'Create the ECR repo (Terraform); allow ecr:PutImage/UploadLayerPart for the CI role; log in to ECR before push' }
    @{ Re = 'BUILD FAILURE|Tests run: .*(Failures|Errors): [1-9]|Could not resolve dependencies|COMPILATION ERROR'; Category = 'Maven build/test'; Fix = 'Test failures -> app team with test names; dependency errors -> repository/proxy settings' }
    @{ Re = 'npm ERR!|ERESOLVE|Module not found|Test Suites: .* failed|ELIFECYCLE'; Category = 'npm / React build'; Fix = 'Lockfile drift -> npm install and commit package-lock.json; failing tests -> app team' }
    @{ Re = 'failed to solve|COPY failed|pull access denied|toomanyrequests'; Category = 'Docker build'; Fix = 'Check build context/.dockerignore; pull base images from the ECR mirror (skill ecr-image-mirror)' }
    @{ Re = 'UPGRADE FAILED|timed out waiting|ComparisonError|OutOfSync|Degraded'; Category = 'Helm / Argo CD'; Fix = 'Run validate-helm; check Argo CD events and pods (skill eks-pod-troubleshoot)' }
    @{ Re = 'Error acquiring the state lock|Terraform .*Error|Error: .*(resource|provider|module)'; Category = 'Terraform'; Fix = 'Run validate-terraform; confirm no other run holds the lock before force-unlock' }
    @{ Re = 'Total: [1-9].*(HIGH|CRITICAL)|(HIGH|CRITICAL): [1-9]|govulncheck|dependency-check|npm audit|Vulnerabilit(y|ies) found|CVE-[0-9]{4}-'; Category = 'Vulnerability scan'; Fix = 'Upgrade the base image/dependency, or add a time-boxed exception (.trivyignore / suppression) (skill trivy-triage)' }
    @{ Re = 'No space left|OOMKilled|out of memory|Rate exceeded|TooManyRequests|ThrottlingException'; Category = 'Runner / infrastructure'; Fix = 'Larger runner/compute type or retry; check service quotas' }
)

function Get-FailureCategory([string]$Text) {
    foreach ($p in $script:CiPatterns) { if ($Text -match $p.Re) { return [pscustomobject]@{ Category = $p.Category; Fix = $p.Fix } } }
    [pscustomobject]@{ Category = 'Unknown'; Fix = 'Read the error lines; escalate to the owner of the failing step' }
}

function Add-Result([string]$Item, [string]$Status, [int]$ErrorCount, [int]$WarningCount) {
    $script:Rows.Add([pscustomobject]@{ Item = $Item; Status = $Status; Errors = $ErrorCount; Warnings = $WarningCount })
}

function Write-Summary([string]$Title = 'Summary') {
    Write-Host ''
    Write-Host "## $Title"
    Write-Host '| Item | Status | Errors | Warnings |'
    Write-Host '|---|---|---|---|'
    foreach ($r in $script:Rows) { Write-Host "| $($r.Item) | $($r.Status) | $($r.Errors) | $($r.Warnings) |" }
    Write-Host ''
    Write-Host "Total: $script:Errors error(s), $script:Warnings warning(s)"
}

function Exit-Validation { if ($script:Errors -gt 0) { exit 1 } else { exit 0 } }

Export-ModuleMember -Function *
