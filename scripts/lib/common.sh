# shellcheck shell=bash
# Shared helpers for the bash scripts. Usage: . "$(dirname "$0")/lib/common.sh"

ERRORS=0
WARNINGS=0
STRICT=${STRICT:-0}
SUMMARY_ROWS=()

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RED=$'\e[31m' C_YEL=$'\e[33m' C_GRN=$'\e[32m' C_OFF=$'\e[0m'
else
  C_RED='' C_YEL='' C_GRN='' C_OFF=''
fi

ci_name() {
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then echo github
  elif [[ -n "${TF_BUILD:-}" ]]; then echo ado
  elif [[ -n "${CODEBUILD_BUILD_ID:-}" ]]; then echo codebuild
  else echo local; fi
}

_annotate() { # level msg [file]
  local level=$1 msg=$2 file=${3:-}
  case "$(ci_name)" in
    github) echo "::$level${file:+ file=$file}::$msg" ;;
    ado) echo "##vso[task.logissue type=$level${file:+;sourcepath=$file}]$msg" ;;
    *) if [[ $level == error ]]; then echo "${C_RED}ERROR${C_OFF} ${file:+$file: }$msg"
       else echo "${C_YEL}WARN${C_OFF}  ${file:+$file: }$msg"; fi ;;
  esac
}
log_error() { ERRORS=$((ERRORS + 1)); _annotate error "$1" "${2:-}"; }
log_warn() { WARNINGS=$((WARNINGS + 1)); _annotate warning "$1" "${2:-}"; }
log_ok() { echo "${C_GRN}OK${C_OFF}    $*"; }
log_info() { echo "INFO  $*"; }

have() { command -v "$1" >/dev/null 2>&1; }

# require_tool <tool> <install hint>: 0 if present, else warn (error with --strict) and return 1
require_tool() {
  have "$1" && return 0
  if [[ "$STRICT" == 1 ]]; then log_error "$1 not installed (install: $2)"
  else log_warn "skipped: $1 not installed (install: $2)"; fi
  return 1
}

# changed_files [base]: paths changed vs merge-base + staged + unstaged + untracked
changed_files() {
  local base=${1:-origin/main} mb='' b
  for b in "$base" main HEAD~1; do
    mb=$(git merge-base HEAD "$b" 2>/dev/null || true)
    [[ -n "$mb" ]] && break
  done
  {
    if [[ -n "$mb" ]]; then git diff --name-only "$mb" HEAD; fi
    git diff --name-only --cached
    git diff --name-only
    git ls-files --others --exclude-standard
  } 2>/dev/null | sed '/^$/d' | sort -u
}

# tr instead of grep: Git for Windows grep strips CR before matching
has_crlf() { [[ -f "$1" && $(tr -dc '\r' <"$1" | wc -c) -gt 0 ]]; }

# yaml_parse_errors <file>...: prints "file<TAB>error" for invalid YAML files (uses helm fromYaml; no-op without helm)
yaml_parse_errors() {
  have helm || return 0
  local tmp i=0 f out
  tmp=$(mktemp -d)
  mkdir -p "$tmp/in" "$tmp/templates"
  printf 'apiVersion: v2\nname: yamlparse\nversion: 0.1.0\n' >"$tmp/Chart.yaml"
  for f in "$@"; do
    cp "$f" "$tmp/in/f$i.yaml"
    printf '#NPA %s\n{{ .Files.Get "in/f%s.yaml" | fromYaml | toJson }}\n' "$i" "$i" >>"$tmp/templates/out.yaml"
    i=$((i + 1))
  done
  out=$(helm template yp "$tmp" 2>&1) || true
  rm -rf "$tmp"
  echo "$out" | awk -v list="$(printf '%s\n' "$@")" '
    BEGIN { split(list, F, "\n") }
    /^#NPA / { idx = $2 + 1; next }
    idx && /^\{"Error":/ { m = $0; sub(/^\{"Error":"/, "", m); sub(/"\}$/, "", m); printf "%s\t%s\n", F[idx], m; idx = 0; next }
    { idx = 0 }'
}

# Failure classification: "regex@@category@@fix"
CI_PATTERNS=(
  'AccessDenied|not authorized to perform|ExpiredToken|InvalidIdentityToken|AssumeRoleWithWebIdentity|Could not load credentials@@AWS auth / OIDC@@Check the role trust policy (sub/aud), id-token: write and the role policy (skill aws-oidc-ci-auth)'
  'denied: User|repository .* does not exist|no basic auth credentials|RepositoryNotFoundException@@ECR@@Create the ECR repo (Terraform); allow ecr:PutImage/UploadLayerPart for the CI role; log in to ECR before push'
  'BUILD FAILURE|Tests run: .*(Failures|Errors): [1-9]|Could not resolve dependencies|COMPILATION ERROR@@Maven build/test@@Test failures -> app team with test names; dependency errors -> repository/proxy settings'
  'npm ERR!|ERESOLVE|Module not found|Test Suites: .* failed|ELIFECYCLE@@npm / React build@@Lockfile drift -> npm install and commit package-lock.json; failing tests -> app team'
  'failed to solve|COPY failed|pull access denied|toomanyrequests@@Docker build@@Check build context/.dockerignore; pull base images from the ECR mirror (skill ecr-image-mirror)'
  'UPGRADE FAILED|timed out waiting|ComparisonError|OutOfSync|Degraded@@Helm / Argo CD@@Run validate-helm; check Argo CD events and pods (skill eks-pod-troubleshoot)'
  'Error acquiring the state lock|Terraform .*Error|Error: .*(resource|provider|module)@@Terraform@@Run validate-terraform; confirm no other run holds the lock before force-unlock'
  'Total: [1-9].*(HIGH|CRITICAL)|(HIGH|CRITICAL): [1-9]|govulncheck|dependency-check|npm audit|Vulnerabilit(y|ies) found|CVE-[0-9]{4}-@@Vulnerability scan@@Upgrade the base image/dependency, or add a time-boxed exception (.trivyignore / suppression) (skill trivy-triage)'
  'No space left|OOMKilled|out of memory|Rate exceeded|TooManyRequests|ThrottlingException@@Runner / infrastructure@@Larger runner/compute type or retry; check service quotas'
)

# classify_text < text : prints "category@@fix"
classify_text() {
  local text p
  text=$(cat)
  for p in "${CI_PATTERNS[@]}"; do
    if grep -Eq -- "${p%%@@*}" <<<"$text"; then echo "${p#*@@}"; return 0; fi
  done
  echo "Unknown@@Read the error lines; escalate to the owner of the failing step"
}

add_result() { SUMMARY_ROWS+=("$1|$2|$3|$4"); } # item status errors warnings

print_summary() {
  local r a b c d
  echo
  echo "## ${1:-Summary}"
  echo "| Item | Status | Errors | Warnings |"
  echo "|---|---|---|---|"
  for r in "${SUMMARY_ROWS[@]+"${SUMMARY_ROWS[@]}"}"; do
    IFS='|' read -r a b c d <<<"$r"
    echo "| $a | $b | $c | $d |"
  done
  echo
  echo "Total: $ERRORS error(s), $WARNINGS warning(s)"
}

finish() { if [[ $ERRORS -gt 0 ]]; then exit 1; fi; exit 0; }
