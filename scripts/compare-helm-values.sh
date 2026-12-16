#!/usr/bin/env bash
# Report Helm values keys present in some environment files but missing from others.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: compare-helm-values.sh [--charts-dir deploy/helm] [--chart <name>] [--envs dev,qa,stg,prd] [--fail-on-drift]
Compares keys across values-<env>.yaml per chart. Drift is a warning, or an error with --fail-on-drift.
Exit 0 pass, 1 errors, 2 usage.
EOF
}

CHARTS_DIR=deploy/helm CHART='' ENVS='' FAIL_ON_DRIFT=0
while [[ $# -gt 0 ]]; do
  case $1 in
    --charts-dir) CHARTS_DIR=$2; shift 2 ;;
    --chart) CHART=$2; shift 2 ;;
    --envs) ENVS=$2; shift 2 ;;
    --fail-on-drift) FAIL_ON_DRIFT=1; shift ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

require_tool helm "https://helm.sh/docs/intro/install/" || { print_summary "Values parity"; finish; }
[[ -d "$CHARTS_DIR" ]] || { echo "Charts dir not found: $CHARTS_DIR" >&2; exit 2; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/keys/templates"
printf 'apiVersion: v2\nname: keys\nversion: 0.0.1\n' >"$tmp/keys/Chart.yaml"
cat >"$tmp/keys/templates/keys.yaml" <<'EOF'
{{- define "walk" -}}
{{- $p := .p -}}
{{- range $k, $v := .v -}}
{{- if and (kindIs "map" $v) (gt (len $v) 0) -}}
{{- include "walk" (dict "p" (printf "%s%s." $p $k) "v" $v) -}}
{{- else }}
# KEY {{ $p }}{{ $k }}
{{- end -}}
{{- end -}}
{{- end -}}
{{ include "walk" (dict "p" "" "v" .Values) }}
EOF

keys_of() { # values-file -> sorted keys
  helm template k "$tmp/keys" -f "$1" 2>/dev/null | sed -n 's/^# KEY //p' | sort -u
}

for c in "$CHARTS_DIR"/*/; do
  c=${c%/}; name=$(basename "$c")
  [[ -f "$c/Chart.yaml" ]] || continue
  [[ -n "$CHART" && "$name" != "$CHART" ]] && continue
  envs=()
  if [[ -n "$ENVS" ]]; then IFS=, read -ra envs <<<"$ENVS"
  else for f in "$c"/values-*.yaml; do [[ -e "$f" ]] && { e=${f##*/values-}; envs+=("${e%.yaml}"); }; done; fi
  if [[ ${#envs[@]} -lt 2 ]]; then log_info "$name: fewer than 2 env files, skipped"; continue; fi

  e0=$ERRORS w0=$WARNINGS
  : >"$tmp/union"
  for e in "${envs[@]}"; do
    f="$c/values-$e.yaml"
    if [[ ! -f "$f" ]]; then log_error "missing values file for env '$e'" "$f"; : >"$tmp/$name-$e"; continue; fi
    keys_of "$f" >"$tmp/$name-$e"
    cat "$tmp/$name-$e" >>"$tmp/union"
  done
  sort -u "$tmp/union" -o "$tmp/union"
  for e in "${envs[@]}"; do
    [[ -f "$c/values-$e.yaml" ]] || continue
    while read -r key; do
      [[ -z "$key" ]] && continue
      msg="$name: key '$key' missing in $e"
      if [[ $FAIL_ON_DRIFT == 1 ]]; then log_error "$msg" "$c/values-$e.yaml"; else log_warn "$msg" "$c/values-$e.yaml"; fi
    done < <(comm -23 "$tmp/union" "$tmp/$name-$e")
  done
  e=$((ERRORS - e0)) w=$((WARNINGS - w0))
  if [[ $e -eq 0 && $w -eq 0 ]]; then log_ok "$name: ${envs[*]} in parity"; add_result "$name" pass 0 0
  elif [[ $e -eq 0 ]]; then add_result "$name" drift "$e" "$w"
  else add_result "$name" FAIL "$e" "$w"; fi
done

print_summary "Values parity"
finish
