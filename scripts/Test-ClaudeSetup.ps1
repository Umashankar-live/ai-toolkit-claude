#Requires -Version 7
<#
.SYNOPSIS
  Check that this machine and repository are ready to use the Claude Code DevOps toolkit.
.DESCRIPTION
  Checks, without changing anything:
    1. Tools: claude, git, Git Bash (Windows), node/npx, uvx, aws, docker, gh, kubectl, helm
    2. Toolkit files: CLAUDE.md, .mcp.json, .claude/settings.json, agents, skills, commands, rules, guard hook
    3. Personal settings: .claude/settings.local.json exists, is valid JSON, has no <PLACEHOLDER> left, does not enable Bedrock
    4. MCP secrets: GITHUB_PAT, GRAFANA_SERVICE_ACCOUNT_TOKEN, ARGOCD_API_TOKEN in your user environment
    5. AWS sign-in: aws sts get-caller-identity for the read-only DevOps profile
    6. Guard hook test (node .claude/hooks/guard-commands.test.js)
  Exit codes: 0 pass (warnings allowed), 1 errors (or warnings with -Strict), 2 usage error.
.EXAMPLE
  pwsh scripts/Test-ClaudeSetup.ps1
  pwsh scripts/Test-ClaudeSetup.ps1 -SkipAws
#>
[CmdletBinding()]
param(
  [string]$Path = (Split-Path -Parent $PSScriptRoot),
  [switch]$SkipAws,
  [switch]$Strict,
  [switch]$Help
)
if ($Help) { Get-Help $PSCommandPath -Detailed | Out-String | Write-Host; exit 0 }
if (-not (Test-Path $Path -PathType Container)) { Write-Error "Folder not found: $Path"; exit 2 }
$Path = (Resolve-Path $Path).Path

