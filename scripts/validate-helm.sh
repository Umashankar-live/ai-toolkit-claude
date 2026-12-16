#!/usr/bin/env bash
# Lint, render and audit Helm charts for every environment values file.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: validate-helm.sh [--charts-dir deploy/helm] [--chart <name>] [--changed-only] [--base origin/main]
                        [--set k=v]... [--allowed-registry <regex>] [--strict]
Lints, renders and audits each chart x values-<env>.yaml. Exit 0 pass, 1 errors, 2 usage.
EOF
}

CHARTS_DIR=deploy/helm CHART='' CHANGED=0 BASE=origin/main SETS=()
REGISTRY='^[0-9]{12}\.dkr\.ecr\.[a-z0-9-]+\.amazonaws\.com/'
while [[ $# -gt 0 ]]; do
  case $1 in
    --charts-dir) CHARTS_DIR=$2; shift 2 ;;
    --chart) CHART=$2; shift 2 ;;
    --changed-only) CHANGED=1; shift ;;
    --base) BASE=$2; shift 2 ;;
    --set) SETS+=(--set "$2"); shift 2 ;;
    --allowed-registry) REGISTRY=$2; shift 2 ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

require_tool helm "https://helm.sh/docs/intro/install/" || { print_summary "Helm validation"; finish; }
[[ -d "$CHARTS_DIR" ]] || { echo "Charts dir not found: $CHARTS_DIR" >&2; exit 2; }

charts=()
for c in "$CHARTS_DIR"/*/; do
  c=${c%/}
  [[ -f "$c/Chart.yaml" ]] || continue
  [[ -n "$CHART" && "$(basename "$c")" != "$CHART" ]] && continue
  charts+=("$c")
done
if [[ $CHANGED == 1 ]]; then
  mapfile -t changed < <(changed_files "$BASE")
  filtered=()
  for c in "${charts[@]+"${charts[@]}"}"; do
    for f in "${changed[@]+"${changed[@]}"}"; do
      if [[ "$f" == "${c#./}/"* ]]; then filtered+=("$c"); break; fi
    done
  done
  charts=("${filtered[@]+"${filtered[@]}"}")
fi
if [[ ${#charts[@]} -eq 0 ]]; then log_info "No charts to validate"; print_summary "Helm validation"; finish; fi

HAVE_KUBECONFORM=0
have kubeconform && HAVE_KUBECONFORM=1 || log_warn "skipped: kubeconform not installed (install: https://github.com/yannh/kubeconform)"

audit() { # rendered-file values-file is-env-file
  local rendered=$1 vf=$2 env_file=$3 img
  while read -r img; do
    img=${img#*image:}; img=$(echo "$img" | tr -d ' "'"'")
    [[ -z "$img" ]] && continue
    if [[ $env_file == 1 ]] && ! grep -Eq -e "$REGISTRY" <<<"$img"; then
      if [[ "$img" == public.ecr.aws/* ]]; then log_warn "image from public.ecr.aws (mirror to ECR): $img" "$vf"
      else log_error "image not from the allowed ECR registry: $img" "$vf"; fi
    fi
    if [[ "$img" == *:latest || "${img##*/}" != *:* ]] && [[ "$img" != *@sha256:* ]]; then
      log_warn "untagged or :latest image: $img" "$vf"
    fi
  done < <(grep -E '^[[:space:]-]*image:[[:space:]]*[^[:space:]]' "$rendered" || true)

  if grep -Eq 'privileged:[[:space:]]*true' "$rendered"; then log_error "privileged: true found" "$vf"; fi

  awk 'BEGIN{RS="\n---"} /\nkind: (Deployment|StatefulSet)/ {
         name="?"; if (match($0, /\n  name: [^\n]+/)) name=substr($0, RSTART+9, RLENGTH-9)
         if ($0 !~ /limits:/) print "no resource limits in " name
         if ($0 !~ /requests:/) print "no resource requests in " name
         if ($0 !~ /readinessProbe:/) print "no readinessProbe in " name
         if ($0 !~ /livenessProbe:/) print "no livenessProbe in " name
         if ($0 !~ /runAsNonRoot: true/) print "runAsNonRoot not true in " name
       }' "$rendered" | while read -r msg; do echo "WARNMSG $msg"; done >"$rendered.warn"
  while read -r _ msg; do log_warn "$msg" "$vf"; done <"$rendered.warn"

  while read -r cls; do
    cls=$(echo "${cls#*ingressClassName:}" | tr -d ' "')
    if [[ "$cls" != alb ]]; then log_warn "Ingress class is '$cls' (expected alb)" "$vf"; fi
  done < <(grep -E 'ingressClassName:' "$rendered" || true)
  return 0
}

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

for c in "${charts[@]}"; do
  name=$(basename "$c")
  mapfile -t vfiles < <(ls "$c"/values-*.yaml 2>/dev/null || true)
  env_files=1
  if [[ ${#vfiles[@]} -eq 0 ]]; then vfiles=("$c/values.yaml"); env_files=0; fi
  for vf in "${vfiles[@]}"; do
    e0=$ERRORS w0=$WARNINGS
    label="$name ($(basename "$vf"))"
    if ! out=$(helm lint --strict "$c" -f "$vf" "${SETS[@]+"${SETS[@]}"}" 2>&1); then
      log_error "helm lint failed: $(echo "$out" | grep -E '\[ERROR\]|Error' | head -5 | tr '\n' ' ')" "$vf"
    fi
    rendered="$tmpdir/$name-$(basename "$vf" .yaml).out"
    if helm template "$name" "$c" -f "$vf" "${SETS[@]+"${SETS[@]}"}" >"$rendered" 2>"$rendered.err"; then
      if [[ $HAVE_KUBECONFORM == 1 ]] && ! kc=$(kubeconform -strict -ignore-missing-schemas -summary "$rendered" 2>&1); then
        log_error "kubeconform: $(echo "$kc" | head -5 | tr '\n' ' ')" "$vf"
      fi
      audit "$rendered" "$vf" "$env_files"
    else
      log_error "helm template failed: $(head -5 "$rendered.err" | tr '\n' ' ')" "$vf"
    fi
    e=$((ERRORS - e0)) w=$((WARNINGS - w0))
    if [[ $e -eq 0 ]]; then log_ok "$label"; add_result "$label" pass "$e" "$w"; else add_result "$label" FAIL "$e" "$w"; fi
  done
done

print_summary "Helm validation"
finish
