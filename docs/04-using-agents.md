# 4. Using the agents (subagents)

A **subagent** is a specialist with its own instructions, its own tools and its own context window. It does the work
and hands a summary back to the main conversation. This toolkit has 8.

## 4.1 Four ways to call an agent

| Way | How | Example |
|---|---|---|
| **Let Claude choose** | Just describe the task. Claude matches it to an agent's description | `The order-service pods in qa keep restarting, find out why` |
| **Name it** (most reliable) | "Use the `<name>` subagent ..." | `Use the container-engineer subagent to write a Dockerfile for frontend/web-portal` |
| **@-mention** | Type `@`, choose the agent from the list, or type `@agent-<name>` | `@agent-terraform-engineer add an ECR repository for order-service` |
| **Whole session as one agent** | Start Claude with `--agent` | `claude --agent incident-investigator` |

Slash commands also run inside an agent; see [05-commands-and-skills.md](05-commands-and-skills.md).

## 4.2 How an agent task flows

```text
You ask ──▶ Claude picks / you name the agent ──▶ agent reads files, runs read-only tools
                                                      │
                                                      ▼
                                         PLAN (awaiting approval)  ◀── shown to you
You: "approve" ──▶ agent edits only the planned files ──▶ runs validation ──▶ diff summary
                                                      │
                                                      ▼
                                       CONFIRM shared change (push / PR)  ◀── you say "yes" or not
```

Subagents cannot ask you questions while they run. When one returns a plan or a `CONFIRM` block, the main Claude shows
it to you and waits. Reply in the main conversation: `approve`, `yes`, or what to change.

Because the session starts in **plan mode**, after you approve, Claude will ask to leave plan mode (or press
`Shift+Tab` to switch to `default`). That is expected.

## 4.3 The 8 agents

### aws-devops-chatops - day-to-day DevOps

| | |
|---|---|
| Use for | What is deployed where, promote a version, environment health, diagnose a failed CI run, pod problems, Jira tickets, branches and PRs |
| Tools | Files, Bash, MCP: aws, eks, cloudwatch, argocd, github, azure-devops, jira, grafana |
| Edits files? | Yes, after approval (values files, small fixes) |

```text
Use the aws-devops-chatops subagent: which image tag of order-service is running in dev, qa, stg and prd?
Use the aws-devops-chatops subagent to promote order-service 1.4.2 from qa to stg (open the PR, don't merge).
Use the aws-devops-chatops subagent: is qa healthy? Check Argo CD apps, pods not Ready and recent alarms.
Use the aws-devops-chatops subagent to create a Jira task in PROJ for rotating the Grafana token.
```

### devops-feature-implementation - a whole DevOps story

| | |
|---|---|
| Use for | A Jira story end-to-end: new service onboarding, new environment, monitoring for a service |
| Tools | Files, Bash, MCP: jira, aws, aws-knowledge, aws-pricing, terraform, github, argocd |
| Edits files? | Yes, after the plan is approved. Always writes a plan with a definition of done first |

```text
Use the devops-feature-implementation subagent for PROJ-150. Read the story in Jira and propose a plan.
Use the devops-feature-implementation subagent to onboard payment-service (Java 21, Maven) to dev and qa.
```

### pipeline-engineer - CI pipelines

| | |
|---|---|
| Use for | Write or fix pipelines in GitHub Actions, CodePipeline + CodeBuild or Azure DevOps; OIDC to AWS; ECR push; Trivy; GitOps tag bump |
| Tools | Files, Bash, web, MCP: github, azure-devops, aws, cloudwatch, aws-knowledge |
| Edits files? | Yes, after approval; validates with `scripts/validate-pipelines.sh` |

```text
Use the pipeline-engineer subagent to create a GitHub Actions pipeline for backend/order-service: Maven test, build image, Trivy, push to ECR with OIDC.
Use the pipeline-engineer subagent: the React build in buildspec-react.yml takes 12 minutes, add npm caching.
Use the pipeline-engineer subagent to add a manual approval stage before prd in azure-pipelines.yml.
```

### container-engineer - Dockerfiles and images

| | |
|---|---|
| Use for | Dockerfiles for Java (Spring Boot / Maven) and React (Vite / CRA), `.dockerignore`, nginx config, image size and speed, containers that crash or are OOM-killed, multi-arch (arm64 for Graviton) |
| Tools | Files, Bash, web, MCP: aws, aws-knowledge, eks, cloudwatch, github |
| Edits files? | Yes, after approval; builds and runs the image locally to test |

