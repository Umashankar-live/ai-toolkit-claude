---
name: eks-pod-troubleshoot
description: Read-only troubleshooting of pods on Amazon EKS - cluster access check, unhealthy pods, events, current and previous logs, Helm/Argo CD state and the likely cause (ImagePullBackOff, CrashLoopBackOff, OOMKilled, Pending, probe failures, IRSA errors). USE WHEN a pod is failing, an Argo CD app is Degraded, an environment is down, or the user says 'troubleshoot pod', 'why is qa backend down'.
---

# eks-pod-troubleshoot

## 1. Access

`aws sso login --profile <readonly-profile>` then
`aws eks update-kubeconfig --name <cluster> --region <region> --alias <project>-<env> --profile <readonly-profile>`.
Check with `kubectl --context <project>-<env> get ns`. If it fails: SSO expired → re-login; `Unauthorized` → the
role has no EKS access entry (ask the platform owner); timeout → private endpoint, connect VPN/bastion.

## 2. Collect

- bash: `scripts/eks-pod-diagnostics.sh --namespace <project>-<env> [--app <label-selector>] [--out docs/rca/tmp.md]`
- pwsh: `pwsh scripts/Get-PodDiagnostics.ps1 -Namespace <project>-<env> [-App <selector>] [-Out <file>]`
- Add `--cluster <name> --region <r>` / `-Cluster -Region` to set the kube context first.
- Or use the `eks` MCP (pods, events, logs, CloudWatch container insights) and `argocd` MCP (app health, resource tree).

## 3. Diagnose

| Symptom | Likely cause | Fix (propose, do not apply) |
|---|---|---|
| ImagePullBackOff | tag not in ECR; node role lacks ECR pull; cross-account repo policy | check `aws ecr describe-images`; fix tag in values (GitOps PR) |
| CrashLoopBackOff | app error at start; missing env/config | read `--previous` logs; fix ConfigMap/ExternalSecret; app bug → app team |
| OOMKilled | heap > limit | raise memory limit = request; `-XX:MaxRAMPercentage=75` |
| Pending | no capacity, taints/nodeSelector, PVC zone | node group / Karpenter limits; fix selectors; EBS CSI + zone |
| CreateContainerConfigError | missing Secret/ConfigMap | External Secrets status (`kubectl get externalsecret`), Secrets Manager name |
| Readiness/liveness failing | wrong path/port; slow Spring Boot start | `/actuator/health/*` on 8080; add startupProbe |
| `AccessDenied` / `WebIdentityErr` in logs | IRSA role ARN/trust wrong | SA annotation, trust `sub` = `system:serviceaccount:<ns>:<sa>` |
| 502/504 from ALB | targets unhealthy, health check path | target group health, ingress healthcheck annotation |

## 4. Report

Pod/state table, decisive events and log lines, cause, fix as a GitOps change or command for the user, owner.
Never delete pods, restart rollouts, scale or exec without an explicit "yes".
