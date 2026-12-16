#!/usr/bin/env bash
# Check that this machine and repository are ready to use the Claude Code DevOps toolkit. Changes nothing.
# Exit codes: 0 pass (warnings allowed), 1 errors (or warnings with --strict), 2 usage error.
set -uo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/check-claude-setup.sh [--path <repo>] [--skip-aws] [--strict]

  --path <repo>  repository to check (default: the folder above scripts/)
  --skip-aws     do not call aws sts get-caller-identity
  --strict       treat warnings as errors

Checks: tools, toolkit files, .claude/settings.local.json, MCP secret variables, AWS MCP sign-in, guard hook test.
EOF
}

ROOT="$(cd "$(dirname "$0")/.." && pwd)" SKIP_AWS=0 STRICT=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --path) ROOT="${2:-}"; shift 2 ;;
    --skip-aws) SKIP_AWS=1; shift ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -d "$ROOT" ]] || { echo "Folder not found: $ROOT" >&2; exit 2; }
ROOT="$(cd "$ROOT" && pwd)"

ERRORS=0 WARNINGS=0
pass() { printf '  \033[32m[PASS]\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m[WARN]\033[0m %s\n' "$1"; WARNINGS=$((WARNINGS+1)); }
fail() { printf '  \033[31m[FAIL]\033[0m %s\n' "$1"; ERRORS=$((ERRORS+1)); }
section() { printf '\n\033[36m%s\033[0m\n' "$1"; }
has() { command -v "$1" >/dev/null 2>&1; }
# json_get <file> <js expression on j>  -> prints result, empty on error (needs node)
json_get() { node -e "try{const j=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8'));const v=($2);process.stdout.write(v==null?'':String(v))}catch(e){process.exit(1)}" "$1" 2>/dev/null; }

section '1. Tools'
check_tool() { # name required why
  if has "$1"; then pass "$1 found"
  elif [[ "$2" == 1 ]]; then fail "$1 not found - $3"
  else warn "$1 not found - needed for $3"; fi
}
check_tool claude 1 'Claude Code CLI. Install: curl -fsSL https://claude.ai/install.sh | bash'
check_tool git 1 'git'
check_tool node 1 'runs the guard hook; Node.js LTS'
check_tool npx 0 'argocd MCP server'
check_tool uvx 0 'AWS MCP servers (aws, eks, cloudwatch, pricing, prometheus). Install uv'
check_tool aws 1 'AWS CLI v2 for SSO sign-in to AWS MCP servers'
check_tool docker 0 'grafana and terraform MCP servers, Docker builds'
check_tool gh 0 'GitHub CLI for PRs and workflow runs'
check_tool kubectl 0 'EKS troubleshooting scripts'
check_tool helm 0 'Helm validation scripts'
has claude && pass "claude version: $(claude --version 2>/dev/null | head -1)"

section '2. Toolkit files'
for f in CLAUDE.md .claude/settings.json .claude/hooks/guard-commands.js; do
  [[ -f "$ROOT/$f" ]] && pass "$f present" || fail "$f missing - run the installer"
done
if [[ ! -f "$ROOT/.mcp.json" ]]; then fail '.mcp.json missing'
elif has node; then
  n=$(json_get "$ROOT/.mcp.json" 'Object.keys(j.mcpServers).length') && pass ".mcp.json valid ($n MCP servers)" || fail '.mcp.json is not valid JSON'
fi
if has node && [[ -f "$ROOT/.claude/settings.json" ]]; then
  mode=$(json_get "$ROOT/.claude/settings.json" 'j.permissions.defaultMode') || fail '.claude/settings.json is not valid JSON'
  [[ "$mode" == plan ]] && pass 'defaultMode is plan' || warn 'defaultMode is not plan'
  pass "write MCP servers disabled: $(json_get "$ROOT/.claude/settings.json" '(j.disabledMcpjsonServers||[]).join(", ")')"
fi
count() { find "$ROOT/.claude/$1" -name "$2" -type f 2>/dev/null | wc -l | tr -d ' '; }
for kind in agents skills commands rules; do
  if [[ $kind == skills ]]; then n=$(count "$kind" 'SKILL.md'); else n=$(count "$kind" '*.md'); fi
  [[ "$n" -gt 0 ]] && pass "$n $kind" || fail "no $kind found under .claude/$kind"
