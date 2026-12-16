# ai-toolkit-claude - DevOps AI toolkit for Claude Code (AWS · React · Java)

A ready-to-use set of **subagents, skills, slash commands, MCP servers, rules and guardrails** that turns Claude Code
into a DevOps assistant for an AWS project with a React frontend and a Java (Spring Boot / Maven) backend. Sign in to
Claude Code with your organization's Anthropic account; AWS sign-in is used separately for AWS tools.

It helps with CI pipelines (GitHub Actions, CodePipeline + CodeBuild or Azure DevOps), Dockerfiles, Helm charts,
Argo CD (GitOps) deployments to EKS, Terraform, monitoring, incident investigation and release checks. It always
**plans first and asks for your approval** before it changes anything.

> **New to Claude Code?** Read the docs in order, starting with
> [docs/01-claude-code-basics.md](docs/01-claude-code-basics.md). Setup takes about an hour the first time.

## What is in the box

| Folder / file | What it is | Count |
|---|---|---|
| [CLAUDE.md](CLAUDE.md) | Project memory: Claude reads it at the start of every session (stack, guardrails summary, which agent to use) | 1 |
| [.claude/agents/](.claude/agents/) | **Subagents** - specialists with their own tools and instructions | 8 |
| [.claude/skills/](.claude/skills/) | **Skills** - step-by-step playbooks that load when a task matches | 18 |
| [.claude/commands/](.claude/commands/) | **Slash commands** - `/name args` shortcuts that run a task in the right subagent | 6 |
| [.claude/rules/](.claude/rules/) | **Rules** - conventions that load for matching paths (`guardrails.md` always loads) | 8 |
| [.claude/settings.json](.claude/settings.json) | Team settings: plan mode, allow / ask / deny permission rules, write MCP servers off, guard hook | 1 |
| [.claude/hooks/](.claude/hooks/) | Guard hook that blocks or asks about risky shell commands, plus its test | 2 |
| [.claude/settings.local.example.json](.claude/settings.local.example.json) | Template for **your** personal settings (AWS profiles, URLs) | 1 |
| [.mcp.json](.mcp.json) | **MCP servers** - connections to AWS, EKS, CloudWatch, Prometheus, Grafana, Argo CD, Terraform, GitHub, Azure DevOps, Jira | 16 |
| [scripts/](scripts/) | Validation and diagnostic scripts (bash + PowerShell), the installer and the setup check | 18 |
| [templates/](templates/) | Starter files the skills copy: Dockerfiles, CI pipelines, Helm chart, Argo CD, Terraform, alerts | - |
| [.githooks/](.githooks/) | Pre-commit hook that runs the validators on changed files | 1 |
| [docs/](docs/) | Beginner documentation (below) | 11 |

## Documentation - read in this order

| # | Doc | Read it when |
|---|---|---|
| 0 | [At a glance](docs/00-at-a-glance.md) | You want the one-page cheat sheet |
| 1 | [Claude Code basics](docs/01-claude-code-basics.md) | You have never used Claude Code - concepts in plain words |
| 2 | [Install Claude Code](docs/02-install-and-connect-claude-code.md) | Setting up your machine and signing in (Windows step by step) |
| 3 | [Enable the toolkit in your project](docs/03-enable-the-toolkit-in-your-project.md) | Copying the toolkit into a repository and switching everything on |
| 4 | [Using the agents](docs/04-using-agents.md) | Learning each of the 8 subagents, with exact prompts |
| 5 | [Commands and skills](docs/05-commands-and-skills.md) | Learning the 6 slash commands and 18 skills |
| 6 | [MCP servers](docs/06-mcp-servers.md) | Connecting and using the 16 servers |
| 7 | [Guardrails and approvals](docs/07-guardrails-and-approvals.md) | Understanding what Claude may and may not do |
| 8 | [First-day walkthrough](docs/08-first-day-walkthrough.md) | Hands-on practice, 6 short exercises |
| 9 | [Troubleshooting](docs/09-troubleshooting.md) | Something does not work |
| 10 | [Maintaining the toolkit](docs/10-maintaining-the-toolkit.md) | Adding or changing an agent, skill, command, rule or server |

## Quick start (Windows)

```powershell
# 1. Install Claude Code and check it (details: docs/02)
irm https://claude.ai/install.ps1 | iex
claude --version

# 2. Copy the toolkit into your project repository (preview first)
cd "$env:USERPROFILE\OneDrive - Halliburton\Desktop\ai-toolkit-claude"
pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project -DryRun
pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project

# 3. Personal settings: copy, then fill in your AWS MCP profile and service URLs
cd C:\src\my-project
Copy-Item .claude\settings.local.example.json .claude\settings.local.json
notepad .claude\settings.local.json

# 4. Sign in to AWS for the AWS tools, then check everything
aws sso login --profile devops-readonly
pwsh scripts/Test-ClaudeSetup.ps1

# 5. Start Claude Code and sign in with your organization's Anthropic account
claude
```

Inside Claude, run `/status` (confirm your Anthropic account and model), `/agents` (8 project agents), `/mcp` (servers
connected) and then try:

```text
/validate-my-change origin/main
```

## Two ways to use this folder

1. **Install into a project repository (recommended).** Run the installer as above. The toolkit becomes part of the
   repository, is reviewed in a pull request and is shared with the whole team.
2. **Try it here first.** Open a terminal in this folder and run `claude`. Agents, commands and rules work, but
   validation scripts have nothing to validate until there is project code.

## Safety in one paragraph

Sessions start in **plan mode**: Claude reads and proposes a `PLAN (awaiting approval)` and changes nothing until you
approve. Every shared action (push, PR, pipeline run, Argo CD sync, AWS write) needs its own "yes". Forbidden actions
(`terraform apply`, `kubectl delete`, `git push --force`, `docker push`, reading secrets, and more) are blocked by
permission rules **and** by the guard hook. The MCP servers use a read-only AWS profile and the four write servers are
switched off. Details: [docs/07-guardrails-and-approvals.md](docs/07-guardrails-and-approvals.md).
