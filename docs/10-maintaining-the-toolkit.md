# 10. Maintaining the toolkit

Every change to the toolkit goes through a pull request, like code. Test it in your own session before you open the PR.

## Layout

```text
CLAUDE.md                         project memory - keep it short (stack, guardrails summary, routing table, Always)
.mcp.json                         MCP servers (no secrets, ${VAR:-default} only)
.claude/
  settings.json                   team permissions, plan mode, disabled write servers, hook
  settings.local.example.json     template for personal settings
  agents/<name>.md                subagents
  skills/<name>/SKILL.md          skills (+ optional extra files in the same folder)
  commands/<name>.md              slash commands
  rules/<name>.md                 rules (paths: frontmatter = path-scoped; none = always)
  hooks/guard-commands.js         command guard + guard-commands.test.js
scripts/                          validators, diagnostics, installer, setup check (bash + pwsh pairs)
templates/                        starter files copied by skills
```

## Add or change a subagent

Create `.claude/agents/<name>.md` (the file name and `name` must match, lowercase with hyphens):

```markdown
---
name: release-notes-writer
description: "Writes release notes from merged PRs and Jira issues between two tags. USE WHEN the user asks for release notes or a changelog."
tools: Read, Glob, Grep, Bash, Edit, Write, TodoWrite, mcp__github__*, mcp__jira__*, Skill
---

You write release notes for <PROJECT>.

Follow .claude/rules/guardrails.md: post a PLAN before writing files; never push or publish.

## Steps
1. ...
```

- `description` decides when Claude delegates automatically: say what it does **and** "USE WHEN ...".
- `tools`: only what the agent needs. Leave out `Edit, Write` for review-only agents. `mcp__<server>__*` grants one
  server; the server must exist in `.mcp.json`.
- Optional fields: `model`, `permissionMode`, `skills`, `maxTurns`, `color`.
- Add a row to the routing table in `CLAUDE.md` and to [04-using-agents.md](04-using-agents.md) and
  [00-at-a-glance.md](00-at-a-glance.md).
- Check: `claude plugin validate .claude/agents`, then `/agents` in a new session.

## Add or change a skill

Create `.claude/skills/<name>/SKILL.md`:

```markdown
---
name: kafka-topic-onboard
description: "Create a Kafka topic with Terraform and wire the service config. USE WHEN the user asks for a new topic, or a service needs to publish/consume a new topic."
---

# Kafka topic onboarding

## Steps
1. ...
## Validation
- scripts/validate-terraform.sh --changed-only
```

Put starter files in `templates/<area>/` and refer to them from the skill. Test with `Use the <name> skill ...` and
with a natural request that should trigger it.

## Add or change a slash command

Create `.claude/commands/<name>.md`:

```markdown
---
description: "Rotate the Grafana service account token reminder in Jira."
argument-hint: "<env>"
context: fork
agent: aws-devops-chatops
background: false
---

Environment: $ARGUMENTS
...
```

`context: fork` + `agent:` runs it in that subagent; `background: false` waits for the result.

## Add or change a rule

Create `.claude/rules/<name>.md`. Add `paths:` to load it only for matching files; leave it out to load it always
(keep always-on rules few and short).

```markdown
---
paths:
  - "kafka/**"
  - "**/*.avsc"
---

# Kafka conventions
- ...
```

## Add an MCP server

1. Add the entry to `.mcp.json`. Settings via `${VAR:-default}`; secrets only as `${VAR}` from the environment.
2. Read-only first. If there is a write variant, name it `<server>-write` and add it to `disabledMcpjsonServers` and to
   the `ask` list in `.claude/settings.json`.
3. Add `mcp__<server>__*` to the agents that need it.
4. Add the variable to `settings.local.example.json` (non-secret) or to [02 §2.5](02-install-and-connect-claude-code.md#25-tokens-for-mcp-servers-user-environment-variables) (secret), and to the setup check scripts if it is a token.
5. Document it in [06-mcp-servers.md](06-mcp-servers.md) and [00-at-a-glance.md](00-at-a-glance.md).

## Change a permission or the guard hook

- Permission rules: `.claude/settings.json`. Prefer `ask` over `allow` for anything that changes something.
- Hook: edit the `DENY` / `ASK` lists in `.claude/hooks/guard-commands.js`, add a case to `guard-commands.test.js`, run:

  ```powershell
  node .claude/hooks/guard-commands.test.js
  ```

- Keep `.claude/rules/guardrails.md`, the permission lists and the hook telling the same story.

## Before you open the PR

```powershell
node .claude/hooks/guard-commands.test.js
pwsh scripts/Test-ClaudeSetup.ps1 -SkipAws
claude plugin validate .claude/agents
git diff --check                       # trailing spaces / CRLF
```

Then start a fresh `claude` session and try the changed agent, skill or command once.

## Updating projects that already installed the toolkit

Run the installer again with `-DryRun`. Files you did not change show `SAME`; toolkit updates show `SKIP` because they
differ. Review them and rerun with `-Force`, or copy the files you want, then commit through a PR.
