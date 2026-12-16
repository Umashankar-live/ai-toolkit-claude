# 3. Enable the toolkit in your project

You have Claude Code installed and signed in with your Anthropic account ([step 2](02-install-and-connect-claude-code.md)). Now put the
toolkit into the project repository and switch each part on.

## 3.1 Copy the toolkit into the repository

### Option A - installer script (recommended)

The installer copies `CLAUDE.md`, `.mcp.json`, `.claude/`, `scripts/`, `templates/`, `.githooks/` and `.gitattributes`
into your repository. It **never overwrites** a file that already exists and differs (it reports it as `SKIP`), and it
adds `.claude/settings.local.json` to `.gitignore`.

```powershell
cd "$env:USERPROFILE\OneDrive - Halliburton\Desktop\ai-toolkit-claude"

# 1. Preview: lists every file as ADD / SAME / SKIP, writes nothing
pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project -DryRun

# 2. Install
pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project

# Optional: also copy these docs to C:\src\my-project\docs\ai-toolkit-claude\
pwsh scripts/Install-ClaudeToolkit.ps1 -Target C:\src\my-project -WithDocs
```

bash (macOS, Linux, Git Bash):

```bash
scripts/install-claude-toolkit.sh --target ~/src/my-project --dry-run
scripts/install-claude-toolkit.sh --target ~/src/my-project
```

What the result words mean:

| Word | Meaning | What to do |
|---|---|---|
| `ADD` | New file copied | Nothing |
| `SAME` | Already identical | Nothing |
| `SKIP` | A different file already exists; left alone | Merge by hand (see 3.2), or rerun with `-Force` if you are sure |
| `OVERWRITE` | Replaced (only with `-Force`) | Review with `git diff` |

If the project already has a `CLAUDE.md`, the toolkit copy is written as `CLAUDE.devops.md`. Add this line at the top of
your existing `CLAUDE.md` so Claude loads both:

```markdown
@CLAUDE.devops.md
```

### Option B - copy by hand

Copy the same folders and files with Explorer, then add this line to the repository's `.gitignore`:

```text
.claude/settings.local.json
```

### Option C - your user folder (every repository, just for you)

To have the agents and skills in **every** project on your laptop, copy them to your user folder:

```powershell
Copy-Item -Recurse .claude\agents, .claude\skills, .claude\commands "$env:USERPROFILE\.claude\" -Force
```

Project files win over user files with the same name. Rules, MCP servers, settings and the hook are best kept per
project, so use Option A for real work.

## 3.2 Merging into a repository that already has Claude files

| File | How to merge |
|---|---|
| `.mcp.json` | Copy the server entries you want from the toolkit file into the `mcpServers` object of yours |
| `.claude/settings.json` | Add the toolkit's `allow`, `ask`, `deny` entries to your lists; add `disabledMcpjsonServers` and the `hooks` block; keep `"defaultMode": "plan"` |
| `.claude/agents/`, `skills/`, `commands/`, `rules/` | Files with different names simply sit side by side. For the same name, compare and keep one |
| `CLAUDE.md` | Use `CLAUDE.devops.md` plus the `@CLAUDE.devops.md` import (above) |

## 3.3 Personal settings

In the project repository:

```powershell
cd C:\src\my-project
Copy-Item .claude\settings.local.example.json .claude\settings.local.json
notepad .claude\settings.local.json      # fill in as described in 02, section 2.5
```

## 3.4 Make the scripts executable and the line endings right

```bash
git add CLAUDE.md .mcp.json .claude scripts templates .githooks .gitattributes .gitignore
git add --renormalize .
git update-index --chmod=+x scripts/*.sh .githooks/pre-commit
scripts/install-hooks.sh          # or: pwsh scripts/Install-Hooks.ps1   (optional pre-commit validators)
```

`git update-index` works only on files that are already added, hence the first line.

## 3.5 Run the setup check

```powershell
aws sso login --profile devops-readonly
pwsh scripts/Test-ClaudeSetup.ps1          # bash: scripts/check-claude-setup.sh
```

Fix every `FAIL`. `WARN` lines are for optional tools or servers you may not need yet.

## 3.6 Start Claude and switch everything on

```powershell
cd C:\src\my-project
claude
```

The first start in a folder asks a few questions. Here is what to answer:

| Prompt | Answer |
|---|---|
| **Do you trust the files in this folder?** | **Yes** - it is your repository. Without trust Claude ignores the project settings and hooks |
| **New MCP servers found in .mcp.json - approve?** | Choose to review them one by one and approve the ones you have set up. The 4 `*-write` servers are disabled anyway |
| Hook / settings changes detected | Review and accept. This appears when `.claude/settings.json` changes |

Then verify each part, one command at a time:

| Check | Type | You should see |
|---|---|---|
| Provider | `/status` | Your signed-in Anthropic account and model; settings files: user, project, local |
| Agents | `/agents` | 8 project agents: aws-devops-chatops, container-engineer, devops-code-review, devops-feature-implementation, helm-gitops-engineer, incident-investigator, pipeline-engineer, terraform-engineer |
| Commands and skills | `/` | 6 commands (`/containerize-service`, `/diagnose-run`, `/new-service`, `/release-readiness`, `/troubleshoot-pod`, `/validate-my-change`) and 18 skills |
| MCP servers | `/mcp` | Each server you approved: **connected**. Write servers: **disabled** |
| Memory and rules | `/memory` | `CLAUDE.md` and `.claude/rules/guardrails.md` loaded |
| Permissions | `/permissions` | The allow / ask / deny rules from `.claude/settings.json` |
| Mode | look under the input box | **plan mode** |

### Sign in to the browser-based servers

In `/mcp`, select **jira** → **Authenticate**; a browser opens for your Atlassian login. Do the same for
**azure-devops** if your project uses it.

### If you change your mind about a server

```powershell
claude mcp reset-project-choices     # asks again on the next start
claude mcp list                      # status of every server, from the terminal
```

## 3.7 Your first real request

```text
/validate-my-change origin/main
```

or in plain words:

```text
Use the aws-devops-chatops subagent: give me a short tour of this repository's DevOps files and tell me which CI tool it uses.
```

Claude reads the repository, answers, and changes nothing. You are set up.

## 3.8 Commit the toolkit for the team

Ask Claude, or do it yourself:

```powershell
git checkout -b ABC-123-claude-devops-toolkit
git add CLAUDE.md .mcp.json .claude scripts templates .githooks .gitattributes .gitignore
git status        # make sure .claude/settings.local.json is NOT listed
git commit -m "ABC-123: add Claude Code DevOps toolkit"
git push -u origin ABC-123-claude-devops-toolkit
```

Then open a pull request. Once merged, teammates only do steps 3.3 to 3.6.

Next: [4. Using the agents](04-using-agents.md)
