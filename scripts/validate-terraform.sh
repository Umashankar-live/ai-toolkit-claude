#!/usr/bin/env bash
# Validate Terraform: fmt, init -backend=false + validate, tflint, checkov/trivy config and static checks.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: validate-terraform.sh [--path infra/terraform] [--changed-only] [--base origin/main] [--strict]
Never runs plan/apply and never touches remote state. Exit 0 pass, 1 errors, 2 usage.
EOF
}

ROOT=infra/terraform CHANGED=0 BASE=origin/main
while [[ $# -gt 0 ]]; do
  case $1 in
    --path) ROOT=$2; shift 2 ;;
    --changed-only) CHANGED=1; shift ;;
    --base) BASE=$2; shift 2 ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done
[[ -d "$ROOT" ]] || { echo "Path not found: $ROOT" >&2; exit 2; }

mapfile -t dirs < <(find "$ROOT" -type f -name '*.tf' -not -path '*/.terraform/*' -exec dirname {} \; | sort -u)
if [[ $CHANGED == 1 ]]; then
  mapfile -t changed < <(changed_files "$BASE")
  keep=()
  for d in "${dirs[@]+"${dirs[@]}"}"; do
    for c in "${changed[@]+"${changed[@]}"}"; do [[ "$c" == "${d#./}/"* ]] && { keep+=("$d"); break; }; done
  done
  dirs=("${keep[@]+"${keep[@]}"}")
fi
if [[ ${#dirs[@]} -eq 0 ]]; then log_info "No Terraform directories to validate"; print_summary "Terraform validation"; finish; fi

HAVE_TF=0 HAVE_TFLINT=0 SCANNER=''
require_tool terraform "https://developer.hashicorp.com/terraform/install" && HAVE_TF=1 || true
have tflint && HAVE_TFLINT=1 || log_info "tflint not installed; lint skipped (https://github.com/terraform-linters/tflint)"
if have checkov; then SCANNER=checkov; elif have trivy; then SCANNER=trivy
else log_warn "skipped: security scan (install checkov or trivy)"; fi

if [[ $HAVE_TF == 1 ]] && ! out=$(terraform fmt -check -recursive "$ROOT" 2>&1); then
  log_error "terraform fmt: unformatted files: $(echo "$out" | tr '\n' ' ') (run terraform fmt -recursive)" "$ROOT"
fi

for d in "${dirs[@]}"; do
  e0=$ERRORS w0=$WARNINGS
  for f in "$d"/*.tf; do
    if has_crlf "$f"; then log_error "CRLF line endings (convert to LF)" "$f"; fi
    if grep -Eq '^[[:space:]]*(access_key|secret_key)[[:space:]]*=[[:space:]]*"[^"$]' "$f" || grep -Eq 'AKIA[0-9A-Z]{16}' "$f"; then
      log_error "hardcoded AWS credentials (use profiles, OIDC or IRSA)" "$f"
    fi
    while read -r m; do log_warn "registry module $m has no version pin" "$f"; done < <(
      awk '/^[[:space:]]*module[[:space:]]+"/ { inmod=1; src=""; ver=0; name=$2; next }
           inmod && /^[[:space:]]*source[[:space:]]*=/ { src=$0 }
           inmod && /^[[:space:]]*version[[:space:]]*=/ { ver=1 }
           inmod && /^}/ { if (src != "" && src !~ /"(\.|\/|git::|github\.com|s3::)/ && !ver) print name; inmod=0 }' "$f")
  done
  if grep -lq 'backend[[:space:]]*"' "$d"/*.tf 2>/dev/null && ! grep -Eq 'required_version' "$d"/*.tf; then
    log_warn "root module without terraform required_version" "$d"
  fi
  if [[ $HAVE_TF == 1 ]]; then
    if ! out=$(terraform -chdir="$d" init -backend=false -input=false -no-color 2>&1); then
      log_error "terraform init failed: $(echo "$out" | grep -E 'Error' | head -3 | tr '\n' ' ')" "$d"
    elif ! out=$(terraform -chdir="$d" validate -no-color 2>&1); then
      log_error "terraform validate: $(echo "$out" | grep -A2 -E 'Error' | head -6 | tr '\n' ' ')" "$d"
    fi
  fi
  if [[ $HAVE_TFLINT == 1 ]] && ! out=$(tflint --chdir="$d" --no-color 2>&1); then
    log_error "tflint: $(echo "$out" | head -5 | tr '\n' ' ')" "$d"
  fi
  case $SCANNER in
    checkov) if ! out=$(checkov -d "$d" --quiet --compact --framework terraform 2>&1); then log_error "checkov: $(echo "$out" | grep -E 'Check:|FAILED' | head -6 | tr '\n' ' ')" "$d"; fi ;;
    trivy) if ! out=$(trivy config --exit-code 1 --severity HIGH,CRITICAL --quiet "$d" 2>&1); then log_error "trivy config: $(echo "$out" | grep -E 'HIGH|CRITICAL' | head -6 | tr '\n' ' ')" "$d"; fi ;;
  esac
  e=$((ERRORS - e0)) w=$((WARNINGS - w0))
  if [[ $e -eq 0 ]]; then log_ok "$d"; add_result "$d" pass "$e" "$w"; else add_result "$d" FAIL "$e" "$w"; fi
done

print_summary "Terraform validation"
finish
