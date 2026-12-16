# 6. MCP servers

An **MCP server** is a connector that gives Claude tools for an outside system: AWS, Kubernetes, Argo CD, GitHub,
Jira and so on. The 16 servers are defined in [.mcp.json](../.mcp.json). Their settings come from **environment
variables**, so the file holds no personal values or secrets.

## 6.1 The 16 servers

| Server | Gives Claude | Runs with | Needs | Access |
|---|---|---|---|---|
| `aws` | Any AWS API (describe, list, get) through the AWS MCP proxy | `uvx` | `DEVOPS_AWS_PROFILE`, `DEVOPS_AWS_REGION`, `aws sso login` | Read-only (`--read-only` + read-only role) |
| `aws-write` | Same, with write calls | `uvx` | `DEVOPS_AWS_WRITE_PROFILE` | **Write - disabled** |
| `aws-knowledge` | AWS documentation, best practices, regional availability | HTTP | nothing | Public, read |
| `aws-pricing` | AWS prices and cost estimates | `uvx` | `DEVOPS_AWS_PROFILE` | Read |
| `eks` | EKS clusters, pods, events, logs, manifests | `uvx` | `DEVOPS_AWS_PROFILE`, `DEVOPS_AWS_REGION` | Read-only |
| `eks-write` | Same, plus apply / delete | `uvx` | `DEVOPS_AWS_WRITE_PROFILE` | **Write - disabled** |
| `cloudwatch` | Logs Insights, metrics, alarms | `uvx` | `DEVOPS_AWS_PROFILE` | Read |
| `prometheus-amp` | PromQL against Amazon Managed Prometheus | `uvx` | `AMP_WORKSPACE_URL`, `DEVOPS_AWS_PROFILE` | Read |
| `grafana` | Dashboards, alerts, data source queries | Docker | `GRAFANA_URL`, `GRAFANA_SERVICE_ACCOUNT_TOKEN` | Read (Viewer token) |
| `argocd` | Applications, sync and health status, history | `npx` | `ARGOCD_BASE_URL`, `ARGOCD_API_TOKEN` | Read-only (`MCP_READ_ONLY`) |
| `argocd-write` | Same, plus sync / rollback | `npx` | same | **Write - disabled** |
| `terraform` | Terraform Registry: providers, modules, docs | Docker | nothing | Public, read |
| `github` | Repos, PRs, Actions runs and logs, issues | HTTP | `GITHUB_PAT` | Read-only header + read-only token |
| `github-write` | Same, plus create PR, comment, re-run | HTTP | `GITHUB_PAT` with write scopes | **Write - disabled** |
| `azure-devops` | Azure DevOps pipelines, repos, work items | HTTP | `ADO_ORG`, browser sign-in | Read-only header |
| `jira` | Jira issues: read, create, update, transition | HTTP | browser sign-in (Atlassian) | Your Jira rights; every call asks |

You only need the servers your project uses. A server you never set up simply shows as failed in `/mcp`; nothing else
breaks.

## 6.2 Where the values come from

| Variable | Set it in | Used by | Default |
|---|---|---|---|
| `DEVOPS_AWS_PROFILE` | `settings.local.json` `env` (or `setx`) | aws, aws-pricing, eks, cloudwatch, prometheus-amp | `devops-readonly` |
| `DEVOPS_AWS_WRITE_PROFILE` | same | aws-write, eks-write | `devops-write` |
| `DEVOPS_AWS_REGION` | same | all AWS servers | `us-east-1` |
| `AMP_WORKSPACE_URL` | same | prometheus-amp | placeholder |
| `GRAFANA_URL` | same | grafana | placeholder |
| `ARGOCD_BASE_URL` | same | argocd, argocd-write | placeholder |
| `ADO_ORG` | same | azure-devops | `<ORG>` |
| `GITHUB_PAT` | **user environment variable** (`setx`) | github, github-write | empty |
| `GRAFANA_SERVICE_ACCOUNT_TOKEN` | **user environment variable** | grafana | empty |
| `ARGOCD_API_TOKEN` | **user environment variable** | argocd, argocd-write | empty |

Secrets are only ever environment variables, never files. If a non-secret value does not seem to reach a server (it
shows the default in the error), set it with `setx` too and restart the terminal.

## 6.3 Setting up each group

### AWS servers (aws, aws-pricing, eks, cloudwatch, prometheus-amp)

