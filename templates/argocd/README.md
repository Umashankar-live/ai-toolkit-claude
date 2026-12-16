# Argo CD (GitOps) templates

Copy to `deploy/argocd/` in the GitOps repository (`<GITOPS_REPO_URL>`) and apply once:

```bash
kubectl apply -n argocd -f deploy/argocd/appproject.yaml
kubectl apply -n argocd -f deploy/argocd/applicationset.yaml
```

(Or let an Argo CD "app of apps" Application manage `deploy/argocd/`.)

| File | Purpose |
|---|---|
| `appproject.yaml` | AppProject `<PROJECT>`: source repo restricted to `<GITOPS_REPO_URL>`, destinations restricted to namespaces `<PROJECT>-*` |
| `applicationset.yaml` | Two ApplicationSets (matrix: services x envs). `dev`/`qa` sync automatically with prune + selfHeal; `stg`/`prd` sync manually |

Each generated Application renders `deploy/helm/<service>` with `values.yaml` + `values-<env>.yaml` into namespace
`<PROJECT>-<env>` (created by Argo CD, `CreateNamespace=true`, `ServerSideApply=true`).

## Promotion flow

`image.tag` in `deploy/helm/<SERVICE>/values-<env>.yaml` is the only field CI changes.

1. **Build** (push to `main` in the app repo): CI builds, tests, scans with Trivy and pushes
   `<AWS_ACCOUNT_ID>.dkr.ecr.<AWS_REGION>.amazonaws.com/<PROJECT>/<SERVICE>:<short-sha>` (immutable tag).
2. **dev**: CI commits `image.tag: <short-sha>` to `values-dev.yaml` in the GitOps repo. Argo CD auto-syncs `dev`.
3. **qa**: the `promote` workflow (or a manual PR) copies the dev tag into `values-qa.yaml`. Merge -> auto-sync.
4. **stg / prd**: same PR flow (`qa -> stg`, `stg -> prd`) with required reviewers / CODEOWNERS on the env file.
   After merge, an operator syncs the Application in Argo CD (manual sync) and watches rollout + alerts.

The same image digest moves through every environment; nothing is rebuilt per environment.

## Rollback

Revert the promotion commit (or set `image.tag` back to the previous tag) in the env file and merge. For `stg`/`prd`
sync manually; `dev`/`qa` sync automatically. Avoid `argocd app rollback` on auto-synced apps: selfHeal reverts it.

## Adding a service

1. Copy `templates/helm/app` to `deploy/helm/<service>/` and fill the env values files.
2. Add `- service: <service>` to both ApplicationSets.
3. Create the ECR repo + IRSA role in Terraform (`services` variable).
