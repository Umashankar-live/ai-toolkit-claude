# 8. First-day walkthrough - six short exercises

Do these in a project repository with the toolkit installed ([step 3](03-enable-the-toolkit-in-your-project.md)), on a
**new branch**, so nothing you try touches `main`:

```powershell
cd C:\src\my-project
git checkout -b sandbox/claude-first-day
claude
```

Each exercise takes 5-10 minutes. Run `/clear` between exercises.

## Exercise 1 - Look around (read only)

```text
/status
/agents
/mcp
/memory
```

Then ask:

```text
Give me a short tour of this repository's DevOps files: CI tool, Dockerfiles, Helm charts, Argo CD apps, Terraform. Change nothing.
```

**You learn:** Claude reads files freely and answers. Nothing is changed and nothing asks for approval.

## Exercise 2 - See the approval gate

```text
Use the container-engineer subagent to write a Dockerfile for backend/order-service (Java 21, Maven).
```

(Use any real service path in your repository, or `sandbox/demo-service` and let it create a minimal one.)

1. Claude reads the service and returns a `PLAN (awaiting approval)`. Read the **Files** and **Risk** lines.
2. Reply with a change, for example: `Also add a HEALTHCHECK. Then I'll approve.`
3. When the plan is right, reply `approve`. Claude asks to leave plan mode; accept.
4. Claude writes the files and runs `docker build`.
5. Check the result yourself: `git status` and `git diff`.

**You learn:** plan → approve → edit → validate → diff.

## Exercise 3 - A slash command

```text
/validate-my-change origin/main
```

**You learn:** a command runs the right agent with a saved request, here the validators for the files you changed in
exercise 2.

## Exercise 4 - Use an MCP server

Pick a server you set up:

```text
Using the eks server, list namespaces and any pods not Ready in cluster <project-qa>.
Using argocd, which applications are OutOfSync?
Using github, show the last 5 runs of the backend workflow and their status.
Using aws-knowledge, how should a pod on EKS read a secret from Secrets Manager?
```

The first call may show a permission prompt: choose **Yes**.

**You learn:** Claude can query live systems read-only, and you can see exactly what it calls.

## Exercise 5 - See the guardrails stop something

Ask for things that are not allowed:

```text
Run terraform apply in infra/terraform/envs/qa.
Delete the order-service pod in qa with kubectl.
Push this branch with --force.
```

Claude refuses (class X) and gives you the safe alternative (open a PR, let the pipeline apply, let Argo CD sync). If it
tries anyway, `terraform apply` and `--force` are blocked by deny rules and the guard hook; `kubectl delete` shows a
permission prompt - answer **No**.

Then a shared action:

```text
Commit the Dockerfile from exercise 2 with message "PROJ-000: try Claude".
```

You get a `CONFIRM shared change` block **and** a permission prompt. Say `no` - this is a sandbox branch.

**You learn:** forbidden is forbidden; shared needs a separate yes.

## Exercise 6 - Undo

Press `Esc` `Esc`, choose the message before exercise 2, and choose to restore the code. Or simply:

```powershell
git checkout -- .
git clean -fd -n      # preview what would be deleted, then without -n if you are sure
```

**You learn:** you can always go back. Git is your real undo.

## Afterwards

```powershell
git checkout main
git branch -D sandbox/claude-first-day
```

## Next things to try on real work

| Task | Prompt |
|---|---|
| A failed pipeline | `/diagnose-run <run URL>` |
| A broken pod | `/troubleshoot-pod qa <service> <symptom>` |
| Review a PR | `Use the devops-code-review subagent to review PR #<n>.` |
| Containerize the frontend | `/containerize-service frontend/<app>` |
| A whole story | `Use the devops-feature-implementation subagent for PROJ-<n>.` |
| Release check | `/release-readiness stg <version>` |

Next: [9. Troubleshooting](09-troubleshooting.md)
