#!/usr/bin/env bash
# Validate CI pipeline YAML: GitHub Actions, AWS CodeBuild buildspecs and Azure Pipelines.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: validate-pipelines.sh [--path <dir-or-file>]... [--changed-only] [--base origin/main] [--strict]
Default files: .github/workflows/*.yml, **/buildspec*.yml, azure-pipelines*.yml, .pipelines/**/*.yml
Exit 0 pass, 1 errors, 2 usage.
EOF
}

PATHS=() CHANGED=0 BASE=origin/main
while [[ $# -gt 0 ]]; do
  case $1 in
    --path) PATHS+=("$2"); shift 2 ;;
    --changed-only) CHANGED=1; shift ;;
    --base) BASE=$2; shift 2 ;;
    --strict) STRICT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

is_pipeline() { [[ "$1" =~ (^|/)\.github/workflows/[^/]+\.ya?ml$ || "$1" =~ (^|/)buildspec[^/]*\.ya?ml$ || "$1" =~ (^|/)azure-pipelines[^/]*\.ya?ml$ || "$1" =~ (^|/)\.pipelines/.+\.ya?ml$ ]]; }

files=()
if [[ ${#PATHS[@]} -gt 0 ]]; then
  for p in "${PATHS[@]}"; do
    if [[ -d "$p" ]]; then mapfile -t -O "${#files[@]}" files < <(find "$p" -type f \( -name '*.yml' -o -name '*.yaml' \) -not -path '*/node_modules/*' | sort)
    elif [[ -f "$p" ]]; then files+=("$p")
    else echo "Path not found: $p" >&2; exit 2; fi
  done
else
  while read -r f; do is_pipeline "$f" && files+=("$f"); done < <(find . -type f \( -name '*.yml' -o -name '*.yaml' \) -not -path '*/node_modules/*' -not -path './.git/*' | sed 's|^\./||' | sort)
fi
if [[ $CHANGED == 1 ]]; then
  mapfile -t changed < <(changed_files "$BASE")
  keep=()
  for f in "${files[@]+"${files[@]}"}"; do
    for c in "${changed[@]+"${changed[@]}"}"; do [[ "${f#./}" == "$c" ]] && { keep+=("$f"); break; }; done
  done
  files=("${keep[@]+"${keep[@]}"}")
fi
if [[ ${#files[@]} -eq 0 ]]; then log_info "No pipeline files to validate"; print_summary "Pipeline validation"; finish; fi

KEY_RE='AKIA[0-9A-Z]{16}|[Aa][Ww][Ss]_[Ss][Ee][Cc][Rr][Ee][Tt]_[Aa][Cc][Cc][Ee][Ss][Ss]_[Kk][Ee][Yy][[:space:]]*[:=][[:space:]]*["'"'"']?[A-Za-z0-9/+=]{40}'

declare -A PARSE_ERR=()
while IFS=$'\t' read -r f msg; do [[ -n "$f" ]] && PARSE_ERR[$f]=$msg; done < <(yaml_parse_errors "${files[@]}")
have helm || log_warn "skipped: YAML parse check (helm not installed)"

HAVE_ACTIONLINT=0
have actionlint && HAVE_ACTIONLINT=1

for f in "${files[@]}"; do
  e0=$ERRORS w0=$WARNINGS kind=other
  [[ "$f" =~ \.github/workflows/ ]] && kind=github
  [[ "$(basename "$f")" == buildspec* ]] && kind=buildspec
  [[ "$(basename "$f")" == azure-pipelines* || "$f" =~ (^|/)\.pipelines/ ]] && kind=ado

  if has_crlf "$f"; then log_error "CRLF line endings (convert to LF)" "$f"; fi
  if [[ -n "${PARSE_ERR[$f]:-}" ]]; then log_error "YAML parse error: ${PARSE_ERR[$f]}" "$f"; fi
  if grep -Eq -e "$KEY_RE" "$f"; then log_error "static AWS access key in file (use OIDC / a secret store)" "$f"; fi

  case $kind in
    github)
      if [[ $HAVE_ACTIONLINT == 1 ]]; then
        if ! out=$(actionlint -no-color "$f" 2>&1); then log_error "actionlint: $(echo "$out" | head -5 | tr '\n' ' ')" "$f"; fi
      fi
      if ! grep -Eq '^permissions:' "$f"; then log_warn "no top-level permissions: block (default token is broad)" "$f"; fi
      if grep -q 'configure-aws-credentials' "$f" && ! grep -Eq 'id-token:[[:space:]]*write' "$f"; then
        log_error "configure-aws-credentials without 'id-token: write' (OIDC will fail)" "$f"
      fi
      while read -r u; do log_warn "action pinned to a branch: ${u#*uses:}" "$f"; done < <(grep -E 'uses:[[:space:]]*[^[:space:]]+@(main|master)[[:space:]]*$' "$f" || true)
      ;;
    buildspec)
      if ! grep -Eq '^version:[[:space:]]*0\.2' "$f"; then log_error "buildspec must declare 'version: 0.2'" "$f"; fi
      if ! grep -Eq '^phases:' "$f"; then log_error "buildspec has no 'phases:' section" "$f"; fi
      ;;
    ado)
      dir=$(dirname "$f")
      while read -r t; do
        t=${t#*template:}; t=$(echo "$t" | sed -E 's/^[[:space:]]*["'"'"']?//; s/["'"'"']?[[:space:]]*(#.*)?$//')
        [[ -z "$t" || "$t" == *'${{'* ]] && continue
        if [[ "$t" == *@* ]]; then log_warn "cross-repo template not checked: $t" "$f"; continue; fi
        if [[ "$t" == /* ]]; then cand=".${t}"; else cand="$dir/$t"; fi
        if [[ ! -f "$cand" ]]; then log_error "template not found: $t (looked for $cand)" "$f"; fi
      done < <(grep -E '^[[:space:]-]*template:[[:space:]]*[^[:space:]]' "$f" || true)
      ;;
  esac

  e=$((ERRORS - e0)) w=$((WARNINGS - w0))
  if [[ $e -eq 0 ]]; then log_ok "$f ($kind)"; add_result "$f" pass "$e" "$w"; else add_result "$f" FAIL "$e" "$w"; fi
done

[[ $HAVE_ACTIONLINT == 1 ]] || log_info "actionlint not installed; GitHub Actions semantic checks skipped (https://github.com/rhysd/actionlint)"
print_summary "Pipeline validation"
finish
