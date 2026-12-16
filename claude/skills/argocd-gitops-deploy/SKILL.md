---
name: argocd-gitops-deploy
description: Deploy and promote services through Git with Argo CD - read current versions per environment, promote an image tag dev → qa → stg → prd via a PR, check sync/health, and roll back by reverting. USE WHEN the user says 'deploy', 'promote backend to qa', 'what version is in prd', 'roll back', 'is the app synced', or sets up Argo CD ApplicationSets.
---

# argocd-gitops-deploy

Model: CI pushes the image (tag = short SHA) and writes it to `deploy/helm/<svc>/values-dev.yaml`. Promotion copies
the tag to the next env file in a PR. Argo CD syncs (auto for dev/qa, manual or gated for stg/prd).

## What is where

- Current versions: `image.tag` in each `values-<env>.yaml`, and live via the `argocd` MCP (`get_application`).
- Apps: `deploy/argocd/applicationset.yaml` (service × env) and `appproject.yaml` - starters in `templates/argocd/`.

## Promote `<svc>` from `<from>` to `<to>`

1. Read both tags. Check the source env is Synced + Healthy in Argo CD and has no firing alerts (`grafana`).
2. Check the image exists in ECR (`aws` MCP: `ecr describe-images` for the tag).
3. Branch `promote/<svc>-<to>-<tag>`, edit only `image.tag` in `values-<to>.yaml`, run `helm-validate` for the chart.
4. Show the diff + PR text (from tag, to tag, commits between them: `git log <oldsha>..<newsha>` in the app repo if
   available, Jira keys). **Ask** before push and PR. GitHub: `.github/workflows/promote.yml` can do this too.
5. After merge: dev/qa auto-sync - watch status. stg/prd - the approver syncs in Argo CD (or you, with
   `argocd-write`, only after an explicit "yes" and only if policy allows).
6. Verify: Argo CD Synced + Healthy, pods Ready, error rate normal for 10 minutes.

## Roll back

Revert the promotion PR (or set the previous tag) → PR → sync. Never `argocd app rollback` on an auto-sync app (it
gets overwritten) and never edit live resources.

## Troubleshoot sync

OutOfSync forever → diff in Argo CD (ignored fields, HPA replicas → `ignoreDifferences`); ComparisonError → render
error, run `helm-validate`; Degraded → `eks-pod-troubleshoot`.
