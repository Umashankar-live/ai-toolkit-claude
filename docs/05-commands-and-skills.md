# 5. Slash commands and skills

## 5.1 Slash commands

A slash command is a saved request. Type `/`, choose it, add the arguments, press Enter. Each command runs inside the
right subagent and waits for the result.

| Command | Arguments | Runs in | Does |
|---|---|---|---|
| `/troubleshoot-pod` | `<env> <service> <symptom>` | aws-devops-chatops | Read-only EKS pod investigation: events, logs, probes, image, resources, likely cause |
| `/diagnose-run` | `<run URL or id>` | aws-devops-chatops | Finds the failing step of a CI run and classifies the cause, with a fix |
| `/validate-my-change` | `<base branch>` | aws-devops-chatops | Runs every validator that matches the files changed on your branch |
| `/release-readiness` | `<env> <release>` | aws-devops-chatops | Go / no-go report for stg or prd in `docs/releases/` |
| `/containerize-service` | `<servicePath>` | container-engineer | Inspects a Java or React service, plans, then writes Dockerfile, `.dockerignore` and runtime config, and test-builds |
| `/new-service` | `<service> <type> <jira>` | devops-feature-implementation | Plans the full onboarding: ECR, Dockerfile, CI, Helm, Argo CD, alerts |

Arguments are separated by spaces, in the order shown. Words after the last argument are passed along too.

### Exact examples

```text
/troubleshoot-pod qa order-service CrashLoopBackOff after the 1.5.0 deploy
/diagnose-run https://github.com/<ORG>/<PROJECT>/actions/runs/123456789
/diagnose-run order-service-build:5b2f6c1e-1111-2222-3333-444455556666
/validate-my-change origin/main
/release-readiness prd v1.4.0
/containerize-service backend/order-service
/containerize-service frontend/web-portal
/new-service payment-service java PROJ-142
```

The commands that change files (`/containerize-service`, `/new-service`, `/release-readiness`) stop at a plan first.
Reply `approve` to continue.

## 5.2 Skills

A skill is a playbook. You normally do **not** call it: Claude loads it when your request matches its "USE WHEN"
description. You can also call it directly, like a command, by typing `/` and its name, or ask for it by name.

```text
/eks-pod-troubleshoot qa payment-service
/helm-validate
Use the dockerfile-java-maven skill for backend/order-service (multi-module, Java 21).
Use the trivy-triage skill on the findings from the last failed scan.
```

### All 18 skills

| Skill | Use when | Example request |
|---|---|---|
| `argocd-gitops-deploy` | Deploy, promote dev → qa → stg → prd, check sync, roll back | `Promote order-service 1.4.2 to qa` |
| `aws-oidc-ci-auth` | CI needs keyless AWS access (GitHub OIDC, ADO OIDC, CodeBuild role) | `Set up GitHub OIDC so the backend workflow can push to ECR` |
| `ci-failure-rca` | A CI run failed | `Why did this run fail? <url>` |
| `container-build-troubleshoot` | Image build fails, is slow or large; container exits, OOM | `docker build for web-portal fails at npm ci` |
| `devops-rca-writer` | Write the root cause analysis document | `Write the RCA for yesterday's prd outage` |
| `dockerfile-java-maven` | Dockerfile for a Java 21 Spring Boot Maven service | `Dockerize backend/order-service` |
| `dockerfile-react` | Dockerfile + nginx for the React (Vite) frontend | `Dockerize frontend/web-portal` |
| `ecr-image-mirror` | Use a public image (Docker Hub, quay, ghcr) through ECR | `Mirror eclipse-temurin:21-jre into our ECR` |
| `eks-pod-troubleshoot` | Pods not Ready, CrashLoopBackOff, ImagePullBackOff, Pending | `Pods of payment-service in qa are Pending` |
| `env-values-parity` | Keys differ between values-dev/qa/stg/prd | `Check values parity for order-service` |
| `grafana-alert-authoring` | Prometheus alert rules and Grafana dashboards as code | `Add a 5xx rate alert for order-service` |
| `helm-validate` | A chart or values file changed | `Validate the Helm charts I changed` |
| `jira-workflow` | Create, update, transition Jira items; keys in branches / commits | `Move PROJ-142 to In Review and link my PR` |
| `onboard-new-service` | New service end-to-end | `Onboard notification-service (React) to dev` |
| `pipeline-validate` | A pipeline file changed | `Validate the workflow I changed` |
| `prod-release-readiness` | stg / prd go / no-go | `Are we ready to ship v1.4.0 to prd?` |
| `terraform-validate` | A `.tf` / `.tfvars` file changed, or a plan needs review | `Validate infra/terraform/envs/qa and review this plan` |
| `trivy-triage` | Trivy or ECR scan findings | `Triage the CRITICAL findings in the backend image` |

### How skills, templates and rules fit together

```text
"Dockerize backend/order-service"
   └─▶ skill dockerfile-java-maven     (the steps)
         ├─▶ templates/docker/java-maven/Dockerfile + .dockerignore   (the starter files)
         ├─▶ rule .claude/rules/docker.md   (loads when a Dockerfile is touched: non-root, ECR base images ...)
         └─▶ validation: docker build + run + health check
```

## 5.3 Chaining

You can call more than one skill in one line, and combine commands with normal text:

```text
/helm-validate /env-values-parity for order-service
```

## 5.4 Built-in commands worth knowing

| Command | Does |
|---|---|
| `/help` | Every built-in command |
| `/status` | Provider, model, settings in use |
| `/agents` | Manage subagents |
| `/mcp` | MCP servers: status, sign in, enable / disable |
| `/permissions` | Rules in effect |
| `/memory` | Edit CLAUDE.md and see loaded rules |
| `/compact` | Shrink a long conversation |
| `/clear` | Fresh conversation |
| `/cost` | Token usage of this session |
| `/doctor` | Checks the installation |

Next: [6. MCP servers](06-mcp-servers.md)
