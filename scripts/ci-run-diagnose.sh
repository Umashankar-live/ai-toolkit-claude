#!/usr/bin/env bash
# Diagnose a failed CI run (GitHub Actions, CodeBuild, CodePipeline, Azure Pipelines): failing step, error lines, likely cause.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: ci-run-diagnose.sh --url <run-url>
       ci-run-diagnose.sh --provider github       --run-id <id> [--repo owner/name]
       ci-run-diagnose.sh --provider codebuild    --build-id <project:uuid> [--region r] [--profile p]
       ci-run-diagnose.sh --provider codepipeline --pipeline-name <name>    [--region r] [--profile p]
       ci-run-diagnose.sh --provider ado          --org <org> --project <project> --build-id <id>
Read-only. Prints a markdown report (also to --out). Exit 0 report produced, 1 tool/access error, 2 usage.
EOF
}

PROVIDER='' URL='' RUN_ID='' REPO='' BUILD_ID='' PIPELINE='' ORG='' PROJECT='' REGION=${AWS_REGION:-} PROFILE='' OUT=''
while [[ $# -gt 0 ]]; do
  case $1 in
    --provider) PROVIDER=$2; shift 2 ;;
    --url) URL=$2; shift 2 ;;
    --run-id) RUN_ID=$2; shift 2 ;;
    --repo) REPO=$2; shift 2 ;;
    --build-id) BUILD_ID=$2; shift 2 ;;
    --pipeline-name) PIPELINE=$2; shift 2 ;;
    --org) ORG=$2; shift 2 ;;
    --project) PROJECT=$2; shift 2 ;;
    --region) REGION=$2; shift 2 ;;
    --profile) PROFILE=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

if [[ -n "$URL" ]]; then
  if [[ "$URL" =~ github\.com/([^/]+/[^/]+)/actions/runs/([0-9]+) ]]; then PROVIDER=github REPO=${BASH_REMATCH[1]} RUN_ID=${BASH_REMATCH[2]}
  elif [[ "$URL" =~ dev\.azure\.com/([^/]+)/([^/]+)/_build/results\?buildId=([0-9]+) ]]; then PROVIDER=ado ORG=${BASH_REMATCH[1]} PROJECT=${BASH_REMATCH[2]} BUILD_ID=${BASH_REMATCH[3]}
  else echo "Unrecognised URL; use --provider with ids" >&2; exit 2; fi
fi
case $PROVIDER in
  github) [[ -n "$RUN_ID" ]] || { echo "--run-id required" >&2; exit 2; } ;;
  codebuild) [[ -n "$BUILD_ID" ]] || { echo "--build-id required" >&2; exit 2; } ;;
  codepipeline) [[ -n "$PIPELINE" ]] || { echo "--pipeline-name required" >&2; exit 2; } ;;
  ado) [[ -n "$ORG" && -n "$PROJECT" && -n "$BUILD_ID" ]] || { echo "--org, --project and --build-id required" >&2; exit 2; } ;;
  *) echo "--provider must be github|codebuild|codepipeline|ado (or pass --url)" >&2; usage; exit 2 ;;
esac

AWSARGS=()
[[ -n "$REGION" ]] && AWSARGS+=(--region "$REGION")
[[ -n "$PROFILE" ]] && AWSARGS+=(--profile "$PROFILE")
SUMMARY='' FAILED='' LOG=''

codebuild_diag() { # build-id
  local id=$1 info group stream
  info=$(aws codebuild batch-get-builds --ids "$id" "${AWSARGS[@]}" --output text \
    --query 'builds[0].[projectName,buildStatus,currentPhase,sourceVersion,logs.groupName,logs.streamName]') || { log_error "aws codebuild batch-get-builds failed"; exit 1; }
  read -r _proj _status _phase _src group stream <<<"$info"
  SUMMARY+="CodeBuild $id: $_status (phase $_phase, source $_src)"$'\n'
  FAILED+=$(aws codebuild batch-get-builds --ids "$id" "${AWSARGS[@]}" --output text \
    --query 'builds[0].phases[?phaseStatus==`FAILED` || phaseStatus==`FAULT` || phaseStatus==`TIMED_OUT`].[phaseType,contexts[0].message]' || true)$'\n'
  if [[ -n "$group" && "$group" != None ]]; then
    LOG+=$(aws logs get-log-events --log-group-name "$group" --log-stream-name "$stream" --limit 1000 "${AWSARGS[@]}" \
      --query 'events[].message' --output text 2>&1 | tr '\t' '\n' || true)
  fi
}