```text
Use the container-engineer subagent to containerize backend/order-service (Java 21, multi-module Maven).
Use the container-engineer subagent to containerize frontend/web-portal (Vite) with runtime config per environment.
Use the container-engineer subagent: our backend image is 900 MB, make it smaller and explain each change.
Use the container-engineer subagent: order-service is OOMKilled in qa with a 1Gi limit, check the JVM settings.
```

### helm-gitops-engineer - Helm charts and Argo CD

| | |
|---|---|
| Use for | Charts, values per environment (dev, qa, stg, prd), probes, resources, ALB ingress, IRSA, External Secrets, HPA / PDB, Argo CD Applications and ApplicationSets |
| Tools | Files, Bash, MCP: argocd, eks, aws-knowledge |
| Edits files? | Yes, after approval; renders every environment with `scripts/validate-helm.sh` |

```text
Use the helm-gitops-engineer subagent to raise order-service memory to 1.5Gi in qa only.
Use the helm-gitops-engineer subagent to add an HPA (2-6 replicas, 70% CPU) to order-service in stg and prd.
Use the helm-gitops-engineer subagent: add a secret DB_PASSWORD from Secrets Manager via External Secrets.
```

### terraform-engineer - AWS infrastructure

| | |
|---|---|
| Use for | VPC, EKS, ECR, IAM (OIDC for CI, IRSA for pods), Secrets Manager, CodePipeline, observability; cost estimates |
| Tools | Files, Bash, web, MCP: terraform, aws, aws-knowledge, aws-pricing |
| Edits files? | Yes, after approval. **Never** runs `terraform apply`; you get a plan to review, the pipeline applies |

```text
Use the terraform-engineer subagent to add an ECR repository for payment-service with scan on push and a lifecycle rule.
Use the terraform-engineer subagent to create the IRSA role for order-service to read secret prd/order-service/*.
Use the terraform-engineer subagent: estimate the monthly cost of the qa EKS node group.
```

### devops-code-review - review a DevOps PR

| | |
|---|---|
| Use for | Reviewing a pull request with pipelines, Dockerfiles, Helm, Argo CD, Terraform, monitoring or scripts |
| Tools | Files, Bash, MCP: github, azure-devops, jira. **No Edit / Write**: it cannot change files |
| Edits files? | No. Runs the validators and reports findings; posts comments only after your "yes" |

```text
Use the devops-code-review subagent to review PR #57.
Use the devops-code-review subagent to review my branch against origin/main before I open the PR.
```

### incident-investigator - incidents and RCAs

| | |
|---|---|
| Use for | Something is broken: failed deploy, 5xx, latency, crash loops. Finds the cause with evidence; writes an RCA on request |
| Tools | Files, Bash, MCP: aws, eks, cloudwatch, prometheus-amp, grafana, argocd, github, azure-devops, jira |
| Edits files? | Only the RCA document in `docs/rca/`, after approval. Investigation is read-only |

```text
Use the incident-investigator subagent: prd checkout returns 5xx since 14:10 UTC. Find the cause.
Use the incident-investigator subagent: the qa deploy of order-service 1.5.0 failed, what happened?
Use the incident-investigator subagent to write the RCA for this incident in docs/rca/.
```

Tip: for a long incident, start the whole session as the investigator: `claude --agent incident-investigator`.

## 4.4 Which agent? Quick picker

| I want to ... | Agent |
|---|---|
| Ask a quick question about environments, runs, pods, Jira | aws-devops-chatops |
| Deliver a whole story | devops-feature-implementation |
| Change CI | pipeline-engineer |
| Change a Dockerfile or fix an image | container-engineer |
| Change Helm values or Argo CD | helm-gitops-engineer |
| Change AWS infrastructure | terraform-engineer |
| Get a PR reviewed | devops-code-review |
| Investigate a problem | incident-investigator |

## 4.5 Managing agents

- `/agents` lists all agents (project, user, built-in), shows their tools and lets you edit or create one.
- Agent files are plain Markdown in `.claude/agents/`. Change them through a pull request; see
  [10-maintaining-the-toolkit.md](10-maintaining-the-toolkit.md).
- An agent listing an MCP server that is not connected still works with its other tools. If **no** tool resolves, it
  fails to start; connect a server in `/mcp`.

Next: [5. Commands and skills](05-commands-and-skills.md)
