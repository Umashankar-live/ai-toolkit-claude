# DevOps scripts

Every script exists twice, a bash version for Linux, macOS and CI runners, and a PowerShell 7 version for Windows,
with the same checks and exit codes: `0` pass, `1` errors, `2` usage error. Validators skip any optional tool that is
not installed and print a warning instead; `--strict` / `-Strict` turns those warnings into errors (use it in CI).

| Purpose | bash | PowerShell 7 |
|---|---|---|
| Lint, render and audit Helm charts per `values-<env>.yaml` | `validate-helm.sh` | `Test-HelmCharts.ps1` |
| Values keys missing between environments | `compare-helm-values.sh` | `Compare-HelmValues.ps1` |
| GitHub Actions, buildspec and Azure Pipelines YAML | `validate-pipelines.sh` | `Test-PipelineYaml.ps1` |
| Terraform fmt, validate, tflint, checkov or trivy | `validate-terraform.sh` | `Test-Terraform.ps1` |
| Read-only EKS pod diagnostics (markdown report) | `eks-pod-diagnostics.sh` | `Get-PodDiagnostics.ps1` |
| Failed CI run diagnosis (markdown report) | `ci-run-diagnose.sh` | `Get-CiRunFailure.ps1` |
| Install the pre-commit hook | `install-hooks.sh` | `Install-Hooks.ps1` |
| Copy this Claude toolkit into a project repository | `install-claude-toolkit.sh` | `Install-ClaudeToolkit.ps1` |
| Check tools, settings, tokens and AWS sign-in for Claude | `check-claude-setup.sh` | `Test-ClaudeSetup.ps1` |

Shared helpers live in `lib/common.sh` and `lib/Common.psm1`. Logging, GitHub Actions annotations, changed-file
detection, YAML parsing through `helm`, the failure classifier and the summary table are all there. Add new failure
patterns to both files.

## Common commands

```bash
scripts/validate-helm.sh --changed-only                      # charts changed vs origin/main
scripts/validate-helm.sh --chart backend --set image.tag=abc
scripts/compare-helm-values.sh --chart backend --fail-on-drift
scripts/validate-pipelines.sh --changed-only
scripts/validate-terraform.sh --path infra/terraform --changed-only
scripts/eks-pod-diagnostics.sh -n backend-qa --app backend --cluster project-qa --region us-east-1 --out pod-report.md
scripts/ci-run-diagnose.sh --url https://github.com/<ORG>/<REPO>/actions/runs/<ID>
scripts/ci-run-diagnose.sh --provider codebuild --build-id '<project>:<uuid>' --region us-east-1
scripts/ci-run-diagnose.sh --provider codepipeline --pipeline-name <name>
scripts/ci-run-diagnose.sh --provider ado --org <org> --project <project> --build-id <id>
```

```powershell
pwsh scripts/Test-HelmCharts.ps1 -ChangedOnly
pwsh scripts/Compare-HelmValues.ps1 -Chart backend -FailOnDrift
pwsh scripts/Test-PipelineYaml.ps1 -ChangedOnly
pwsh scripts/Test-Terraform.ps1 -Path infra/terraform -ChangedOnly
pwsh scripts/Get-PodDiagnostics.ps1 -Namespace backend-qa -App backend -Out pod-report.md
pwsh scripts/Get-CiRunFailure.ps1 -Url https://github.com/<ORG>/<REPO>/actions/runs/<ID>
```

```bash
scripts/install-claude-toolkit.sh --target ~/src/my-project --dry-run   # preview, then run without --dry-run
scripts/check-claude-setup.sh --skip-aws
```

```powershell
pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project -DryRun
pwsh scripts/Test-ClaudeSetup.ps1
```

The installer never overwrites a file that differs unless you pass `--force` / `-Force`. It writes the toolkit
`CLAUDE.md` as `CLAUDE.devops.md` when the project already has its own, and adds `.claude/settings.local.json` to
`.gitignore`.

Run `--help` / `-Help` on any script for all options.

## Default paths

| Area | Path |
|---|---|
| Helm charts | `deploy/helm/<chart>/` with `values.yaml` and `values-<env>.yaml` |
| Terraform | `infra/terraform/` (`envs/<env>`, `modules/<name>`) |
| Pipelines | `.github/workflows/`, `**/buildspec*.yml`, `azure-pipelines*.yml`, `.pipelines/` |

## Tools

- Required: `git` and `helm` (helm is also used to parse YAML).
- Per script: `terraform`, `kubectl`, `aws`, `gh`; for Azure Pipelines diagnosis, `az` or the `ADO_PAT` variable.
- Optional, skipped when missing: `kubeconform`, `actionlint`, `tflint`, `checkov` or `trivy`, `argocd`.
- `jq`: needed only by the bash Azure Pipelines diagnosis.

Credentials always come from your own session (`aws sso login`, `gh auth login`, `az login`). The scripts never store
them.

## Git hook

```bash
scripts/install-hooks.sh          # or: pwsh scripts/Install-Hooks.ps1
```

This sets `core.hooksPath=.githooks`. The pre-commit hook blocks staged files with CRLF line endings, then runs the
changed-only validators for the areas you touched. Bypass it once with `git commit --no-verify`.

After adding a new `.sh` file, keep it executable in git:

```bash
git update-index --chmod=+x scripts/*.sh .githooks/pre-commit
```
