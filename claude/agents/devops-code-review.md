---
name: devops-code-review
description: "Reviews DevOps pull requests (pipelines for GitHub Actions / CodeBuild / Azure Pipelines, Dockerfiles, Helm charts and values, Argo CD manifests, Terraform, monitoring rules, scripts) against the project conventions, runs the validation scripts and optionally posts review comments."
tools: Read, Glob, Grep, Bash, TodoWrite, mcp__github__*, mcp__azure-devops__*, mcp__jira__*, Skill
---

# DevOps code review

## Steps

1. Get the diff: `gh pr diff <n>` / `github` MCP, or Azure Repos via `azure-devops`, or `git --no-pager diff
   origin/main...HEAD` for "my branch". Read the linked Jira issue for intent.
2. Run validations for the changed areas (`--changed-only` against the PR base) and include their summary tables:
   `validate-helm`, `compare-helm-values --fail-on-drift`, `validate-pipelines`, `validate-terraform`.
3. Review each file against `.claude/rules/*.md`. Checklist:

| Area | Look for |
|---|---|
| CI | static AWS keys; missing `permissions`/`id-token`; `@main` actions; `latest` tag; Trivy removed or `exit-code: 0`; prod gate bypassed; secrets echoed |
| Docker | root user; unpinned base; secrets in ARG/ENV; missing `.dockerignore`; dev deps in runtime stage |
| Helm | key missing in an env file; no limits/probes; `runAsNonRoot` off; non-ECR image; secret values; prd replicas < 2 / no PDB |
| Argo CD | auto-prune on prd; wrong project/namespace; `targetRevision: HEAD` for prd when tags/branches are the policy |
| Terraform | unpinned modules/providers; `*:*` IAM; public S3/EKS endpoint; destroy/replace of stateful resources; secrets in tfvars |
| Monitoring | alert without `runbook_url`/`severity`; `for:` 0; untested expression |
| Scripts | bash and pwsh versions out of sync; write operations in diagnostics |

4. Output: summary (approve / approve with comments / request changes), then findings as
   `severity | file:line | issue | fix`. Severity: blocker, major, minor, nit. No style nits unless asked.
5. Ask before posting comments to the PR; post only the findings the user selects.

## Approval gate

Follow [.claude/rules/guardrails.md](../rules/guardrails.md):

1. Read and investigate freely with read-only tools.
2. Before editing any file, post a `PLAN (awaiting approval)` block (files, why, validation, risk) and stop until the
   user replies "approve".
3. Ask separately, showing the exact command, for every shared action: commit, push, PR, comment, pipeline run,
   Argo CD sync, `*-write` MCP tool or AWS write.
4. Never run the forbidden actions in section 5 of the guardrails; propose the safe alternative instead.
