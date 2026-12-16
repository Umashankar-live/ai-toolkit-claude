#Requires -Version 7.0
<#
.SYNOPSIS
  Read-only EKS pod diagnostics: unhealthy pods, describe, logs, warning events, Helm/Argo CD state and likely cause.
.EXAMPLE
  pwsh scripts/Get-PodDiagnostics.ps1 -Namespace backend-qa -App backend -Cluster project-qa -Region us-east-1 -Out pod-report.md
#>
[CmdletBinding()]
param(
    [string]$Namespace,
    [string]$App,
    [string]$Selector,
    [string]$Cluster,
    [string]$Region = $env:AWS_REGION,
    [string]$Profile,
    [string]$Context,
    [int]$Tail = 100,
    [string]$Out,
    [switch]$Help
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Help) { Get-Help $PSCommandPath -Detailed; exit 0 }
if (-not $Namespace) { Write-Error '-Namespace is required' -ErrorAction Continue; exit 2 }
Import-Module (Join-Path $PSScriptRoot 'lib/Common.psm1') -Force
if (-not $Selector -and $App) { $Selector = "app.kubernetes.io/name=$App" }

if (-not (Test-Tool 'kubectl')) { Write-ValidationError 'kubectl not installed (https://kubernetes.io/docs/tasks/tools/)'; exit 1 }
if ($Cluster) {
    if (-not (Test-Tool 'aws')) { Write-ValidationError 'aws CLI not installed (needed for -Cluster)'; exit 1 }
    $a = @('eks', 'update-kubeconfig', '--name', $Cluster)
    if ($Region) { $a += '--region', $Region }
    if ($Profile) { $a += '--profile', $Profile }
    aws @a | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-ValidationError 'aws eks update-kubeconfig failed (aws sso login? correct profile/region?)'; exit 1 }
}
$k = @('-n', $Namespace); if ($Context) { $k += '--context', $Context }
$sel = @(); if ($Selector) { $sel = @('-l', $Selector) }

$podsJson = kubectl @k get pods @sel -o json 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Write-ValidationError "cannot list pods in ${Namespace}: $(($podsJson -split "`n" | Select-Object -First 3) -join ' ')"; exit 1 }
$pods = @(($podsJson | ConvertFrom-Json).items)

$sb = [System.Text.StringBuilder]::new()
function Emit([string]$s = '') { [void]$sb.AppendLine($s) }
function Block([string]$s) { Emit '```text'; Emit $s.TrimEnd(); Emit '```' }
$evidence = [System.Text.StringBuilder]::new()

$ctxName = kubectl config current-context 2>$null
$selText = if ($Selector) { ' selector `' + $Selector + '`' } else { '' }
Emit ('# Pod diagnostics: namespace `' + $Namespace + '`' + $selText)
Emit "_Context: $ctxName - $((Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mmZ'))_"
Emit; Emit '## Pods'
$rows = foreach ($p in $pods) {
    $cs = @(if ($p.status.PSObject.Properties['containerStatuses']) { $p.status.containerStatuses })
    $restarts = ($cs | Measure-Object -Property restartCount -Sum).Sum ?? 0
    $ready = -not ($cs | Where-Object { -not $_.ready })
    $waiting = ($cs | ForEach-Object { if ($_.state.PSObject.Properties['waiting']) { $_.state.waiting.reason } }) -join ','
    $last = ($cs | ForEach-Object { if ($_.lastState.PSObject.Properties['terminated']) { $_.lastState.terminated.reason } }) -join ','
    [pscustomobject]@{ Name = $p.metadata.name; Phase = $p.status.phase; Ready = ($ready -and $cs.Count -gt 0); Restarts = [int]$restarts; Waiting = $waiting; Last = $last }
}
Block ($rows | Format-Table -AutoSize | Out-String)

$unhealthy = @($rows | Where-Object { $_.Phase -ne 'Succeeded' -and -not ($_.Phase -eq 'Running' -and $_.Ready -and $_.Restarts -eq 0) })
foreach ($r in ($unhealthy | Select-Object -First 5)) {
    [void]$evidence.AppendLine("$($r.Phase) $($r.Waiting) $($r.Last)")
    Emit; Emit "## Pod ``$($r.Name)`` ($($r.Phase), restarts $($r.Restarts))"
    $desc = kubectl @k describe pod $r.Name 2>&1 | Out-String
    [void]$evidence.AppendLine($desc)
    Emit '### Describe (state and events)'
    $lines = $desc -split "`n"; $keep = for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s+(State|Last State):|Reason:|Message:|^Events:') { $lines[$i..([Math]::Min($i + 4, $lines.Count - 1))] } }
    Block (($keep | Select-Object -Last 60) -join "`n")
    Emit "### Logs (last $Tail lines)"
    $logs = kubectl @k logs $r.Name --all-containers --tail $Tail 2>&1 | Out-String
    [void]$evidence.AppendLine($logs); Block $logs
    if ($r.Restarts -gt 0) {
        Emit '### Previous container logs'
        $prev = kubectl @k logs $r.Name --all-containers --previous --tail $Tail 2>&1 | Out-String
        [void]$evidence.AppendLine($prev); Block $prev
    }
}
if ($unhealthy.Count -gt 5) { Emit '_More unhealthy pods omitted._' }
if ($unhealthy.Count -eq 0) { Emit; Emit 'All selected pods are Ready with no restarts.' }

