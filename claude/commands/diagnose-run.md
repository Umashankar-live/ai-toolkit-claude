---
description: "Diagnose a failed CI/CD run (GitHub Actions, CodeBuild, CodePipeline or Azure Pipelines) from its URL or id."
argument-hint: "<run>"
context: fork
agent: aws-devops-chatops
background: false
---

Arguments given by the user: `$ARGUMENTS`

Read them in this order (if one is missing, stop and say which one - do not guess):

1. `<run>` - Run URL, or provider + id

Diagnose this failed run with the `ci-failure-rca` skill: <run>

Report: run link, failing stage/job/step, the decisive log lines, category, fix and owner. Offer a Jira issue. Do not
re-run anything.
