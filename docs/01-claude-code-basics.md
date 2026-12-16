# 1. Claude Code basics - for complete beginners

This page explains the building blocks of Claude Code in plain words, and how this toolkit uses each one. Nothing to
install yet; that is [step 2](02-install-and-connect-claude-code.md).

## What is Claude Code?

Claude Code is an AI assistant that works **inside your repository**. You chat with it in a terminal (`claude`) or in
the VS Code panel. Unlike a web chatbot it can read your files, run commands, edit code and talk to tools such as AWS,
Kubernetes or Jira, but only within the permissions you give it.

Claude Code sends your requests to Claude using your organization's **Anthropic account**. Claude Code is the program
on your laptop that reads your project instructions and carries out the steps you approve.

```text
 You ──chat──▶ Claude Code (your laptop) ──model calls──▶ Anthropic (your organization's account)
                   │
                   ├── reads CLAUDE.md, rules, agents, skills from the repo
                   ├── runs tools: Read, Edit, Bash ...  (checked by permissions + guard hook)
                   └── calls MCP servers: AWS, EKS, Argo CD, GitHub, Jira ...
```

## The building blocks

| Block | Plain meaning | Where it lives | How it starts | In this toolkit |
|---|---|---|---|---|
| **Session** | One conversation. Claude remembers everything said in it until you `/clear` it | - | `claude` in a terminal, or the VS Code panel | - |
| **CLAUDE.md** | A briefing note Claude reads at the start of **every** session | repo root | Automatically | Stack, guardrails summary, which agent to use, the "Always" rules |
| **Rule** | Extra instructions for certain files | `.claude/rules/*.md` | Automatically: always (no `paths:`) or when Claude touches a matching file | 8 rules: guardrails (always), docker, pipelines, helm-gitops, terraform, monitoring, scripts, docs |
| **Subagent** | A specialist assistant with its own instructions and a limited set of tools. It works in its own context and reports back | `.claude/agents/*.md` | Claude picks it from its description, or you ask for it by name | 8 agents, e.g. `container-engineer`, `pipeline-engineer` |
| **Skill** | A playbook: step-by-step instructions (and sometimes files) for one kind of task | `.claude/skills/<name>/SKILL.md` | Automatically when your request matches its "USE WHEN" text, or `/skill-name` | 18 skills, e.g. `dockerfile-java-maven`, `helm-validate` |
| **Slash command** | A saved prompt you run by typing `/name arguments` | `.claude/commands/*.md` | You type it | 6 commands, e.g. `/troubleshoot-pod qa order-service CrashLoopBackOff` |
| **MCP server** | A connector that gives Claude tools for an outside system | `.mcp.json` | Starts with the session after you approve it once | 16 servers: aws, eks, cloudwatch, argocd, github, jira ... |
| **Tool** | One action Claude can take: `Read`, `Edit`, `Write`, `Bash`, `Grep`, an MCP tool ... | built in / MCP | Claude chooses; you approve if needed | Each agent lists the tools it may use |
| **Permission rule** | allow / ask / deny lists for tools and commands | `.claude/settings.json` | Checked before every tool call | Read-only commands allowed, shared actions ask, dangerous ones denied |
| **Permission mode** | How cautious Claude is overall | settings, `Shift+Tab` | Starts in the configured mode | **Plan mode** by default: read and plan only |
| **Hook** | A small script Claude Code runs automatically at certain moments | `.claude/hooks/` + `settings.json` | Before every Bash / PowerShell command | `guard-commands.js` blocks or asks about risky commands |
| **Settings scopes** | Where settings come from | user `~/.claude/settings.json`, team `.claude/settings.json`, personal `.claude/settings.local.json` | Merged together | Team file is committed; your personal file (AWS MCP profiles and service URLs) is gitignored |

### Subagent vs skill vs command - which is which?

- A **subagent** is a *who*: a specialist ("the container engineer").
- A **skill** is a *how*: a playbook ("how we write a Java Dockerfile").
- A **command** is a *shortcut*: a saved request you trigger with `/` ("containerize this service").

They work together. For example, `/containerize-service backend/order-service` hands the job to the
`container-engineer` **subagent**, which follows the `dockerfile-java-maven` **skill**, copies the starter file from
`templates/docker/java-maven/`, obeys the `docker` **rule**, and checks the result with a `docker build` run through
the **Bash tool**, all inside the **guardrails**.

### Plan mode and approvals

Claude Code has permission modes. This toolkit starts every session in **plan mode**: Claude may read files and run
read-only commands, then shows you a plan. It edits nothing until you approve.

| Mode | Meaning | When to use |
|---|---|---|
| `plan` | Read and plan only | Default. Start every task here |
| `default` | Asks before each edit or command that is not pre-allowed | After you approved a plan and want to watch each step |
| `acceptEdits` | Edits files without asking; commands still follow the rules | Only for a small approved change |
| `bypassPermissions` | Skips prompts | **Never use it in this toolkit** |

Press **`Shift+Tab`** to switch modes. The current mode is shown below the input box.

On top of that, the toolkit's own guardrail asks Claude to post a `PLAN (awaiting approval)` block, and a separate
`CONFIRM shared change` block before any push, PR, pipeline run or deployment. See
[07-guardrails-and-approvals.md](07-guardrails-and-approvals.md).

## Keys and commands you will use every day

| Type | Does |
|---|---|
| `/` | Shows all commands and skills |
| `@` | Mention a file (`@deploy/helm/backend/values-qa.yaml`) or a subagent (`@agent-container-engineer`) |
| `Shift+Tab` | Switch permission mode (plan → default → accept edits) |
| `Esc` | Stop Claude right now |
| `Esc` `Esc` | Rewind to an earlier message (undo the conversation and, optionally, the file changes) |
| `/status` | Shows the signed-in provider/account, model, and settings files in use |
| `/agents` | Lists and edits subagents |
| `/mcp` | Shows MCP servers, sign in, enable or disable one |
| `/permissions` | Shows the allow / ask / deny rules in effect |
| `/memory` | Shows and edits CLAUDE.md and loaded rules |
| `/compact` | Summarises a long conversation to free space |
| `/clear` | Starts a fresh conversation (do this between unrelated tasks) |
| `/help` | All built-in commands |
| `claude -c` | Continue the last conversation in this folder |

## Good habits

1. **One task per conversation.** `/clear` before starting something unrelated.
2. **Say what, where and done-when.** "Add a Trivy step to `.github/workflows/backend.yml`; done when
   `scripts/validate-pipelines.sh` passes."
3. **Read the plan before you approve.** Check the file list and the risk line.
4. **Name the agent** when you know which one you want: "Use the terraform-engineer subagent to ...".
5. **Never paste secrets** into the chat. Refer to them by name.
6. **Review the diff** (`git diff`) before you commit. You own the change, not Claude.

Next: [2. Install Claude Code](02-install-and-connect-claude-code.md)
