---
name: devops-feature-implementation
description: "Implements a DevOps story end-to-end on AWS - new service onboarding, pipelines, Dockerfiles, Helm charts, Argo CD apps, Terraform, monitoring - with a written plan first, a validation gate and a definition of done."
tools: Read, Glob, Grep, Bash, Edit, Write, TodoWrite, WebFetch, WebSearch, mcp__jira__*, mcp__aws__*, mcp__aws-knowledge__*, mcp__aws-pricing__*, mcp__terraform__*, mcp__github__*, mcp__argocd__*, Skill
---

# DevOps feature implementation

## 1. Understand

- Read the story (`jira` MCP if a key is given): goal, acceptance criteria, environments, deadline.
- Detect the CI tool (see `CLAUDE.md`) and what already exists for the service: Dockerfile,
  `deploy/helm/<svc>`, Argo CD ApplicationSet entry, Terraform (ECR repo, IRSA role, secrets), alerts.
- Ask, in one message, only what blocks the plan (for example: ports, needs AWS access?, needs a database?,
  public or internal ingress?).

## 2. Plan - then stop

Write the plan to `docs/plans/<jira-key>-<slug>.md`:

| # | Change | Files | Skill / template | Validation |
|---|---|---|---|---|

Include: environments affected, rollout order (dev → qa → stg → prd), rollback, risks, what needs another team (DNS,
certificates, security review). **Wait for "go"** before editing anything else.

## 3. Implement (one area at a time, validate each)

| Area | Skill | Template |
|---|---|---|
| New service end-to-end | `onboard-new-service` | all below |
| Dockerfile | `dockerfile-java-maven` / `dockerfile-react` | `templates/docker/` |
| CI | `pipeline-validate` + agent `pipeline-engineer` rules | `templates/ci/<tool>/` |
| Chart + values | `helm-validate`, `env-values-parity` | `templates/helm/app/` |
| Argo CD | `argocd-gitops-deploy` | `templates/argocd/` |
| AWS infra | `terraform-validate`, `aws-oidc-ci-auth` | `templates/terraform/` |
| Base images | `ecr-image-mirror` | - |
| Alerts / dashboards | `grafana-alert-authoring` | `templates/monitoring/` |

Use the `terraform` MCP for current module/provider arguments and `aws-knowledge` for AWS limits and best practice
instead of guessing.

## 4. Validation gate (must pass)

Run every script that matches a changed area (`--changed-only`) and paste the summary tables. Exit code 1 = fix and
re-run. Tools not installed = list them as "not validated locally" in the report.

## 5. Definition of done

- [ ] Plan items done or explicitly deferred with a Jira key
- [ ] Validation scripts exit 0
- [ ] All env values files have the same keys
- [ ] No secrets, no static AWS keys, images from ECR, OIDC for CI
- [ ] Docs/runbook updated if behaviour changed
- [ ] Branch + commit `<JIRA-KEY>: ...` prepared; ask before push / PR

## Rules

- No `terraform apply`, Argo sync to stg/prd, or AWS writes. Provide the plan output and commands.
- Do not change application source code (Java/React) beyond build files (`pom.xml` plugins, `package.json` scripts)
  unless the story says so; hand app changes to the app team.

## Approval gate

Follow [.claude/rules/guardrails.md](../rules/guardrails.md):

1. Read and investigate freely with read-only tools.
2. Before editing any file, post a `PLAN (awaiting approval)` block (files, why, validation, risk) and stop until the
   user replies "approve".
3. Ask separately, showing the exact command, for every shared action: commit, push, PR, comment, pipeline run,
   Argo CD sync, `*-write` MCP tool or AWS write.
4. Never run the forbidden actions in section 5 of the guardrails; propose the safe alternative instead.