$script:errors = 0; $script:warnings = 0
function Pass([string]$m) { Write-Host "  [PASS] $m" -ForegroundColor Green }
function Warn([string]$m) { Write-Host "  [WARN] $m" -ForegroundColor Yellow; $script:warnings++ }
function Fail([string]$m) { Write-Host "  [FAIL] $m" -ForegroundColor Red; $script:errors++ }
function Section([string]$m) { Write-Host "`n$m" -ForegroundColor Cyan }
function Has([string]$cmd) { [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }
function Read-Json([string]$file) {
  try { Get-Content $file -Raw | ConvertFrom-Json -AsHashtable } catch { $null }
}

Section '1. Tools'
$tools = @(
  @{ n = 'claude'; req = $true; why = 'Claude Code CLI. Install: irm https://claude.ai/install.ps1 | iex' }
  @{ n = 'git'; req = $true; why = 'Git for Windows (also provides Git Bash for the guard hook)' }
  @{ n = 'node'; req = $true; why = 'runs the guard hook; Node.js LTS' }
  @{ n = 'npx'; req = $false; why = 'argocd MCP server' }
  @{ n = 'uvx'; req = $false; why = 'AWS MCP servers (aws, eks, cloudwatch, pricing, prometheus). Install uv' }
  @{ n = 'aws'; req = $true; why = 'AWS CLI v2 for SSO sign-in to AWS MCP servers' }
  @{ n = 'docker'; req = $false; why = 'grafana and terraform MCP servers, Docker builds' }
  @{ n = 'gh'; req = $false; why = 'GitHub CLI for PRs and workflow runs' }
  @{ n = 'kubectl'; req = $false; why = 'EKS troubleshooting scripts' }
  @{ n = 'helm'; req = $false; why = 'Helm validation scripts' }
)
foreach ($t in $tools) {
  if (Has $t.n) { Pass "$($t.n) found" }
  elseif ($t.req) { Fail "$($t.n) not found - $($t.why)" }
  else { Warn "$($t.n) not found - needed for $($t.why)" }
}
if ($IsWindows) {
  $gitBash = @("$env:ProgramFiles\Git\bin\bash.exe", "${env:ProgramFiles(x86)}\Git\bin\bash.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($gitBash) { Pass "Git Bash found ($gitBash) - the guard hook runs with it" }
  else { Fail 'Git Bash not found. The guard hook uses shell "bash". Install Git for Windows.' }
}
if (Has 'claude') {
  $v = (& claude --version 2>$null | Select-Object -First 1)
  if ($v) { Pass "claude version: $v" }
}

Section '2. Toolkit files'
foreach ($f in 'CLAUDE.md', '.claude/settings.json', '.claude/hooks/guard-commands.js') {
  if (Test-Path (Join-Path $Path $f)) { Pass "$f present" } else { Fail "$f missing - run the installer" }
}
$mcpFile = Join-Path $Path '.mcp.json'
$mcp = Read-Json $mcpFile
if (-not (Test-Path $mcpFile)) { Fail '.mcp.json missing' }
elseif (-not $mcp) { Fail '.mcp.json is not valid JSON' }
else { Pass ".mcp.json valid ($($mcp.mcpServers.Count) MCP servers)" }
$settings = Read-Json (Join-Path $Path '.claude/settings.json')
if ((Test-Path (Join-Path $Path '.claude/settings.json')) -and -not $settings) { Fail '.claude/settings.json is not valid JSON' }
elseif ($settings) {
  if ($settings.permissions.defaultMode -eq 'plan') { Pass 'defaultMode is plan' } else { Warn 'defaultMode is not plan' }
  Pass ("write MCP servers disabled: {0}" -f (($settings.disabledMcpjsonServers ?? @()) -join ', '))
}
$counts = [ordered]@{
  agents   = @(Get-ChildItem (Join-Path $Path '.claude/agents') -Filter *.md -EA SilentlyContinue).Count
  skills   = @(Get-ChildItem (Join-Path $Path '.claude/skills') -Recurse -Filter SKILL.md -EA SilentlyContinue).Count
  commands = @(Get-ChildItem (Join-Path $Path '.claude/commands') -Filter *.md -EA SilentlyContinue).Count
  rules    = @(Get-ChildItem (Join-Path $Path '.claude/rules') -Filter *.md -EA SilentlyContinue).Count
}
foreach ($k in $counts.Keys) {
  if ($counts[$k] -gt 0) { Pass "$($counts[$k]) $k" } else { Fail "no $k found under .claude/$k" }
}

Section '3. Personal settings (.claude/settings.local.json)'
$localFile = Join-Path $Path '.claude/settings.local.json'
$env2 = @{}
if (-not (Test-Path $localFile)) {
  Fail 'missing - copy .claude/settings.local.example.json to .claude/settings.local.json and fill it in'
}
else {
  $raw = Get-Content $localFile -Raw
  $local = Read-Json $localFile
  if (-not $local) { Fail 'not valid JSON' }
  else {
    Pass 'valid JSON'
    $env2 = $local.env ?? @{}
    $left = [regex]::Matches($raw, '<[A-Z][A-Z0-9_]+>') | ForEach-Object Value | Select-Object -Unique
    if ($left) { Fail "placeholders still to fill in: $($left -join ', ')" } else { Pass 'no placeholders left' }
    if ($env2.CLAUDE_CODE_USE_BEDROCK -eq '1' -or $env:CLAUDE_CODE_USE_BEDROCK -eq '1') {
      Warn 'Amazon Bedrock override is enabled - remove CLAUDE_CODE_USE_BEDROCK=1 to use Anthropic sign-in'
    }
    else { Pass 'No Bedrock override configured; Anthropic sign-in is checked when Claude Code starts' }
  }
}
$gitignore = Join-Path $Path '.gitignore'
if ((Test-Path $gitignore) -and (Select-String -Path $gitignore -SimpleMatch '.claude/settings.local.json' -Quiet)) {
  Pass '.claude/settings.local.json is gitignored'
}
else { Fail '.claude/settings.local.json is not in .gitignore - personal settings could be committed' }

Section '4. MCP secrets (user environment variables, never in files)'
foreach ($s in @(
    @{ n = 'GITHUB_PAT'; s = 'github' }, @{ n = 'GRAFANA_SERVICE_ACCOUNT_TOKEN'; s = 'grafana' }, @{ n = 'ARGOCD_API_TOKEN'; s = 'argocd' })) {
  $val = [Environment]::GetEnvironmentVariable($s.n)
  if (-not $val -and $IsWindows) { $val = [Environment]::GetEnvironmentVariable($s.n, 'User') }
  if ($val) { Pass "$($s.n) is set (value hidden)" }
  else { Warn "$($s.n) not set - the $($s.s) MCP server will not connect. Set it with: setx $($s.n) <value>" }
}
if ($raw -and $raw -match '(ghp_|github_pat_|glsa_)[A-Za-z0-9_]{10,}') {
  Fail 'a token appears to be written in settings.local.json - move it to a user environment variable'
}

Section '5. AWS MCP sign-in'
if ($SkipAws) { Warn 'skipped (-SkipAws)' }
elseif (-not (Has 'aws')) { Warn 'skipped - aws CLI not installed' }
else {
  $profiles = [ordered]@{
    'read-only DevOps (DEVOPS_AWS_PROFILE)' = $env2.DEVOPS_AWS_PROFILE ?? $env:DEVOPS_AWS_PROFILE ?? 'devops-readonly'
  }
  foreach ($label in $profiles.Keys) {
    $p = $profiles[$label]
    if (-not $p -or $p -match '^<') { Warn "$label profile not configured"; continue }
    $id = & aws sts get-caller-identity --profile $p --output json 2>$null | ConvertFrom-Json -EA SilentlyContinue
    if ($id) { Pass "$label profile '$p' signed in as $($id.Arn)" }
    else { Fail "$label profile '$p' is not signed in - run: aws sso login --profile $p" }
  }
}

Section '6. Guard hook test'
$test = Join-Path $Path '.claude/hooks/guard-commands.test.js'
if (-not (Has 'node')) { Warn 'skipped - node not installed' }
elseif (-not (Test-Path $test)) { Warn 'guard-commands.test.js not found' }
else {
  $out = & node $test 2>&1
  if ($LASTEXITCODE -eq 0) { Pass ($out | Select-Object -Last 1) } else { Fail "hook test failed:`n$($out -join "`n")" }
}

Write-Host ''
$ok = $script:errors -eq 0 -and -not ($Strict -and $script:warnings -gt 0)
Write-Host ("Result: {0} - {1} error(s), {2} warning(s)" -f ($ok ? 'READY' : 'NOT READY'), $script:errors, $script:warnings) -ForegroundColor ($ok ? 'Green' : 'Red')
if ($ok) { Write-Host 'Next: run "claude" in this folder, approve the MCP servers, then try /agents and /mcp.' }
exit ($ok ? 0 : 1)
