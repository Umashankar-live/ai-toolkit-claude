---
name: helm-validate
description: Lint, render and audit the Helm charts for every environment values file (dev, qa, stg, prd). USE WHEN a chart or values file under deploy/helm changed, before raising or approving a PR that touches charts, when Argo CD shows a ComparisonError / helm template error, or the user says 'validate the chart', 'helm lint', 'will this render in prd'.
---

# helm-validate

Runs `scripts/validate-helm.sh` (bash) or `scripts/Test-HelmCharts.ps1` (pwsh). For each chart × `values-<env>.yaml`:
`helm lint --strict`, `helm template`, kubeconform (if installed) and an audit of the rendered manifests:

| Check | Level |
|---|---|
| lint / render fails | error |
| image not from ECR (`<12 digits>.dkr.ecr.<region>.amazonaws.com/`) in an env file | error |
| `public.ecr.aws/` image | warning |
| `privileged: true` | error |
| `:latest` / untagged image | warning |
| container without requests/limits, readiness/liveness probe, or `runAsNonRoot` | warning |
| Ingress class not `alb` | warning |

## Steps

1. Run **one** command for the scope:

   | Scope | bash | pwsh |
   |---|---|---|
   | My branch | `scripts/validate-helm.sh --changed-only` | `pwsh scripts/Test-HelmCharts.ps1 -ChangedOnly` |
   | One chart | `scripts/validate-helm.sh --chart backend` | `pwsh scripts/Test-HelmCharts.ps1 -Chart backend` |
   | All | `scripts/validate-helm.sh` | `pwsh scripts/Test-HelmCharts.ps1` |

2. Report the summary table, then each error with its fix:
   - `nil pointer evaluating ... .X` → key `X` missing in that env file → skill `env-values-parity`, add it, re-run.
   - `[ERROR] templates/...` → template bug at the file/line shown.
   - Registry error → use the ECR repo, or mirror the image (skill `ecr-image-mirror`).
   - Probe/limits/securityContext warnings → fix in values (see `.claude/rules/helm-gitops.md`).
3. Re-run until exit 0. Warnings may stay if justified; list them.
