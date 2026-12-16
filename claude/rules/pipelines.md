---
paths:
  - ".github/workflows/**"
  - "**/buildspec*.yml"
  - "**/azure-pipelines*.yml"
  - ".pipelines/**"
  - "infra/terraform/modules/cicd-codepipeline/**"
---

# CI pipeline conventions (all three tools)

## Shape (same for every tool)

PR: build → unit tests → lint → Docker build (no push) → Trivy scan → validation scripts for changed infra files.
Main: the same, then push to ECR (tag = short git SHA, never `latest`) → GitOps bump of `image.tag` in
`deploy/helm/<service>/values-dev.yaml`. Promotion to qa/stg/prd is a PR that copies the tag (never a rebuild).

## AWS authentication

| Tool | How |
|---|---|
| GitHub Actions | `permissions: id-token: write, contents: read` + `aws-actions/configure-aws-credentials@v4` with `role-to-assume`. Trust policy restricted to `repo:<org>/<repo>:ref:refs/heads/main` and `environment:<env>` |
| CodeBuild | Project service role (least privilege). No credentials in buildspec |
| Azure Pipelines | AWS Toolkit service connection using OIDC / assume-role. No access keys in variable groups |

Static `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` are forbidden everywhere; the validator fails on them.

## Rules

- Declare top-level `permissions:` in every GitHub workflow; pin actions to a version tag or SHA, never `@main`.
- Java: `mvn -B verify` (Surefire/Failsafe reports published), cache `~/.m2`. React: `npm ci`, `npm run lint`,
  `npm test -- --ci`, `npm run build`, cache npm.
- Trivy fails the build on HIGH/CRITICAL with `--ignore-unfixed`; exceptions go in `.trivyignore` with an expiry
  comment and a Jira key (skill `trivy-triage`).
- Production deploy gates: GitHub `environment: prd` with required reviewers / CodePipeline manual approval / ADO
  environment approval. The gate protects the GitOps PR merge, not a `kubectl` step.
- Starters: `templates/ci/github-actions/`, `templates/ci/aws-codebuild/` + `templates/ci/aws-codepipeline/`,
  `templates/ci/azure-pipelines/`.
- Validate with `scripts/validate-pipelines.sh` / `scripts/Test-PipelineYaml.ps1` before reporting done.
