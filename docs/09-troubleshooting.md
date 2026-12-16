# 9. Troubleshooting

Start with the setup check; it finds most problems:

```powershell
pwsh scripts/Test-ClaudeSetup.ps1          # bash: scripts/check-claude-setup.sh
```

Inside Claude, `/status`, `/mcp`, `/agents`, `/memory`, `/permissions` and `/doctor` show what is loaded.

## Install and start

| Symptom | Fix |
|---|---|
| `claude` is not recognized | Open a **new** terminal. Still missing: add `%USERPROFILE%\.local\bin` to your user `PATH`, or reinstall (`irm https://claude.ai/install.ps1 \| iex`) |
| `irm` is not recognized | You are in CMD, not PowerShell. Open PowerShell |
| Installer fails with 403 / TLS / timeout | Corporate proxy - set `HTTPS_PROXY` first ([02 §2.6](02-install-and-connect-claude-code.md#26-corporate-proxy)), or install with `winget install Anthropic.ClaudeCode` |
| It does not let me sign in | Sign in with the organization's Anthropic account and confirm it includes Claude Code access. In VS Code, remove `claudeCode.disableLoginPrompt` or set it to `false` |
| Project settings, hook or agents are ignored | You did not trust the folder. Restart `claude` in the repository root and accept the trust prompt |

## Claude Code sign-in

| Symptom | Fix |
|---|---|
| `/status` shows Amazon Bedrock or model calls use Bedrock | Remove `CLAUDE_CODE_USE_BEDROCK=1` from `.claude/settings.local.json`, VS Code settings, and your environment; restart Claude Code |
| Organization account cannot sign in or use Claude Code | Ask the Anthropic account administrator to confirm Claude Code access is included and enabled for your account |
| Sign-in repeatedly expires or browser authentication fails | Update Claude Code (`claude update`), restart it, and sign in again; contact your account administrator if it continues |

## MCP servers

| Symptom | Fix |
|---|---|
| A server shows **failed** in `/mcp` | Run its command by hand (from `.mcp.json`) in a terminal to see the real error |
| AWS servers fail | `uvx` installed? `aws sso login --profile devops-readonly` done? First start downloads packages - wait and retry |
| `eks` lists nothing / Unauthorized | Your read-only role has no EKS access entry in that cluster; ask the cluster admin |
| `grafana` / `terraform` fail | Docker Desktop not running |
| `argocd` fails on macOS / Linux | Change `cmd /c npx` to `npx` ([06 §6.7](06-mcp-servers.md#67-macos-and-linux)) |
| `github` 401 | `GITHUB_PAT` not set in this terminal (`setx` needs a **new** terminal and VS Code restart), or the token expired |
| Error shows a default value (`devops-readonly`, `<ORG>`, `example.com`) | The variable did not reach the server; `setx <NAME> <value>`, open a new terminal, restart Claude |
| `jira` / `azure-devops` say not authenticated | `/mcp` → server → **Authenticate** |
| I declined a server by mistake | `claude mcp reset-project-choices`, then restart `claude` |
| Write server will not enable | Expected: it is in `disabledMcpjsonServers`. Enable in `/mcp` for the session only if approved |

## Agents, skills, commands, rules

| Symptom | Fix |
|---|---|
| `/agents` does not list the project agents | Started outside the repository root, or a file's frontmatter has a YAML error; check with `claude plugin validate .claude/agents` |
| Agent "would be spawned with zero tools" | None of its tools resolved (all its MCP servers are down). Connect one in `/mcp` |
| Claude does not pick the agent I expect | Name it: `Use the <name> subagent to ...` or `@agent-<name>` |
| A skill never loads | Name it (`Use the <skill> skill ...`) or call `/<skill>`; check its `description` has a clear "USE WHEN" |
| A command is missing from `/` | File not in `.claude/commands/`, or bad frontmatter |
| A rule seems ignored | Path rules load only when Claude reads or edits a matching file. Check `/memory` after opening such a file; check the `paths:` glob |

## Permissions and the hook

| Symptom | Fix |
|---|---|
| A command is blocked that should run | A deny rule or the hook matched; the message says which class. Run it yourself if legitimate, or change the rule in a reviewed PR |
| Every command fails with a hook error | `node` missing, or Git Bash missing on Windows (the hook runs with `shell: bash`). Install, restart. Test: `node .claude/hooks/guard-commands.test.js` |
| `Unknown field "onFailure"` or `"shell"` warning | Update Claude Code (`claude update`); these fields need a recent version |
| PowerShell tool missing on Windows | Set `CLAUDE_CODE_USE_POWERSHELL_TOOL=1` in `settings.local.json` `env` |
| Asked again and again for the same read command | Choose "don't ask again" for that read command only, or add it to `allow` in a PR |
| Claude says it cannot edit | You are in plan mode; approve the plan, or `Shift+Tab` to `default` |

## Scripts

| Symptom | Fix |
|---|---|
| `.ps1` blocked by execution policy | `pwsh -ExecutionPolicy Bypass -File scripts\<name>.ps1`, or `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| `bash\r: No such file` | CRLF line endings; `git add --renormalize .` (the `.gitattributes` keeps LF) |
| `Permission denied` running `.sh` | `git update-index --chmod=+x scripts/*.sh` or run with `bash scripts/<name>.sh` |
| Installer reports `SKIP` | A different file already exists; merge it ([03 §3.2](03-enable-the-toolkit-in-your-project.md#32-merging-into-a-repository-that-already-has-claude-files)) |

## Still stuck

1. `claude --debug` shows hook, MCP and settings loading in detail.
2. `/doctor` and `claude doctor` check the installation.
3. Docs: <https://code.claude.com/docs/en/troubleshooting>.