case $PROVIDER in
  github)
    have gh || { log_error "gh CLI not installed (https://cli.github.com/)"; exit 1; }
    R=(); [[ -n "$REPO" ]] && R=(--repo "$REPO")
    SUMMARY=$(gh run view "$RUN_ID" "${R[@]}" --json workflowName,displayTitle,status,conclusion,headBranch,headSha,event,url \
      --jq '"\(.workflowName): \(.displayTitle)\nstatus \(.status)/\(.conclusion) on \(.headBranch)@\(.headSha[0:8]) (\(.event))\n\(.url)"') || { log_error "gh run view failed (gh auth login? correct --repo?)"; exit 1; }
    FAILED=$(gh run view "$RUN_ID" "${R[@]}" --json jobs \
      --jq '.jobs[] | select(.conclusion=="failure" or .conclusion=="timed_out" or .conclusion=="cancelled") | "\(.name): " + ([.steps[] | select(.conclusion=="failure") | .name] | join(", "))' || true)
    LOG=$(gh run view "$RUN_ID" "${R[@]}" --log-failed 2>&1 || true)
    ;;
  codebuild)
    have aws || { log_error "aws CLI not installed"; exit 1; }
    codebuild_diag "$BUILD_ID"
    ;;
  codepipeline)
    have aws || { log_error "aws CLI not installed"; exit 1; }
    state=$(aws codepipeline get-pipeline-state --name "$PIPELINE" "${AWSARGS[@]}" --output text \
      --query 'stageStates[].actionStates[?latestExecution.status==`Failed`][].[actionName,latestExecution.externalExecutionId,latestExecution.errorDetails.message]') || { log_error "aws codepipeline get-pipeline-state failed"; exit 1; }
    SUMMARY="CodePipeline $PIPELINE"$'\n'
    FAILED=$state
    while IFS=$'\t' read -r action ext _msg; do
      [[ "$ext" == *:* ]] && codebuild_diag "$ext"
    done <<<"$state"
    ;;
  ado)
    have curl || { log_error "curl not installed"; exit 1; }
    require_tool jq "https://jqlang.github.io/jq/ (or use Get-CiRunFailure.ps1)" || { finish; }
    if [[ -n "${ADO_PAT:-}" ]]; then AUTH="Authorization: Basic $(printf ':%s' "$ADO_PAT" | base64 | tr -d '\n')"
    elif have az; then AUTH="Authorization: Bearer $(az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv)"
    else log_error "set ADO_PAT or install az CLI and run az login"; exit 1; fi
    base="https://dev.azure.com/$ORG/$PROJECT/_apis/build/builds/$BUILD_ID"
    build=$(curl -fsS -H "$AUTH" "$base?api-version=7.1") || { log_error "cannot read build $BUILD_ID (auth/permissions?)"; exit 1; }
    SUMMARY=$(jq -r '"\(.definition.name) #\(.buildNumber): \(.status)/\(.result) on \(.sourceBranch)@\(.sourceVersion[0:8])\n\(._links.web.href)"' <<<"$build")
    timeline=$(curl -fsS -H "$AUTH" "$base/timeline?api-version=7.1")
    FAILED=$(jq -r '.records[] | select(.result=="failed") | "\(.type) \(.name)" + (if .issues then ": " + ([.issues[].message] | join(" | ")) else "" end)' <<<"$timeline")
    for lid in $(jq -r '.records[] | select(.result=="failed" and .type=="Task" and .log != null) | .log.id' <<<"$timeline" | head -3); do
      LOG+=$(curl -fsS -H "$AUTH" "$base/logs/$lid?api-version=7.1" || true)$'\n'
    done
    ;;
esac

errors=$(printf '%s\n%s\n' "$FAILED" "$LOG" | grep -Ei 'error|fail|exception|denied|fatal|refused|not found|timed out' | grep -viE 'warn|0 failed|failures: 0' | head -60 || true)
cls=$(printf '%s\n%s\n' "$FAILED" "$LOG" | classify_text)

report=$(cat <<EOF
# CI failure diagnosis ($PROVIDER)

## Run
\`\`\`text
$SUMMARY
\`\`\`

## Failing jobs / steps
\`\`\`text
${FAILED:-(none reported)}
\`\`\`

## Error lines (max 60)
\`\`\`text
${errors:-(no error lines matched; read the full log)}
\`\`\`

## Likely cause
- **${cls%%@@*}**: ${cls#*@@}
EOF
)
if [[ -n "$OUT" ]]; then printf '%s\n' "$report" >"$OUT"; log_info "Report written to $OUT"; fi
printf '%s\n' "$report"
