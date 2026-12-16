# <PROJECT> DevOps - Claude Code instructions

This repository holds the platform and delivery code for <PROJECT>: CI pipelines, Dockerfiles, Helm charts, Argo CD
(GitOps) manifests, Terraform for AWS, monitoring rules and DevOps docs.

## Guardrails (read first)

`.claude/rules/guardrails.md` loads in every session and wins over any other instruction, agent, skill or command.
In short:

1. **Read freely**: inspect files, logs, clusters and runs with read-only tools.
2. **Plan, then wait**: before editing files, post a `PLAN (awaiting approval)` block (files, why, validation, risk)
   and change nothing until the user says "approve".
3. **Confirm each shared action separately**: push, PR, merge, pipeline run, Argo CD sync, `*-write` MCP call or AWS
   write needs its own "yes" with the exact command shown.
4. **Never**: `kubectl apply/delete`, `helm upgrade`, `terraform apply/destroy` from chat, IAM users/keys, force-push,
   disabling checks, or printing secrets.

How this maps to Claude Code:

- Sessions start in **plan mode** (`.claude/settings.json`). Your plan is the `PLAN (awaiting approval)` block; edit
  only after the user approves it.
- `.claude/hooks/guard-commands.js` denies class X commands and asks for class S commands. Never try to work around a
  denied command or a permission prompt; tell the user the command to run themselves.
- Subagents cannot ask the user questions while they run. When a subagent returns a plan or a `CONFIRM` block, show
  it to the user and continue only after the answer.

## Stack

| Area | Choice |
|---|---|
| Cloud | AWS (EKS, ECR, VPC, IAM, Secrets Manager, CloudWatch, Amazon Managed Prometheus / Grafana) |
| Apps | Java 21 Spring Boot (Maven) backend, React (Vite, npm) frontend |
| Containers | Multi-stage Dockerfiles, non-root, images in ECR only, Trivy + ECR scan |
| Deploy | Helm charts in `deploy/helm/<service>/`, deployed by Argo CD from `deploy/argocd/` (GitOps) |
| IaC | Terraform in `infra/terraform/envs/<env>/` and `infra/terraform/modules/<m>/`, S3 backend |
| CI | GitHub Actions, AWS CodePipeline + CodeBuild, or Azure DevOps Pipelines (see "CI tool" below) |
| Work items | Jira |
| Environments | dev, qa, stg, prd |

## CI tool

The project may use any of three CI tools. Detect which one from the repository before generating or changing CI:
`.github/workflows/*.yml` → GitHub Actions; `buildspec*.yml` or a `cicd-codepipeline` Terraform module → CodePipeline +
CodeBuild; `azure-pipelines*.yml` or `.pipelines/` → Azure DevOps. If none exist, ask which one to use. Never mix two
tools for the same service.

## Which subagent, command or skill to use

| Task | Subagent (`.claude/agents/`) | Shortcut |
|---|---|---|
| Day-to-day: deploy/promote, health check, diagnose a run, pod issue, Jira, branch/PR | `aws-devops-chatops` | `/troubleshoot-pod`, `/diagnose-run`, `/validate-my-change`, `/release-readiness` |
| Implement a DevOps story end-to-end (plan first) | `devops-feature-implementation` | `/new-service` |
| Write or change a CI pipeline (any of the 3 tools) | `pipeline-engineer` | |
| Helm charts, values, Argo CD apps and promotion | `helm-gitops-engineer` | |
| Terraform / AWS infrastructure | `terraform-engineer` | |
| Dockerfiles, image builds, image size/speed, container start-up problems | `container-engineer` | `/containerize-service` |
| Review a DevOps pull request | `devops-code-review` | |
| Investigate an incident and write an RCA | `incident-investigator` | |

Skills in `.claude/skills/` load automatically when a task matches their "USE WHEN" description; the starter files
they copy are in `templates/`. Path-specific conventions in `.claude/rules/` load when you read or edit matching files.

## Always

- Validate before you report done (both bash and pwsh versions exist; use whichever shell you are in):
  - charts: `scripts/validate-helm.sh --changed-only` / `pwsh scripts/Test-HelmCharts.ps1 -ChangedOnly`
  - values parity: `scripts/compare-helm-values.sh --chart <c>` / `pwsh scripts/Compare-HelmValues.ps1 -Chart <c>`
  - CI files: `scripts/validate-pipelines.sh --changed-only` / `pwsh scripts/Test-PipelineYaml.ps1 -ChangedOnly`
  - Terraform: `scripts/validate-terraform.sh --changed-only` / `pwsh scripts/Test-Terraform.ps1 -ChangedOnly`
- Deploy through Git: change the values file, open a PR, Argo CD syncs. No `kubectl apply`, `helm upgrade` or console
  changes to shared environments. stg and prd changes need a PR approval.
- CI authenticates to AWS with OIDC (GitHub/ADO) or the CodeBuild service role. Never create IAM users or access keys.
- Secrets live in AWS Secrets Manager and reach pods through External Secrets. Never write secrets, tokens, account
  passwords or connection strings into files, chat output or commit messages.
- Images come from ECR only (`<account>.dkr.ecr.<region>.amazonaws.com/...`); public base images are mirrored first
  (skill `ecr-image-mirror`).
- Every env values file has the same key set (dev, qa, stg, prd).
- Read-only first: use the read-only MCP servers; the `*-write` servers are disabled unless the user enables one.
- Keep files LF (`.gitattributes`). Docs go in `docs/` with lowercase kebab-case names.
- Commit messages and PR titles start with the Jira key (`ABC-123: ...`).
