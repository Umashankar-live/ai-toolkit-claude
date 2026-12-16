#!/usr/bin/env bash
# Read-only EKS pod diagnostics: unhealthy pods, describe, logs, warning events, Helm/Argo CD state and likely cause.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: eks-pod-diagnostics.sh --namespace <ns> [--app <name>] [--selector <k=v>] [--cluster <eks-name> --region <r> [--profile <p>]]
                              [--context <kube-context>] [--tail 100] [--out report.md]
Read-only (get/describe/logs only). --app filters by app.kubernetes.io/name=<app>. Exit 0 ok, 1 access/tool error, 2 usage.
EOF
}

NS='' APP='' SEL='' CLUSTER='' REGION=${AWS_REGION:-} PROFILE='' CTX='' TAIL=100 OUT=''
while [[ $# -gt 0 ]]; do
  case $1 in
    --namespace|-n) NS=$2; shift 2 ;;
    --app) APP=$2; shift 2 ;;
    --selector|-l) SEL=$2; shift 2 ;;
    --cluster) CLUSTER=$2; shift 2 ;;
    --region) REGION=$2; shift 2 ;;
    --profile) PROFILE=$2; shift 2 ;;
    --context) CTX=$2; shift 2 ;;
    --tail) TAIL=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done
[[ -n "$NS" ]] || { echo "--namespace is required" >&2; usage; exit 2; }
[[ -z "$SEL" && -n "$APP" ]] && SEL="app.kubernetes.io/name=$APP"

have kubectl || { log_error "kubectl not installed (https://kubernetes.io/docs/tasks/tools/)"; exit 1; }
if [[ -n "$CLUSTER" ]]; then
  have aws || { log_error "aws CLI not installed (needed for --cluster)"; exit 1; }
  args=(eks update-kubeconfig --name "$CLUSTER")
  [[ -n "$REGION" ]] && args+=(--region "$REGION")
  [[ -n "$PROFILE" ]] && args+=(--profile "$PROFILE")
  aws "${args[@]}" >/dev/null || { log_error "aws eks update-kubeconfig failed (aws sso login? correct profile/region?)"; exit 1; }
fi
K=(kubectl -n "$NS")
[[ -n "$CTX" ]] && K+=(--context "$CTX")
SELARG=()
[[ -n "$SEL" ]] && SELARG=(-l "$SEL")

report=$(mktemp)
trap 'rm -f "$report"' EXIT
emit() { printf '%s\n' "$*" >>"$report"; }
block() { emit '```text'; cat >>"$report"; emit '```'; }

if ! "${K[@]}" get pods "${SELARG[@]}" >/dev/null 2>"$report.err"; then
  log_error "cannot list pods in $NS: $(head -3 "$report.err" | tr '\n' ' ')"; rm -f "$report.err"; exit 1
fi
rm -f "$report.err"

emit "# Pod diagnostics: namespace \`$NS\`${SEL:+ selector \`$SEL\`}"
emit "_Context: $(kubectl config current-context 2>/dev/null || echo unknown) - $(date -u +%Y-%m-%dT%H:%MZ)_"
emit ""
emit "## Pods"
cols='NAME:.metadata.name,PHASE:.status.phase,READY:.status.containerStatuses[*].ready,RESTARTS:.status.containerStatuses[*].restartCount,WAITING:.status.containerStatuses[*].state.waiting.reason,LAST:.status.containerStatuses[*].lastState.terminated.reason,NODE:.spec.nodeName'
pods=$("${K[@]}" get pods "${SELARG[@]}" -o custom-columns="$cols" 2>/dev/null || true)
echo "$pods" | block

