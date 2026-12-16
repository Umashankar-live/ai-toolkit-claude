#Requires -Version 7.0
<#
.SYNOPSIS
  Diagnose a failed CI run (GitHub Actions, CodeBuild, CodePipeline, Azure Pipelines): failing step, error lines, likely cause.
.EXAMPLE
  pwsh scripts/Get-CiRunFailure.ps1 -Url https://github.com/org/repo/actions/runs/123456
  pwsh scripts/Get-CiRunFailure.ps1 -Provider codebuild -BuildId 'backend-build:1b2c...' -Region us-east-1
  pwsh scripts/Get-CiRunFailure.ps1 -Provider ado -Org myorg -Project myproj -BuildId 4567
#>
[CmdletBinding()]
param(
    [ValidateSet('github', 'codebuild', 'codepipeline', 'ado')][string]$Provider,
    [string]$Url,
    [string]$RunId,
    [string]$Repo,
    [string]$BuildId,
    [string]$PipelineName,
    [string]$Org,
    [string]$Project,
    [string]$Region = $env:AWS_REGION,
    [string]$Profile,
    [string]$Out,
    [switch]$Help
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
Import-Module (Join-Path $PSScriptRoot 'lib/Common.psm1') -Force

if ($Url) {
    if ($Url -match 'github\.com/([^/]+/[^/]+)/actions/runs/(\d+)') { $Provider = 'github'; $Repo = $Matches[1]; $RunId = $Matches[2] }
    elseif ($Url -match 'dev\.azure\.com/([^/]+)/([^/]+)/_build/results\?buildId=(\d+)') { $Provider = 'ado'; $Org = $Matches[1]; $Project = $Matches[2]; $BuildId = $Matches[3] }
    else { Write-Error 'Unrecognised URL; use -Provider with ids' -ErrorAction Continue; exit 2 }
}
$need = @{ github = @('RunId'); codebuild = @('BuildId'); codepipeline = @('PipelineName'); ado = @('Org', 'Project', 'BuildId') }
if (-not $Provider) { Write-Error '-Provider (github|codebuild|codepipeline|ado) or -Url is required' -ErrorAction Continue; exit 2 }
foreach ($n in $need[$Provider]) { if (-not (Get-Variable $n -ValueOnly)) { Write-Error "-$n is required for $Provider" -ErrorAction Continue; exit 2 } }

$awsArgs = @(); if ($Region) { $awsArgs += '--region', $Region }; if ($Profile) { $awsArgs += '--profile', $Profile }
$summary = [System.Collections.Generic.List[string]]::new()
$failed = [System.Collections.Generic.List[string]]::new()
$log = [System.Text.StringBuilder]::new()
function Stop-WithError([string]$m) { Write-ValidationError $m; exit 1 }
function Invoke-Aws { $o = aws @args @awsArgs --output json 2>&1 | Out-String; if ($LASTEXITCODE -ne 0) { Stop-WithError "aws $($args[0..1] -join ' ') failed: $o" }; $o | ConvertFrom-Json }

function Get-CodeBuildDiag([string]$Id) {
    $b = (Invoke-Aws codebuild batch-get-builds --ids $Id).builds[0]
    $summary.Add("CodeBuild ${Id}: $($b.buildStatus) (phase $($b.currentPhase), source $($b.sourceVersion))")
    foreach ($p in @($b.phases | Where-Object { $_.PSObject.Properties['phaseStatus'] -and $_.phaseStatus -in 'FAILED', 'FAULT', 'TIMED_OUT' })) {
        $msg = if ($p.PSObject.Properties['contexts'] -and $p.contexts) { $p.contexts[0].message } else { '' }
        $failed.Add("$($p.phaseType): $msg")
    }
    if ($b.logs.PSObject.Properties['groupName'] -and $b.logs.groupName) {
        $ev = Invoke-Aws logs get-log-events --log-group-name $b.logs.groupName --log-stream-name $b.logs.streamName --limit 1000
        foreach ($e in $ev.events) { [void]$log.AppendLine($e.message.TrimEnd()) }
    }
}

switch ($Provider) {
    'github' {
        if (-not (Test-Tool 'gh')) { Stop-WithError 'gh CLI not installed (https://cli.github.com/)' }
        $r = @(); if ($Repo) { $r = @('--repo', $Repo) }
        $json = gh run view $RunId @r --json workflowName,displayTitle,status,conclusion,headBranch,headSha,event,url,jobs 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { Stop-WithError "gh run view failed (gh auth login? correct -Repo?): $json" }
        $run = $json | ConvertFrom-Json
        $summary.Add("$($run.workflowName): $($run.displayTitle)")
        $summary.Add("status $($run.status)/$($run.conclusion) on $($run.headBranch)@$($run.headSha.Substring(0, 8)) ($($run.event))")
        $summary.Add($run.url)
        foreach ($j in @($run.jobs | Where-Object conclusion -In 'failure', 'timed_out', 'cancelled')) {
            $failed.Add("$($j.name): $((@($j.steps | Where-Object conclusion -EQ 'failure') | ForEach-Object name) -join ', ')")
        }
        [void]$log.Append((gh run view $RunId @r --log-failed 2>&1 | Out-String))
    }
    'codebuild' {
        if (-not (Test-Tool 'aws')) { Stop-WithError 'aws CLI not installed' }
        Get-CodeBuildDiag $BuildId
    }
    'codepipeline' {
        if (-not (Test-Tool 'aws')) { Stop-WithError 'aws CLI not installed' }
        $state = Invoke-Aws codepipeline get-pipeline-state --name $PipelineName
        $summary.Add("CodePipeline $PipelineName")
        foreach ($s in $state.stageStates) {
            foreach ($a in @($s.actionStates | Where-Object { $_.PSObject.Properties['latestExecution'] -and $_.latestExecution.status -eq 'Failed' })) {
                $le = $a.latestExecution
                $msg = if ($le.PSObject.Properties['errorDetails']) { $le.errorDetails.message } else { '' }
                $failed.Add("$($s.stageName) / $($a.actionName): $msg")
                if ($le.PSObject.Properties['externalExecutionId'] -and $le.externalExecutionId -match ':') { Get-CodeBuildDiag $le.externalExecutionId }
            }
        }
    }
    'ado' {
        $headers = if ($env:ADO_PAT) { @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$env:ADO_PAT")) } }
        elseif (Test-Tool 'az') {
            $tok = az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv
            if ($LASTEXITCODE -ne 0) { Stop-WithError 'az account get-access-token failed (az login?)' }
            @{ Authorization = "Bearer $tok" }
        }
        else { Stop-WithError 'set ADO_PAT or install az CLI and run az login' }
        $base = "https://dev.azure.com/$Org/$Project/_apis/build/builds/$BuildId"
        try { $b = Invoke-RestMethod "$base`?api-version=7.1" -Headers $headers } catch { Stop-WithError "cannot read build ${BuildId}: $($_.Exception.Message)" }
        $summary.Add("$($b.definition.name) #$($b.buildNumber): $($b.status)/$($b.result) on $($b.sourceBranch)@$($b.sourceVersion.Substring(0, 8))")
        $summary.Add($b._links.web.href)
        $tl = Invoke-RestMethod "$base/timeline?api-version=7.1" -Headers $headers
        foreach ($rec in @($tl.records | Where-Object result -EQ 'failed')) {
            $issues = if ($rec.PSObject.Properties['issues'] -and $rec.issues) { ': ' + (($rec.issues | ForEach-Object message) -join ' | ') } else { '' }
            $failed.Add("$($rec.type) $($rec.name)$issues")
        }
        foreach ($rec in @($tl.records | Where-Object { $_.result -eq 'failed' -and $_.type -eq 'Task' -and $_.log } | Select-Object -First 3)) {
            [void]$log.AppendLine((Invoke-RestMethod "$base/logs/$($rec.log.id)?api-version=7.1" -Headers $headers | Out-String))
        }
    }
}

$all = ($failed -join "`n") + "`n" + $log.ToString()
$errors = @(($all -split "`n") | Where-Object { $_ -match '(?i)error|fail|exception|denied|fatal|refused|not found|timed out' -and $_ -notmatch '(?i)warn|0 failed|failures: 0' } | Select-Object -First 60)
$cls = Get-FailureCategory $all
$report = @"
# CI failure diagnosis ($Provider)

## Run
``````text
$($summary -join "`n")
``````

## Failing jobs / steps
``````text
$(if ($failed.Count) { $failed -join "`n" } else { '(none reported)' })
``````

## Error lines (max 60)
``````text
$(if ($errors.Count) { ($errors | ForEach-Object { $_.TrimEnd() }) -join "`n" } else { '(no error lines matched; read the full log)' })
``````

## Likely cause
- **$($cls.Category)**: $($cls.Fix)
"@
if ($Out) { [IO.File]::WriteAllText([IO.Path]::Combine((Get-Location).Path, $Out), $report.Replace("`r`n", "`n")); Write-Info "Report written to $Out" }
$report
