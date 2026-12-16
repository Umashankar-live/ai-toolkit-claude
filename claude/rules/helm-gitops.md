---
paths:
  - "deploy/helm/**"
  - "deploy/argocd/**"
---

# Helm + Argo CD conventions

## Charts (`deploy/helm/<service>/`)

- Start from `templates/helm/app/`. Files: `values.yaml` (defaults) + `values-dev.yaml`, `values-qa.yaml`,
  `values-stg.yaml`, `values-prd.yaml`. **All env files have the same key set** — check with
  `scripts/compare-helm-values.sh --chart <c> --fail-on-drift`.
- `image.repository` is the ECR URL; `image.tag` is the **only** field CI writes. Do not hand-edit tags in dev.
- Every container: requests and limits, readiness + liveness (+ startup for Java) probes, `runAsNonRoot: true`,
  `readOnlyRootFilesystem: true` (emptyDir for `/tmp`), drop ALL capabilities, no `privileged`.
- Java: probes on `/actuator/health/readiness` and `/actuator/health/liveness`, `JAVA_TOOL_OPTIONS` with
  `-XX:MaxRAMPercentage=75`; memory limit = request.
- Ingress: `ingressClassName: alb` (AWS Load Balancer Controller), `target-type: ip`, HTTPS with ACM certificate,
  shared `group.name` per environment.
- AWS access from pods: ServiceAccount annotation `eks.amazonaws.com/role-arn` (IRSA) or an EKS Pod Identity
  association. Never mount AWS keys.
- Secrets: `ExternalSecret` from AWS Secrets Manager. Never put secret values in values files.
- prd: replicas ≥ 2, PDB enabled, HPA enabled, topology spread across zones.
- Chart `version` bumps only when templates change; app version is the image tag.

## Argo CD (`deploy/argocd/`)

- One `AppProject` per project; `ApplicationSet` generates one Application per service × env.
- dev and qa: automated sync with prune + selfHeal. stg and prd: manual sync (or automated after a PR approval
  policy) — never auto-prune prd without review.
- Do not use `argocd app set` or UI parameter overrides; Git is the source of truth.

## Validate

`scripts/validate-helm.sh --changed-only` (or `pwsh scripts/Test-HelmCharts.ps1 -ChangedOnly`) must exit 0.