evidence=''
unhealthy=0
while read -r name phase ready restarts waiting last _; do
  [[ -z "$name" || "$name" == NAME ]] && continue
  total=0; IFS=, read -ra rs <<<"$restarts"; for x in "${rs[@]}"; do [[ "$x" =~ ^[0-9]+$ ]] && total=$((total + x)); done
  if [[ "$phase" == Succeeded ]] || [[ "$phase" == Running && "$ready" != *false* && $total -eq 0 ]]; then continue; fi
  unhealthy=$((unhealthy + 1))
  [[ $unhealthy -gt 5 ]] && { emit "_More unhealthy pods omitted._"; break; }
  evidence+=" $phase $waiting $last"
  emit ""; emit "## Pod \`$name\` ($phase, restarts $total)"
  desc=$("${K[@]}" describe pod "$name" 2>&1 || true)
  evidence+=$'\n'"$desc"
  emit "### Describe (state and events)"
  echo "$desc" | grep -E -A4 '^\s+(State|Last State):|Reason:|Message:|^Events:' | tail -60 | block
  emit "### Logs (last $TAIL lines)"
  logs=$("${K[@]}" logs "$name" --all-containers --tail "$TAIL" 2>&1 || true)
  evidence+=$'\n'"$logs"
  echo "$logs" | block
  if [[ $total -gt 0 ]]; then
    emit "### Previous container logs"
    prev=$("${K[@]}" logs "$name" --all-containers --previous --tail "$TAIL" 2>&1 || true)
    evidence+=$'\n'"$prev"
    echo "$prev" | block
  fi
done <<<"$pods"
[[ $unhealthy -eq 0 ]] && emit "" && emit "All selected pods are Ready with no restarts."

emit ""; emit "## Warning events (latest 20)"
ev=$("${K[@]}" get events --field-selector type=Warning --sort-by=.lastTimestamp 2>&1 | tail -20 || true)
evidence+=$'\n'"$ev"
echo "$ev" | block

if have helm; then
  emit ""; emit "## Helm releases"
  hargs=(-n "$NS"); [[ -n "$CTX" ]] && hargs+=(--kube-context "$CTX")
  helm list "${hargs[@]}" -a 2>&1 | block
  if [[ -n "$APP" ]] && helm status "$APP" "${hargs[@]}" >/dev/null 2>&1; then
    helm history "$APP" "${hargs[@]}" --max 5 2>&1 | block
  fi
fi
emit ""; emit "## Argo CD"
if [[ -n "$APP" ]] && have argocd; then argocd app get "$APP" --grpc-web 2>&1 | head -40 | block
else
  kubectl get applications.argoproj.io -A ${CTX:+--context "$CTX"} -o custom-columns='NAME:.metadata.name,DEST:.spec.destination.namespace,SYNC:.status.sync.status,HEALTH:.status.health.status' 2>&1 |
    { if [[ -n "$APP" ]]; then grep -E "NAME|$APP"; else grep -E "NAME|[[:space:]]$NS[[:space:]]"; fi || true; } | block
fi

emit ""; emit "## Likely cause"
found=0
cause() { if grep -Eq -- "$1" <<<"$evidence"; then emit "- **$2**: $3"; found=1; fi; }
cause 'ImagePullBackOff|ErrImagePull' 'Image pull' 'Check the ECR repo/tag exists, the node role has ECR read access and the image is not from a public registry (skill ecr-image-mirror).'
cause 'OOMKilled' 'Out of memory' 'Raise the memory limit or cap the JVM heap (-XX:MaxRAMPercentage=75); compare with Grafana memory usage.'
cause 'CrashLoopBackOff' 'Container crash loop' 'Read the previous container logs above for the stack trace; check config/secrets and dependencies (DB, queues).'
cause 'FailedScheduling|Insufficient (cpu|memory)|didn.t match .*(affinity|selector)|untolerated taint' 'Pending / unschedulable' 'Lower requests, fix nodeSelector/tolerations, or check node group / Karpenter capacity.'
cause 'CreateContainerConfigError|secret .* not found|configmap .* not found|SecretSyncedError' 'Missing Secret/ConfigMap' 'Check the ExternalSecret status and the AWS Secrets Manager key; kubectl get externalsecret -n '"$NS"'.'
cause '(Readiness|Liveness|Startup) probe failed' 'Probe failures' 'Check probe path/port; add a startupProbe for slow JVM start-up; increase initialDelay/failureThreshold.'
cause 'WebIdentityErr|AssumeRoleWithWebIdentity|not authorized to perform|AccessDenied' 'IRSA / AWS permissions' 'Check the service account role-arn annotation, the IAM role trust (oidc sub = system:serviceaccount:'"$NS"':<sa>) and the role policy.'
[[ $found -eq 0 ]] && emit "- No known pattern matched; read the events and logs above."

if [[ -n "$OUT" ]]; then cp "$report" "$OUT"; log_info "Report written to $OUT"; fi
cat "$report"
