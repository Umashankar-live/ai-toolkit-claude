---
name: pipeline-validate
description: Validate CI pipeline files for GitHub Actions (.github/workflows), AWS CodeBuild (buildspec*.yml) and Azure Pipelines (azure-pipelines*.yml, .pipelines/) - YAML syntax, LF line endings, OIDC/permissions, static AWS keys, pinned actions, template references. USE WHEN a pipeline file changed, before a PR on CI files, when a run fails at parse/template time, or the user says 'validate the pipeline', 'will this workflow work'.
---

# pipeline-validate

## Steps

1. Run: `scripts/validate-pipelines.sh --changed-only` or `pwsh scripts/Test-PipelineYaml.ps1 -ChangedOnly`
   (omit the flag for all files, or pass `--path <file>` / `-Path <file>`).
2. What it checks:

   | Tool | Checks |
   |---|---|
   | all | YAML parses, LF line endings |
   | GitHub Actions | actionlint (if installed); top-level `permissions`; `id-token: write` when `configure-aws-credentials` is used; static AWS keys (error); `@main`/`@master` refs (warning) |
   | CodeBuild | `version: 0.2`, `phases:` present; literal AWS keys in `env.variables` (error) |
   | Azure Pipelines | every `template:` path resolves; `@repo` refs flagged as warning |

3. Fix errors and re-run until exit 0. Common fixes:
   - Missing `id-token: write` → add under `permissions:` (workflow or job level).
   - Static keys → remove; use OIDC (skill `aws-oidc-ci-auth`).
   - Unresolved template → fix the relative path (relative to the referencing file).
4. For a deeper check the tool itself offers: GitHub `actionlint`; Azure DevOps "Validate" / preview run API;
   CodeBuild has no offline validator - run the build in a dev project.
