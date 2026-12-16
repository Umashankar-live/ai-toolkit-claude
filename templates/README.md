# Golden starter templates

Production-sensible starting points for a new AWS project: EKS + ECR, Helm + Argo CD (GitOps), Terraform,
Java 21 Spring Boot (Maven) backends and React (Vite) frontends. Copy a template into the target repository,
replace the placeholders, then validate (helm lint, terraform validate, pipeline lint).

## Placeholders

Replace every placeholder before use. They are quoted wherever YAML or HCL would otherwise break, so templates
still lint and render with the placeholders in place.

| Placeholder | Meaning | Example |
|---|---|---|
| `<AWS_ACCOUNT_ID>` | 12-digit AWS account that hosts ECR / EKS | `123456789012` |
| `<AWS_REGION>` | AWS region | `us-east-1` |
| `<PROJECT>` | Short project name (lowercase, kebab-case). Used for ECR prefix, namespaces, Argo CD project | `orders` |
| `<SERVICE>` | Deployable service name (lowercase, kebab-case). Equals chart folder and ECR repo suffix | `orders-api` |
| `<GITOPS_REPO_URL>` | HTTPS URL of the GitOps repository Argo CD watches | `https://github.com/acme/orders-gitops.git` |
| `<ORG>` | GitHub organisation / Azure DevOps organisation | `acme` |
| `<REPO>` | Application repository name (GitHub OIDC trust) | `orders-api` |
| `<AWS_SERVICE_CONNECTION>` | Azure DevOps AWS Toolkit service connection (OIDC / assume role) | `aws-orders-oidc` |
| `<ACM_CERTIFICATE_ARN>` | ACM certificate ARN for the ALB HTTPS listener | `arn:aws:acm:us-east-1:123456789012:certificate/...` |
| `<DOMAIN>` | Base DNS domain; ingress host is `<SERVICE>.<env>.<DOMAIN>` | `example.com` |
| `<TF_STATE_BUCKET>` | S3 bucket that stores Terraform state | `orders-tfstate-123456789012` |

Derived values:

- ECR image: `<AWS_ACCOUNT_ID>.dkr.ecr.<AWS_REGION>.amazonaws.com/<PROJECT>/<SERVICE>`
- Kubernetes namespace per environment: `<PROJECT>-<env>` (`dev`, `qa`, `stg`, `prd`)
- IRSA role: `<PROJECT>-<env>-<SERVICE>` (or EKS Pod Identity association, see `terraform/modules/irsa-role`)

## Templates and where they go in the target repo

| Template | Copy to (target repo) | Notes |
|---|---|---|
| `docker/java-maven/Dockerfile`, `.dockerignore` | `<service-root>/Dockerfile` | Multi-stage Maven build, JRE 21 runtime, UID 10001 |
| `docker/react/Dockerfile`, `nginx.conf`, `.dockerignore` | `<service-root>/` | Vite build, unprivileged nginx on 8080 |
| `helm/app/` | `deploy/helm/<SERVICE>/` | One generic chart for Java and React services |
| `argocd/appproject.yaml`, `applicationset.yaml` | `deploy/argocd/` (GitOps repo) | AppProject + ApplicationSet over services x envs |
| `ci/github-actions/*.yml` | `.github/workflows/` | OIDC to AWS, Trivy, ECR push, GitOps bump, promote |
| `ci/aws-codebuild/buildspec-*.yml` | repo root (`buildspec-*.yml`) | CodeBuild build, scan, push and GitOps bump |
| `ci/aws-codepipeline/README.md` | docs | CodePipeline V2 layout; infra in `terraform/modules/cicd-codepipeline` |
| `ci/azure-pipelines/*.yml`, `templates/aws-ecr-push.yml` | `.pipelines/` (keep `templates/` sub-folder) | AWS Toolkit service connection with OIDC |
| `terraform/envs/dev/` | `infra/terraform/envs/<env>/` | Copy per env; change `environment`, CIDRs, sizes, state key |
| `terraform/modules/*` | `infra/terraform/modules/<m>/` | `github-oidc`, `irsa-role`, `cicd-codepipeline`, `eks-addons` |
| `monitoring/prometheus-rules/app-alerts.yaml` | `monitoring/prometheus-rules/` | PrometheusRule CRD (kube-prometheus-stack) |
| `monitoring/amp/rules.yaml` | `monitoring/amp/` | Plain rule file for `aws_prometheus_rule_group_namespace` |
| `monitoring/grafana/dashboards/service-overview.json` | `monitoring/grafana/dashboards/` | `${datasource}` template variable |
| `github/CODEOWNERS.example` | `.github/CODEOWNERS` | |
| `github/pull_request_template.md` | `.github/pull_request_template.md` | DevOps checklist |

Target repo layout:

```text
<service>/Dockerfile
deploy/helm/<service>/            Chart.yaml, values*.yaml, templates/
deploy/argocd/                    appproject.yaml, applicationset.yaml
infra/terraform/envs/<env>/       dev, qa, stg, prd
infra/terraform/modules/<m>/
monitoring/
.github/workflows/ | buildspec-*.yml | .pipelines/ (azure-pipelines*.yml)
```

## Conventions

- Environments: `dev`, `qa`, `stg`, `prd`. Every `values-<env>.yaml` has the same key set; check parity after edits.
- `image.tag` in `values-<env>.yaml` is the single field CI updates. `"0.0.0-replace"` is a placeholder overwritten
  by the first GitOps bump. Promotion to qa/stg/prd is a PR that copies the tag (see `argocd/README.md`).
- CI authenticates to AWS with OIDC only (GitHub OIDC provider, CodeBuild service role, or Azure DevOps AWS Toolkit
  OIDC). Never store static AWS keys.
- Pods get AWS access through IRSA (`eks.amazonaws.com/role-arn` on the ServiceAccount). EKS Pod Identity is the
  alternative: create an `aws_eks_pod_identity_association` and leave `serviceAccount.roleArn` empty.
- Images are scanned with Trivy and fail on `HIGH,CRITICAL` (unfixed ignored). ECR tags are immutable.
- Versions are pinned: actions by major tag, Terraform modules with `~> X.Y`, base images by explicit tag.

## Validate

```bash
for env in dev qa stg prd; do
  helm lint --strict deploy/helm/<service> -f deploy/helm/<service>/values-$env.yaml
  helm template <service> deploy/helm/<service> -f deploy/helm/<service>/values-$env.yaml >/dev/null
done
terraform -chdir=infra/terraform/envs/dev fmt -check && terraform -chdir=infra/terraform/envs/dev validate
```
