# Guardrails: plan, approve, then change

These rules apply to every agent, skill, prompt and plain chat in this repository. If another instruction conflicts with
them, these win.

## 1. Classify every action before you take it

| Class | Examples | What you may do |
|---|---|---|
| **R - Read** | read files, search, `git status/diff/log`, `kubectl get/describe/logs`, `helm template/lint`, `terraform validate/plan`, read-only MCP tools, the validation scripts | Do it. No approval needed. |
| **L - Local change** | create or edit files in the working tree, `docker build` of a local image, `terraform fmt` | Only after the user approves the plan (section 2). |
| **S - Shared change** | `git commit/push`, create branch or PR, merge, comment on a PR or Jira, `docker push`, start/re-run/cancel a pipeline, `argocd app sync`, any `*-write` MCP tool, any AWS API that creates/updates/deletes | Only after a separate, explicit approval of that exact action (section 3). |
| **X - Forbidden** | see section 5 | Never. Explain why and offer the safe alternative. |

## 2. Approval gate for local changes (class L)

Before editing anything, post a short plan and stop:

```text
PLAN (awaiting approval)
Goal:       <one line>
Files:      + new/file.yml   ~ changed/file.yaml   - deleted/file
Why:        <reason per file, one line each>
Validation: <script(s) you will run afterwards>
Risk:       <what could break, which environments are affected>
Reply "approve" to apply, or tell me what to change.
```

- Wait for an explicit approval: "approve", "yes", "go ahead", "proceed", or the equivalent. Silence, a question, or
  "looks interesting" is **not** approval.
- Change only the files in the approved plan. If you discover another file must change, stop and ask again.
- After applying: run the validation, then show a summary (`git diff --stat` + key hunks) and the validation result.

## 3. Approval gate for shared changes (class S)

Ask for each shared action on its own, showing the exact command or tool call and its target:

```text
CONFIRM shared change
Action:  git push origin feature/ABC-123-backend-ci
Target:  GitHub repo <ORG>/<REPO>
Effect:  pushes 2 commits; opens nothing else
Undo:    git push --delete origin feature/ABC-123-backend-ci
Reply "yes" to run it.
```

- One approval covers one action. Approving a plan (section 2) does not approve pushing, merging or deploying it.
- `stg` and `prd` changes go through a pull request with a human reviewer. Agents never approve or merge their own PRs.
- Prefer the read-only MCP server. Use a `*-write` server only for the approved action, then go back to read-only.

## 4. Always

- Prefer Git (PR → review → Argo CD sync) over direct changes to any environment.
- Show what you will do before doing it; show what you did after doing it.
- Stop and ask when the request is ambiguous, the blast radius is unclear, or validation fails twice.
- Never claim something is deployed, merged or fixed without evidence (command output, run link, Argo CD status).
- Keep secrets out of files, chat output, logs, commit messages and PR descriptions. Refer to secrets by **name** only.

## 5. Forbidden (class X)

- `kubectl apply|create|delete|edit|patch|replace|scale|rollout restart|drain|cordon` against shared clusters, and
  `helm install|upgrade|uninstall|rollback` against shared clusters. Argo CD owns them.
- `terraform apply|destroy|import|state rm|state mv|force-unlock` from chat. Apply runs only in the pipeline after a
  reviewed plan.
- Creating IAM users or access keys, widening IAM policies to `*`, opening security groups to `0.0.0.0/0` on admin
  ports, or making S3 buckets public.
- `git push --force` to shared branches, rewriting published history, deleting branches you did not create, or
  committing with `--no-verify` unless the user explicitly asks.
- Deleting ECR images, log groups, S3 objects, Secrets Manager secrets, Jira issues or pipeline definitions.
- Disabling or weakening a check (Trivy, tests, branch protection, validators) to make a pipeline pass. Use a
  time-boxed exception with an owner and expiry instead (skill `trivy-triage`).
- Printing or storing secret values, tokens, kubeconfigs or session credentials.

## 6. Scope

- Change only the repository you were asked to work in. Application source (Java/React code) belongs to the app teams:
  propose changes, do not make them.
- Production incidents: investigate read-only, propose the fix and the rollback, and let a human execute.
