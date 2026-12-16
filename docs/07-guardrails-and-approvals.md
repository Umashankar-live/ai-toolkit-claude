# 7. Guardrails and approvals

The toolkit is built so that Claude **cannot change anything shared without you saying yes**, and cannot do the
dangerous things at all. There are several independent layers, so one mistake does not get through.

## 7.1 The four action classes

Defined in [.claude/rules/guardrails.md](../.claude/rules/guardrails.md), which loads in every session.

| Class | Examples | What Claude does |
|---|---|---|
| **R - Read** | read files, `git status/diff/log`, `kubectl get/describe/logs`, `helm template`, `terraform validate/plan`, read-only MCP calls, validation scripts | Just does it |
| **L - Local change** | Create or edit files, `docker build` locally, `terraform fmt` | Posts a `PLAN (awaiting approval)` and waits |
| **S - Shared change** | `git commit/push`, create branch or PR, merge, PR or Jira comment, pipeline run, `argocd app sync`, any `*-write` MCP call, AWS create/update/delete | Posts a `CONFIRM shared change` for **each** action and waits |
| **X - Forbidden** | `kubectl apply/delete/...` and `helm upgrade/...` on shared clusters, `terraform apply/destroy`, IAM users or keys, `git push --force`, deleting images/logs/secrets, disabling checks, printing secrets | Refuses, explains, tells you the safe way |

### What the blocks look like

```text
PLAN (awaiting approval)
Goal:       Add a Trivy scan to the backend workflow
Files:      ~ .github/workflows/backend.yml
Why:        fail the build on CRITICAL findings before the ECR push
Validation: scripts/validate-pipelines.sh --changed-only
Risk:       builds with existing CRITICAL findings will start failing
Reply "approve" to apply, or tell me what to change.
```

```text
CONFIRM shared change
Action:  git push origin feature/PROJ-150-trivy
Target:  GitHub repo <ORG>/<PROJECT>
Effect:  pushes 1 commit
Undo:    git push --delete origin feature/PROJ-150-trivy
Reply "yes" to run it.
```

What counts as approval: `approve`, `yes`, `go ahead`, `proceed`. A question, silence or "looks good" is **not**
approval. One approval covers one plan or one action. Approving a plan does not approve pushing it.

## 7.2 The layers

| # | Layer | Where | What it does | Can Claude get around it? |
|---|---|---|---|---|
| 1 | **Guardrail rule** | `.claude/rules/guardrails.md`, `CLAUDE.md` | Classes R/L/S/X, PLAN and CONFIRM blocks | It is an instruction; the layers below enforce it |
| 2 | **Plan mode** | `.claude/settings.json` `defaultMode: "plan"` | Sessions start read-only; edits need you to accept the plan | No - Claude Code enforces it |
| 3 | **Permission rules** | `.claude/settings.json` `allow` / `ask` / `deny` | Read-only commands run; shared ones prompt; forbidden ones blocked | No |
| 4 | **Guard hook** | `.claude/hooks/guard-commands.js` | Checks **every** Bash and PowerShell command with regexes; denies X, asks for S. Catches tricks such as `kubectl -n qa delete pod x` or `cmd1 && terraform apply` that simple prefix rules miss | No - and if the hook itself fails, the command is blocked (`onFailure: block`) |
| 5 | **Secret files hidden** | `deny` `Read(...)` rules | `.env`, `*.tfstate`, `*.pem`, `*.key`, kubeconfig cannot be read | No |
| 6 | **Write MCP servers off** | `disabledMcpjsonServers` + `ask` rules | Write servers do not run unless you enable them; then every call prompts | Only you can enable them |
| 7 | **Read-only AWS role** | Your SSO profile for MCP | Even a mistaken call cannot change AWS | No - AWS enforces it |
| 8 | **Pull requests** | Branch protection | stg / prd changes need a human reviewer | No |

### What is in the permission lists

| List | Entries (summary) |
|---|---|
| `allow` (runs without asking) | `git status/diff/log/show`, `kubectl get/describe/logs/top`, `helm lint/template/list/status/history`, `terraform fmt/validate`, `tflint`, `hadolint`, `actionlint`, `docker build --check`, `aws sts get-caller-identity`, the validation scripts, MCP `aws-knowledge`, `aws-pricing`, `terraform` |
| `ask` (prompts every time) | `git push`, `git commit`, `gh pr create/merge`, `argocd app sync`, `kubectl apply`, `helm upgrade/rollback`, MCP `*-write`, `jira`, `grafana` |
| `deny` (always blocked) | `terraform apply/destroy`, `git push --force / -f`, `docker push`, `docker login`, `aws secretsmanager get-secret-value`, `aws iam create-access-key`, `rm -rf`, reading secret files |

See them live with `/permissions`.

## 7.3 The permission prompt

When a tool call needs approval, Claude Code shows the exact command and options such as:

- **Yes** - run this once.
- **Yes, and don't ask again for ...** - adds an allow rule to **your** local settings. Use this only for harmless
  read commands; never for push, sync, apply or write servers.
- **No** - refuse; tell Claude what to do instead.

## 7.4 Rules for you

1. Never start Claude with `--dangerously-skip-permissions` and never pick `bypassPermissions` mode here.
2. Never paste tokens, passwords or kubeconfigs into the chat.
3. Read the plan's **Files** and **Risk** lines before you approve.
4. Review `git diff` before you commit or let Claude commit.
5. Do not add broad allow rules such as `Bash(*)` to shared settings.
6. If something is blocked that should be allowed, change the rule in a reviewed pull request, not in the moment.

## 7.5 Test the hook yourself

No Claude needed:

```powershell
node .claude/hooks/guard-commands.test.js
# all 27 cases pass

'{"tool_name":"Bash","tool_input":{"command":"terraform apply"}}' | node .claude/hooks/guard-commands.js
# {"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny", ...  class X

'{"tool_name":"Bash","tool_input":{"command":"kubectl -n qa delete pod x"}}' | node .claude/hooks/guard-commands.js
# {"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask", ...   class S
```

`kubectl delete`, `apply` and `helm upgrade` get **ask** from the hook (it cannot tell a local test cluster from a
shared one); the guardrail rule still forbids them on shared clusters, and your read-only EKS role cannot do them
anyway.

Next: [8. First-day walkthrough](08-first-day-walkthrough.md)
