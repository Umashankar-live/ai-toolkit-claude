---
description: "Run every validation script that matches the files changed on this branch and summarise the results."
argument-hint: "<base>"
context: fork
agent: aws-devops-chatops
background: false
---

Arguments given by the user: `$ARGUMENTS`

Read them in this order (if one is missing, stop and say which one - do not guess):

1. `<base>` - origin/main

Validate my change (menu option 5).

1. List the files changed against `<base>` (committed, staged, unstaged, untracked).
2. Run, with `--changed-only` (bash) or `-ChangedOnly` (pwsh), only the scripts for the changed areas:
   `validate-helm` + `compare-helm-values --fail-on-drift` (deploy/helm), `validate-pipelines` (CI files),
   `validate-terraform` (*.tf), and check Dockerfiles against `.claude/rules/docker.md`.
3. Show one summary table (area | script | result | errors | warnings), then each error with the fix.
4. List tools that were skipped because they are not installed.
