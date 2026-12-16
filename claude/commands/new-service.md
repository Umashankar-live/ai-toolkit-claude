---
description: "Onboard a new Java or React service to EKS end-to-end (ECR, Dockerfile, CI, Helm, Argo CD, alerts) - plan first."
argument-hint: "<service> <type> <jira>"
context: fork
agent: devops-feature-implementation
background: false
---

Arguments given by the user: `$ARGUMENTS`

Read them in this order (if one is missing, stop and say which one - do not guess):

1. `<service>` - kebab-case name
2. `<type>` - java or react
3. `<jira>` - ABC-123

Onboard a new service with the `onboard-new-service` skill.

- Service name: <service>
- Type: <type>
- Jira key: <jira>

Write the plan to `docs/plans/` and wait for my "go" before implementing.
