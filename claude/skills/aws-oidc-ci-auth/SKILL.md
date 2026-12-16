---
name: aws-oidc-ci-auth
description: Set up or fix keyless AWS authentication for CI - GitHub Actions OIDC, Azure DevOps OIDC via the AWS Toolkit service connection, and CodeBuild service roles - with least-privilege IAM for ECR push and EKS/GitOps steps. USE WHEN a pipeline needs AWS access, fails with AccessDenied / AssumeRoleWithWebIdentity errors, static AWS keys must be removed, or the user says 'set up OIDC', 'CI cannot push to ECR'.
---

# aws-oidc-ci-auth

## GitHub Actions

1. Terraform `templates/terraform/modules/github-oidc`: OIDC provider `token.actions.githubusercontent.com`
   (audience `sts.amazonaws.com`) + role per repo. Trust `sub` conditions:
   `repo:<org>/<repo>:ref:refs/heads/main` (push builds), `repo:<org>/<repo>:pull_request` (PR builds, read-only
   role), `repo:<org>/<repo>:environment:<env>` (deploy jobs using GitHub environments).
2. Workflow: `permissions: { id-token: write, contents: read }` and
   `aws-actions/configure-aws-credentials@v4` with `role-to-assume: arn:aws:iam::<acct>:role/<name>` and `aws-region`.
3. Policy: ECR push to `arn:aws:ecr:<region>:<acct>:repository/<project>/*` + `ecr:GetAuthorizationToken` (`*`).
   Nothing else unless needed (no EKS access - GitOps does deployment).

## Azure DevOps

AWS Toolkit for Azure DevOps → AWS service connection with "Use OIDC" and the role ARN; IAM OIDC provider
`vstoken.dev.azure.com/<org-guid>`, audience `api://AzureADTokenExchange`, `sub`
`sc://<org>/<project>/<service-connection-name>`. Tasks use `awsCredentials: <connection>`.

## CodeBuild / CodePipeline

No OIDC needed: the CodeBuild project service role (see `templates/terraform/modules/cicd-codepipeline`) gets the
same ECR policy, CloudWatch Logs write, S3 artifacts, and Secrets Manager read for the GitOps token only.

## Debug AccessDenied

| Error | Fix |
|---|---|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | trust `sub`/`aud` mismatch - compare with the token claims (branch, environment, PR) |
| `Could not load credentials` / no `id-token` | add `id-token: write` permission |
| `ecr:InitiateLayerUpload` denied | repo ARN in policy wrong (prefix/region/account) |
| `ExpiredToken` | job longer than session; set `role-duration-seconds` (≤ role max) |

Show IAM/Terraform changes and plan commands; never create access keys.
