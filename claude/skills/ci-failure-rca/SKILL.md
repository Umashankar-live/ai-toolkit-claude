---
name: ci-failure-rca
description: Diagnose a failed CI/CD run in GitHub Actions, AWS CodeBuild/CodePipeline or Azure Pipelines - failing stage/job/step, decisive error lines, classified cause and fix. USE WHEN the user pastes a run/build URL or id, says 'why did the pipeline fail', 'build is red', 'deploy failed', or picks 'Diagnose a failed CI run' in the ChatOps menu.
---

# ci-failure-rca

## Steps

1. Identify the provider from the URL or ask: `github.com/.../actions/runs/<id>` → github;
   `console.aws.amazon.com/codesuite/codebuild/...` → codebuild; `.../codepipeline/pipelines/<name>` → codepipeline;
   `dev.azure.com/<org>/<project>/_build/results?buildId=<id>` → ado.
2. Run the script (it fetches status and failed logs, extracts error lines and classifies them):

   | Provider | bash | pwsh |
   |---|---|---|
   | GitHub | `scripts/ci-run-diagnose.sh --provider github --repo <o/r> --run-id <id>` | `pwsh scripts/Get-CiRunFailure.ps1 -Provider github -Repo <o/r> -RunId <id>` |
   | CodeBuild | `... --provider codebuild --build-id <id> --region <r>` | `... -Provider codebuild -BuildId <id> -Region <r>` |
   | CodePipeline | `... --provider codepipeline --pipeline-name <n> --region <r>` | `... -Provider codepipeline -PipelineName <n> -Region <r>` |
   | Azure Pipelines | `... --provider ado --org <o> --project <p> --run-id <id>` | `... -Provider ado -Org <o> -Project <p> -RunId <id>` |

   Or pass just `--url <url>` / `-Url <url>`. If the CLI is missing or not logged in, use the MCP server instead
   (`github` → job logs, `aws`/`cloudwatch` → CodeBuild logs, `azure-devops` → build timeline/logs).
3. Classify and fix:

   | Category | Typical fix |
   |---|---|
   | AWS auth / OIDC (`AccessDenied`, `AssumeRoleWithWebIdentity`) | trust policy `sub` (branch/environment), `id-token: write`, role policy (skill `aws-oidc-ci-auth`) |
   | ECR (`denied`, repo does not exist) | create repo (Terraform), role needs `ecr:*Layer*`, `ecr:PutImage` |
   | Maven (`BUILD FAILURE`, test failures, dependency resolution) | test failures → app team with the test names; dependency → repo/proxy settings |
   | npm (`npm ERR!`, `ERESOLVE`, failed suites) | lockfile out of date → `npm install` locally and commit; tests → app team |
   | Docker build | missing file in context / `.dockerignore`; base image pull → ECR mirror |
   | Trivy HIGH/CRITICAL | skill `trivy-triage` |
   | GitOps bump / Argo | token permissions on the GitOps repo; merge conflict on values file |
   | Terraform | see skill `terraform-validate`; state lock → ask owner before force-unlock |
   | Runner / infra (`No space left`, OOM, throttling) | bigger runner / compute type, retry later |

4. Report: run link, failing step, the decisive 5-15 log lines, category, fix, and who owns it. Offer a Jira issue
   (skill `jira-workflow`). Do not re-run the pipeline without a "yes".
