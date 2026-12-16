---
paths:
  - "infra/terraform/**"
  - "**/*.tf"
  - "**/*.tfvars"
---

# Terraform conventions

- Layout: `infra/terraform/envs/<env>/` are the roots (one state each); reusable code in `infra/terraform/modules/`.
  Starter: `templates/terraform/`.
- State: S3 backend with `use_lockfile = true` (or DynamoDB lock table on older Terraform), encrypted bucket,
  versioning on, one key per env. Never commit `*.tfstate`, `.terraform/` or real `*.tfvars` with secrets.
- Pin: `required_version`, providers with `~>`, registry modules with `version = "~> X.Y"`. Commit
  `.terraform.lock.hcl`.
- Prefer `terraform-aws-modules/*` (vpc, eks, ecr, iam) over hand-written resources.
- Tags through the provider `default_tags` (`Project`, `Environment`, `ManagedBy = "terraform"`, `Owner`).
- IAM: least privilege, no `*:*`, no IAM users or access keys; CI uses OIDC roles (`modules/github-oidc`), pods use
  IRSA/Pod Identity (`modules/irsa-role`).
- Security: S3 block public access, encryption at rest (KMS where required), EKS private endpoint or restricted
  public CIDRs, ECR `scan_on_push` + immutable tags.
- Changes to stg/prd: plan in the PR (CI comments the plan), apply only after approval. Agents never run
  `terraform apply` or `destroy`; they show the plan and the command.
- Validate: `scripts/validate-terraform.sh --changed-only` / `pwsh scripts/Test-Terraform.ps1 -ChangedOnly`
  (fmt, validate, tflint, checkov/trivy config if installed).
