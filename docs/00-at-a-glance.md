# 0. At a glance - one-page cheat sheet

Claude Code DevOps toolkit for AWS · React · Java, signed in directly to Anthropic. Plan first, approve, then change.

## Start

```powershell
cd C:\src\my-project
aws sso login --profile devops-readonly   # for AWS tools
claude                                    # sign in with your Anthropic account; or use the VS Code panel
```

| Key / command | Does |
|---|---|
| `/` | Commands and skills |
| `@agent-<name>` | Call a subagent |
| `Shift+Tab` | Switch mode (plan → default → accept edits) |
| `Esc` / `Esc Esc` | Stop / rewind |
| `/status` `/agents` `/mcp` `/memory` `/permissions` | What is loaded |
| `/clear` `/compact` | New conversation / shrink |

## 8 subagents

| Agent | For | Example |
|---|---|---|
| `aws-devops-chatops` | Daily ops: versions, promote, health, runs, pods, Jira, PRs | `Use the aws-devops-chatops subagent: what is deployed in qa?` |
| `devops-feature-implementation` | A whole DevOps story, plan first | `Use the devops-feature-implementation subagent for PROJ-150` |
| `pipeline-engineer` | CI: GitHub Actions, CodePipeline/CodeBuild, Azure DevOps | `... add Trivy to the backend workflow` |
| `container-engineer` | Dockerfiles for Java / React, image size, container crashes | `... containerize frontend/web-portal` |
| `helm-gitops-engineer` | Helm values, probes, HPA, Argo CD | `... raise order-service memory in qa` |
| `terraform-engineer` | AWS infra with Terraform (plan only) | `... add an ECR repo for payment-service` |
| `devops-code-review` | Review a DevOps PR (cannot edit) | `... review PR #57` |
| `incident-investigator` | Read-only investigation, RCA | `... prd 5xx since 14:10 UTC` |

## 6 slash commands

| Command | Example |
|---|---|
| `/troubleshoot-pod <env> <service> <symptom>` | `/troubleshoot-pod qa order-service CrashLoopBackOff` |
| `/diagnose-run <run>` | `/diagnose-run https://github.com/<ORG>/<PROJECT>/actions/runs/123` |
| `/validate-my-change <base>` | `/validate-my-change origin/main` |
| `/release-readiness <env> <release>` | `/release-readiness prd v1.4.0` |
| `/containerize-service <path>` | `/containerize-service backend/order-service` |
| `/new-service <service> <type> <jira>` | `/new-service payment-service java PROJ-142` |

## 18 skills (load automatically, or `/name`)

| Area | Skills |
|---|---|
| Containers | `dockerfile-java-maven`, `dockerfile-react`, `container-build-troubleshoot`, `ecr-image-mirror`, `trivy-triage` |
| CI | `pipeline-validate`, `ci-failure-rca`, `aws-oidc-ci-auth` |
| Deploy | `helm-validate`, `env-values-parity`, `argocd-gitops-deploy`, `onboard-new-service`, `prod-release-readiness` |
| Infra | `terraform-validate` |
| Operate | `eks-pod-troubleshoot`, `grafana-alert-authoring`, `devops-rca-writer` |
| Work items | `jira-workflow` |

## 16 MCP servers

| Read (on) | Write (off) | Needs |
|---|---|---|
| `aws` | `aws-write` | `uvx`, SSO profile |
| `eks` | `eks-write` | `uvx`, SSO profile, EKS access entry |
| `argocd` | `argocd-write` | `npx`, `ARGOCD_API_TOKEN` |
| `github` | `github-write` | `GITHUB_PAT` |
| `cloudwatch`, `aws-pricing`, `prometheus-amp` | | `uvx`, SSO profile (`AMP_WORKSPACE_URL`) |
| `grafana` | | Docker, `GRAFANA_SERVICE_ACCOUNT_TOKEN` |
| `terraform`, `aws-knowledge` | | Docker / nothing |
| `azure-devops`, `jira` | | Browser sign-in in `/mcp` |

## 8 rules

| Rule | Loads for |
|---|---|
| `guardrails` | Always |
| `docker` | `**/Dockerfile*`, `**/.dockerignore`, `**/nginx.conf` |
| `pipelines` | `.github/workflows/**`, `**/buildspec*.yml`, `**/azure-pipelines*.yml`, `.pipelines/**` |
| `helm-gitops` | `deploy/helm/**`, `deploy/argocd/**` |
| `terraform` | `infra/terraform/**`, `**/*.tf`, `**/*.tfvars` |
| `monitoring` | `monitoring/**` |
| `scripts` | `scripts/**`, `.githooks/**` |
| `devops-docs` | `docs/**` |

## Guardrails

| Class | Example | Behaviour |
|---|---|---|
| R read | `kubectl get`, `helm template` | Runs |
| L local edit | write a Dockerfile | `PLAN (awaiting approval)` → you say `approve` |
| S shared | push, PR, sync, pipeline run, AWS write | `CONFIRM shared change` + permission prompt, per action |
| X forbidden | `terraform apply`, `git push --force`, `docker push`, IAM keys, secrets | Blocked |

Layers: plan mode · allow/ask/deny rules · guard hook · secret files hidden · write servers off · read-only AWS role ·
PR review.

## Scripts

| Task | PowerShell | bash |
|---|---|---|
| Install toolkit into a repo | `Install-ClaudeToolkit.ps1 -Target <repo>` | `install-claude-toolkit.sh --target <repo>` |
| Check my setup | `Test-ClaudeSetup.ps1` | `check-claude-setup.sh` |
| Helm / values parity | `Test-HelmCharts.ps1`, `Compare-HelmValues.ps1` | `validate-helm.sh`, `compare-helm-values.sh` |
| Pipelines / Terraform | `Test-PipelineYaml.ps1`, `Test-Terraform.ps1` | `validate-pipelines.sh`, `validate-terraform.sh` |
| Pod / CI diagnosis | `Get-PodDiagnostics.ps1`, `Get-CiRunFailure.ps1` | `eks-pod-diagnostics.sh`, `ci-run-diagnose.sh` |

Full guide: [README](../README.md) · Beginners start at [01-claude-code-basics.md](01-claude-code-basics.md).