done

section '3. Personal settings (.claude/settings.local.json)'
LOCAL="$ROOT/.claude/settings.local.json"
env_get() { has node && json_get "$LOCAL" "(j.env||{})['$1']"; }
if [[ ! -f "$LOCAL" ]]; then
  fail 'missing - cp .claude/settings.local.example.json .claude/settings.local.json and fill it in'
elif has node && ! json_get "$LOCAL" '1' >/dev/null; then
  fail 'not valid JSON'
else
  pass 'valid JSON'
  left=$(grep -oE '<[A-Z][A-Z0-9_]+>' "$LOCAL" | sort -u | tr '\n' ' ')
  [[ -n "$left" ]] && fail "placeholders still to fill in: $left" || pass 'no placeholders left'
  if [[ "$(env_get CLAUDE_CODE_USE_BEDROCK)" == 1 || "${CLAUDE_CODE_USE_BEDROCK:-}" == 1 ]]; then
    warn 'Amazon Bedrock override is enabled - remove CLAUDE_CODE_USE_BEDROCK=1 to use Anthropic sign-in'
  else
    pass 'No Bedrock override configured; Anthropic sign-in is checked when Claude Code starts'
  fi
  grep -qE '(ghp_|github_pat_|glsa_)[A-Za-z0-9_]{10,}' "$LOCAL" \
    && fail 'a token appears to be written in settings.local.json - move it to an environment variable'
fi
if [[ -f "$ROOT/.gitignore" ]] && grep -qF '.claude/settings.local.json' "$ROOT/.gitignore"; then
  pass '.claude/settings.local.json is gitignored'
else
  fail '.claude/settings.local.json is not in .gitignore - personal settings could be committed'
fi

section '4. MCP secrets (environment variables, never in files)'
for pair in GITHUB_PAT:github GRAFANA_SERVICE_ACCOUNT_TOKEN:grafana ARGOCD_API_TOKEN:argocd; do
  n=${pair%%:*} s=${pair##*:}
  if [[ -n "${!n:-}" ]]; then pass "$n is set (value hidden)"
  else warn "$n not set - the $s MCP server will not connect. Add 'export $n=...' to your shell profile"; fi
done

section '5. AWS MCP sign-in'
if [[ $SKIP_AWS -eq 1 ]]; then warn 'skipped (--skip-aws)'
elif ! has aws; then warn 'skipped - aws CLI not installed'
else
  devops=$( [[ -f "$LOCAL" ]] && env_get DEVOPS_AWS_PROFILE || true )
  devops=${devops:-${DEVOPS_AWS_PROFILE:-devops-readonly}}
  if [[ -z "$devops" || "$devops" == \<* ]]; then warn 'read-only DevOps profile not configured'
  elif arn=$(aws sts get-caller-identity --profile "$devops" --query Arn --output text 2>/dev/null); then
    pass "read-only DevOps profile '$devops' signed in as $arn"
  else
    fail "read-only DevOps profile '$devops' is not signed in - run: aws sso login --profile $devops"
  fi
fi

section '6. Guard hook test'
TEST="$ROOT/.claude/hooks/guard-commands.test.js"
if ! has node; then warn 'skipped - node not installed'
elif [[ ! -f "$TEST" ]]; then warn 'guard-commands.test.js not found'
elif out=$(node "$TEST" 2>&1); then pass "$(echo "$out" | tail -1)"
else fail "hook test failed: $out"
fi

echo
if [[ $ERRORS -eq 0 && ! ( $STRICT -eq 1 && $WARNINGS -gt 0 ) ]]; then
  printf '\033[32mResult: READY - %d error(s), %d warning(s)\033[0m\n' "$ERRORS" "$WARNINGS"
  echo 'Next: run "claude" in this folder, approve the MCP servers, then try /agents and /mcp.'
  exit 0
fi
printf '\033[31mResult: NOT READY - %d error(s), %d warning(s)\033[0m\n' "$ERRORS" "$WARNINGS"
exit 1
