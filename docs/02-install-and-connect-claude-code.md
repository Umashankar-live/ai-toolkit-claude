# 2. Install Claude Code and sign in with Anthropic (Windows)

Time: about 30 minutes the first time. Use your organization's Anthropic account, and confirm it includes Claude Code
access. AWS sign-in is separate and is only used by this toolkit's AWS MCP tools.

## 2.1 Prerequisites

Install these first. Restart the terminal after each install so `PATH` is updated.

| Tool | Why | Install (PowerShell) | Check |
|---|---|---|---|
| Git for Windows | Git, and **Git Bash**, which Claude Code uses for its Bash tool and the guard hook | `winget install Git.Git` | `git --version` |
| PowerShell 7 | Runs the `.ps1` scripts | `winget install Microsoft.PowerShell` | `pwsh --version` |
| Node.js LTS | Guard hook, Argo CD MCP server (`npx`) | `winget install OpenJS.NodeJS.LTS` | `node --version` |
| uv (`uvx`) | Runs the AWS MCP servers | `winget install astral-sh.uv` | `uvx --version` |
| AWS CLI v2 | SSO sign-in for the AWS MCP servers | `winget install Amazon.AWSCLI` | `aws --version` |
| Docker Desktop | Grafana and Terraform MCP servers, building images | `winget install Docker.DockerDesktop` | `docker version` |
| GitHub CLI (optional) | PRs and workflow runs | `winget install GitHub.cli` | `gh --version` |
| kubectl, helm (optional) | EKS troubleshooting and chart validation scripts | `winget install Kubernetes.kubectl Helm.Helm` | `kubectl version --client` |

If `winget` is blocked on your laptop, use the company software portal or the vendor installers.

## 2.2 Install Claude Code

Pick **one**:

```powershell
# A. Native installer (recommended)
irm https://claude.ai/install.ps1 | iex

# B. WinGet
winget install Anthropic.ClaudeCode
```

Check it:

```powershell
claude --version
claude doctor        # checks the installation
```

### VS Code extension (optional, recommended)

1. In VS Code, open Extensions (`Ctrl+Shift+X`), search **Claude Code** (publisher Anthropic) and install it.
2. Open your user settings JSON (`Ctrl+Shift+P` → *Preferences: Open User Settings (JSON)*) and add:

   ```jsonc
   "claudeCode.initialPermissionMode": "plan"
   ```

   The extension does not read the starting mode from the project settings, so this keeps plan mode as the default.
   Do not set `claudeCode.disableLoginPrompt` to `true`; Claude Code needs to let you sign in.
3. Open the Claude panel from the Spark icon in the editor toolbar or the activity bar and sign in when prompted.

The terminal (`claude`) and the extension read the same project files. You can use either.

## 2.3 Sign in to your Anthropic account

Your organization must provide an Anthropic account with **Claude Code access**. A Claude.ai chat account without
Claude Code access is not enough.

Start Claude Code in a terminal:

```powershell
claude
```

Follow the browser sign-in prompt and use your organization's account. If you have previously configured Bedrock,
remove `CLAUDE_CODE_USE_BEDROCK=1` and Bedrock model settings from Claude Code's environment and personal settings,
then restart Claude Code. Do not remove AWS settings used for the separate AWS MCP profile.

## 2.4 Sign in to AWS for the AWS tools

Create an SSO profile for the read-only AWS permission set provided by your administrator:

```powershell
aws configure sso --profile devops-readonly
#   SSO start URL:   <from the admin>
#   SSO region:      <from the admin>
#   account / role:  the read-only permission set

aws sso login --profile devops-readonly
aws sts get-caller-identity --profile devops-readonly
```

The profile name `devops-readonly` is an example. Use the profile provided by your team and set the same name in
`DEVOPS_AWS_PROFILE` below. If you have a separate, approved AWS write role for tools, configure it separately; do not
use it for model sign-in.

## 2.5 Personal settings

Do this **inside the project repository** after the toolkit is installed
([step 3](03-enable-the-toolkit-in-your-project.md)), or in this folder to try it out.

```powershell
Copy-Item .claude\settings.local.example.json .claude\settings.local.json
notepad .claude\settings.local.json
```

Claude Code authentication is handled by the sign-in flow; you do not need to add model IDs, API keys, or Bedrock
settings here. Fill in the AWS/MCP settings you use:

| Key | Put | Example |
|---|---|---|
| `CLAUDE_CODE_USE_POWERSHELL_TOOL` | `1` - keeps the PowerShell tool available on Windows | `1` |
| `DEVOPS_AWS_PROFILE` | Read-only profile for the AWS MCP servers | `devops-readonly` |
| `DEVOPS_AWS_WRITE_PROFILE` | Write profile (only if you have one; otherwise reuse the read-only name) | `devops-write` |
| `DEVOPS_AWS_REGION` | Region of the project's AWS resources | `us-east-1` |
| `AMP_WORKSPACE_URL`, `GRAFANA_URL`, `ARGOCD_BASE_URL`, `ADO_ORG` | Monitoring, Argo CD and Azure DevOps addresses | see [06-mcp-servers.md](06-mcp-servers.md) |

A filled-in example:

```json
{
  "$schema": "https://json.schemastore.org/claude-code-settings.json",
  "env": {
    "CLAUDE_CODE_USE_POWERSHELL_TOOL": "1",
    "DEVOPS_AWS_PROFILE": "devops-readonly",
    "DEVOPS_AWS_WRITE_PROFILE": "devops-readonly",
    "DEVOPS_AWS_REGION": "us-east-1",
    "AMP_WORKSPACE_URL": "https://aps-workspaces.us-east-1.amazonaws.com/workspaces/ws-1234abcd",
    "GRAFANA_URL": "https://grafana.example.internal",
    "ARGOCD_BASE_URL": "https://argocd.example.internal",
    "ADO_ORG": "my-ado-org"
  }
}
```

`settings.local.json` is personal and gitignored. **Do not put tokens in it.** Tokens go in user environment variables
(next step).

## 2.6 Tokens for MCP servers (user environment variables)

Some MCP servers need a token. Set them once as **user** environment variables, then open a new terminal and restart
VS Code:

```powershell
setx GITHUB_PAT "<fine-grained, read-only GitHub token>"
setx GRAFANA_SERVICE_ACCOUNT_TOKEN "<Grafana service account token, Viewer role>"
setx ARGOCD_API_TOKEN "<Argo CD read-only account token>"
```

Skip any server you do not use yet. Jira and Azure DevOps sign in through the browser instead
([06-mcp-servers.md](06-mcp-servers.md)).

> If `/mcp` later shows a server failing because of an empty URL or profile, set that variable with `setx` as well
> (for example `setx DEVOPS_AWS_PROFILE devops-readonly`). Real environment variables always work for `.mcp.json`.

## 2.7 Corporate proxy

If your network uses a proxy or inspects TLS, add these to the `env` block of `settings.local.json` **and** set them as
user environment variables:

```json
"HTTPS_PROXY": "http://<proxy-host>:<port>",
"HTTP_PROXY": "http://<proxy-host>:<port>",
"NO_PROXY": "localhost,127.0.0.1",
"NODE_EXTRA_CA_CERTS": "C:\\certs\\corp-root-ca.pem"
```

Ask IT for the proxy address and the root certificate file. `uvx` (Python) may also need `SSL_CERT_FILE` and
`REQUESTS_CA_BUNDLE` pointing at the same certificate, and the AWS CLI `AWS_CA_BUNDLE`.

## 2.8 Check it works

```powershell
pwsh scripts/Test-ClaudeSetup.ps1        # PASS / WARN / FAIL for every item
claude
```

Inside Claude Code:

```text
/status
```

Confirm your Anthropic account and model are shown. Then ask:

```text
Say hello and tell me which model and provider you are using.
```

If anything fails, see [09-troubleshooting.md](09-troubleshooting.md).

## 2.9 macOS / Linux differences

| Step | macOS / Linux |
|---|---|
| Install Claude Code | `curl -fsSL https://claude.ai/install.sh \| bash` |
| Tools | `brew install git node uv awscli gh kubectl helm` + Docker Desktop |
| Tokens | `export GITHUB_PAT=...` lines in `~/.zshrc` or `~/.bashrc` |
| Setup check | `scripts/check-claude-setup.sh` |
| `.mcp.json` | See [06-mcp-servers.md](06-mcp-servers.md#67-macos-and-linux) - two small edits |

Next: [3. Enable the toolkit in your project](03-enable-the-toolkit-in-your-project.md)
