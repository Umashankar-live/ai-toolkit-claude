---
description: "Read-only troubleshooting of a failing service or pod on EKS."
argument-hint: "<env> <service> <symptom>"
context: fork
agent: aws-devops-chatops
background: false
---

Arguments given by the user: `$ARGUMENTS`

Read them in this order (if one is missing, stop and say which one - do not guess):

1. `<env>` - dev, qa, stg or prd
2. `<service>` - service name or pod name part
3. `<symptom>` - what you see, e.g. CrashLoopBackOff, 502

Troubleshoot with the `eks-pod-troubleshoot` skill.

- Environment: <env>
- Service / pod: <service>
- Symptom: <symptom>

Check cluster access first, collect diagnostics, give the likely cause with evidence and the fix as a GitOps change or a
command for me to run. Change nothing.
