---
name: terraform-validate
description: Format-check, validate, lint and security-scan Terraform under infra/terraform, and review a plan. USE WHEN a .tf/.tfvars file changed, before a Terraform PR, when 'terraform validate' or plan fails, or the user says 'validate terraform', 'check my IaC', 'review this plan'.
---

# terraform-validate

## Steps

1. Run: `scripts/validate-terraform.sh --changed-only` or `pwsh scripts/Test-Terraform.ps1 -ChangedOnly`.
   It runs `terraform fmt -check -recursive`, `init -backend=false` + `validate` per root, `tflint` (if installed),
   `checkov` or `trivy config` (if installed), and always-on checks: hardcoded `access_key`/`secret_key` (error),
   registry modules without `version` (warning), roots without `required_version` (warning).
2. Fix: `terraform fmt -recursive infra/terraform` for format errors; look up correct arguments with the `terraform` MCP
   for validate errors; follow `.claude/rules/terraform.md` for security findings.
3. Plan review (user runs `terraform -chdir=infra/terraform/envs/<env> plan -no-color` and pastes it, or shares
   `terraform show -json tfplan`):
   - count create / update / replace (`-/+`) / destroy;
   - flag destroy or replace of stateful resources (EKS cluster/node group, RDS, S3, KMS key, ECR repo);
   - flag IAM changes that broaden access, security group `0.0.0.0/0` ingress, public S3;
   - say "safe to apply" only if none of the above, otherwise list what needs sign-off.
4. Never run apply/destroy/state commands.