1. Install `uv` (gives `uvx`) - [02](02-install-and-connect-claude-code.md#21-prerequisites).
2. Create the read-only SSO profile and sign in: `aws sso login --profile devops-readonly`.
3. For `eks`, the read-only role must also be mapped in the cluster (EKS access entry with a view policy, e.g.
   `AmazonEKSViewPolicy`). Ask the cluster admin.
4. For `prometheus-amp`, put the workspace URL (AMP console → workspace → *Endpoint - query URL*, without
   `/api/v1/query`) in `AMP_WORKSPACE_URL`. The role needs `aps:QueryMetrics`.

The first start downloads the packages, which can take a minute.

### grafana

1. Start Docker Desktop.
2. In Grafana: *Administration → Service accounts → Add*, role **Viewer**, then *Add token*.
3. `setx GRAFANA_SERVICE_ACCOUNT_TOKEN "<token>"` and set `GRAFANA_URL`.

### argocd

1. Ask the Argo CD admin for a read-only local account with an API token (`argocd account generate-token --account <name>`).
2. `setx ARGOCD_API_TOKEN "<token>"` and set `ARGOCD_BASE_URL` (for example `https://argocd.example.internal`).

### github

1. GitHub → *Settings → Developer settings → Fine-grained tokens*. Repository access: your project repos. Permissions:
   **read-only** for Contents, Pull requests, Actions, Issues, Metadata.
2. `setx GITHUB_PAT "<token>"`.

### azure-devops and jira

No token. Start Claude, run `/mcp`, choose the server, choose **Authenticate**, sign in in the browser. Set `ADO_ORG`
first for Azure DevOps.

### terraform and aws-knowledge

Nothing to configure (terraform needs Docker running).

## 6.4 First start: approving servers

The first time you run `claude` in the repository, it lists the project's MCP servers and asks you to approve them.
Approve the ones you set up. Check the result:

```text
/mcp
```

```powershell
claude mcp list                      # from a normal terminal
claude mcp reset-project-choices     # forget your answers and ask again next time
```

## 6.5 Using MCP servers in chat

Ask in plain language; Claude picks the server. Naming the server makes it certain:

```text
Using the eks server, list pods that are not Ready in namespace qa of cluster project-qa.
Using cloudwatch, show ERROR log lines for order-service in the last 30 minutes.
Using prometheus-amp, what is the p95 latency of order-service in prd over the last hour?
Using grafana, which alerts are firing right now?
Using argocd, which applications are OutOfSync or Degraded?
Using github, show the failed jobs of the latest run of the backend workflow.
Using jira, list my open issues in PROJ.
Using aws-pricing, estimate the monthly cost of 3 m7g.large nodes in us-east-1.
Using aws-knowledge, what is the recommended way to give a pod access to Secrets Manager on EKS?
Using terraform, what is the latest version of terraform-aws-modules/eks/aws and its required inputs?
```

The first call to a server's tool may show a permission prompt. Read-only servers in the `allow` list
(`aws-knowledge`, `aws-pricing`, `terraform`) do not ask. `jira` and `grafana` always ask.

## 6.6 Write servers (disabled on purpose)

`aws-write`, `eks-write`, `argocd-write` and `github-write` are switched off in `.claude/settings.json`
(`disabledMcpjsonServers`). Most work never needs them: changes go through Git and pull requests.

If you have an approved reason (for example opening a PR from chat):

1. `/mcp` → choose the server → **Enable** (for this session).
2. Claude must show a `CONFIRM shared change` block; every tool call also shows a permission prompt (`ask` rule).
3. When done: `/mcp` → **Disable**.

The real safety is the AWS role: the write profile should be a narrow role, and many people should not have one at all.

## 6.7 macOS and Linux

`.mcp.json` is written for Windows. On macOS / Linux, in your local copy:

1. Remove the `.exe` suffix from the five `awslabs.*-mcp-server.exe` entries (aws-pricing, eks, eks-write, cloudwatch,
   prometheus-amp).
2. For `argocd` and `argocd-write`, change `"command": "cmd", "args": ["/c", "npx", ...]` to
   `"command": "npx", "args": ["-y", "argocd-mcp@latest", "stdio"]`.

Do not commit that change if teammates use Windows. Instead keep a second file, for example `.mcp.unix.json`, and start
with `claude --mcp-config .mcp.unix.json`.

## 6.8 Adding a server

Add an entry to `.mcp.json` through a pull request, add a read-only/write decision to `.claude/settings.json`, add it
to the agents that need it (`mcp__<server>__*` in their `tools`), and document it here. See
[10-maintaining-the-toolkit.md](10-maintaining-the-toolkit.md#add-an-mcp-server).

Next: [7. Guardrails and approvals](07-guardrails-and-approvals.md)
