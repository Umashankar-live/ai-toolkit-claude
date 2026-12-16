---
description: "Go/no-go readiness check for a stg or prd release, written to docs/releases/."
argument-hint: "<env> <release>"
context: fork
agent: aws-devops-chatops
background: false
---

Arguments given by the user: `$ARGUMENTS`

Read them in this order (if one is missing, stop and say which one - do not guess):

1. `<env>` - stg or prd
2. `<release>` - release name, Jira fixVersion or list of services

Run the `prod-release-readiness` skill for:

- Target environment: <env>
- Release: <release>

Produce the verdict (GO / GO with conditions / NO-GO), the evidence table, blockers with owners and the ordered list of
promotion PRs. Do not merge or sync anything.
