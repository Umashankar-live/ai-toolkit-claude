---
name: onboard-new-service
description: Onboard a new Java or React service to build and deploy on EKS end-to-end - ECR repo, Dockerfile, CI pipeline (GitHub Actions / CodePipeline / Azure Pipelines), Helm chart with dev/qa/stg/prd values, Argo CD ApplicationSet entry, IRSA and secrets, alerts and validation. USE WHEN the user says 'add a new service', 'onboard <service>', 'create chart and pipeline for <service>', or a story asks for a new deployable component.
---

# onboard-new-service

## Inputs (ask once)

Service name (kebab-case) - type (java / react) - repo - port - public or internal - needs AWS access (which
resources)? - needs secrets (names)? - needs a database/cache? - owners (team, Jira component).

## Checklist (do in order, validate each)

| # | Item | How |
|---|---|---|
| 1 | ECR repository `<project>/<svc>` (immutable tags, scan on push, lifecycle) | add to `services` in `infra/terraform/envs/*` (Terraform) |
| 2 | IRSA role (if AWS access) | `templates/terraform/modules/irsa-role` → role ARN |
| 3 | Secrets in Secrets Manager (names only) | Terraform `aws_secretsmanager_secret` (no values) |
| 4 | Dockerfile | skill `dockerfile-java-maven` or `dockerfile-react` |
| 5 | CI pipeline | agent `pipeline-engineer` (template per CI tool) |
| 6 | Helm chart `deploy/helm/<svc>/` | copy `templates/helm/app/`, set name, port, probes, ingress, SA role ARN, externalSecret |
| 7 | Argo CD | add `<svc>` to the ApplicationSet generator list |
| 8 | Alerts + dashboard | skill `grafana-alert-authoring` (service label) |
| 9 | Docs | `docs/runbooks/<svc>.md`: owners, endpoints, dashboards, alerts, rollback |

## Validation gate

`validate-helm --chart <svc>`, `compare-helm-values --chart <svc> --fail-on-drift`, `validate-pipelines`,
`validate-terraform`. All exit 0 (missing tools noted).

## First deploy

Terraform PR (plan reviewed) → apply by owner → CI PR → first main build pushes image and bumps dev → Argo CD syncs dev
→ verify health → promote with `argocd-gitops-deploy`.