Emit; Emit '## Warning events (latest 20)'
$ev = (kubectl @k get events --field-selector type=Warning --sort-by=.lastTimestamp 2>&1 | Select-Object -Last 20) -join "`n"
[void]$evidence.AppendLine($ev); Block $ev

if (Test-Tool 'helm') {
    $h = @('-n', $Namespace); if ($Context) { $h += '--kube-context', $Context }
    Emit; Emit '## Helm releases'
    Block (helm list @h -a 2>&1 | Out-String)
    if ($App) { $hist = helm history $App @h --max 5 2>&1 | Out-String; if ($LASTEXITCODE -eq 0) { Block $hist } }
}
Emit; Emit '## Argo CD'
if ($App -and (Test-Tool 'argocd')) { Block ((argocd app get $App --grpc-web 2>&1 | Select-Object -First 40) -join "`n") }
else {
    $c = @(); if ($Context) { $c = @('--context', $Context) }
    $apps = kubectl get applications.argoproj.io -A @c -o custom-columns='NAME:.metadata.name,DEST:.spec.destination.namespace,SYNC:.status.sync.status,HEALTH:.status.health.status' 2>&1
    $pat = if ($App) { "NAME|$([regex]::Escape($App))" } else { "NAME|\s$([regex]::Escape($Namespace))\s" }
    Block (($apps | Where-Object { $_ -match $pat }) -join "`n")
}

Emit; Emit '## Likely cause'
$text = $evidence.ToString(); $found = $false
$causes = @(
    @('ImagePullBackOff|ErrImagePull', 'Image pull', 'Check the ECR repo/tag exists, the node role has ECR read access and the image is not from a public registry (skill ecr-image-mirror).'),
    @('OOMKilled', 'Out of memory', 'Raise the memory limit or cap the JVM heap (-XX:MaxRAMPercentage=75); compare with Grafana memory usage.'),
    @('CrashLoopBackOff', 'Container crash loop', 'Read the previous container logs above for the stack trace; check config/secrets and dependencies (DB, queues).'),
    @('FailedScheduling|Insufficient (cpu|memory)|didn.t match .*(affinity|selector)|untolerated taint', 'Pending / unschedulable', 'Lower requests, fix nodeSelector/tolerations, or check node group / Karpenter capacity.'),
    @('CreateContainerConfigError|secret .* not found|configmap .* not found|SecretSyncedError', 'Missing Secret/ConfigMap', "Check the ExternalSecret status and the AWS Secrets Manager key; kubectl get externalsecret -n $Namespace."),
    @('(Readiness|Liveness|Startup) probe failed', 'Probe failures', 'Check probe path/port; add a startupProbe for slow JVM start-up; increase initialDelay/failureThreshold.'),
    @('WebIdentityErr|AssumeRoleWithWebIdentity|not authorized to perform|AccessDenied', 'IRSA / AWS permissions', "Check the service account role-arn annotation, the IAM role trust (oidc sub = system:serviceaccount:${Namespace}:<sa>) and the role policy.")
)
foreach ($c in $causes) { if ($text -match $c[0]) { Emit "- **$($c[1])**: $($c[2])"; $found = $true } }
if (-not $found) { Emit '- No known pattern matched; read the events and logs above.' }

$report = $sb.ToString()
if ($Out) { [IO.File]::WriteAllText([IO.Path]::Combine((Get-Location).Path, $Out), $report.Replace("`r`n", "`n")); Write-Info "Report written to $Out" }
$report
