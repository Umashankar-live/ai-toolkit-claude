---
name: jira-workflow
description: Read, create, update, transition and link Jira issues for DevOps work through the Atlassian (Rovo) MCP server, and keep Jira keys in branches, commits and PRs. USE WHEN the user says 'create a Jira ticket', 'what is ABC-123', 'move to In Review', 'link the PR', 'create follow-ups from the RCA', or picks Jira in the ChatOps menu.
---

# jira-workflow

Server: `jira` (Atlassian Rovo MCP, OAuth). Permissions are the user's own Jira permissions.

## Read

Issue details, JQL search (for example `project = ABC AND component = DevOps AND statusCategory != Done ORDER BY
priority DESC`), sprint/fixVersion contents, linked issues, Confluence runbooks.

## Create (always show the draft first, create only after "yes")

| Field | Rule |
|---|---|
| Project / type | ask once per session (Story, Task, Bug, Sub-task) |
| Summary | `[DevOps] <verb> <object> (<env>)` |
| Description | Context, Acceptance criteria (checkboxes), Links (run, PR, dashboard), no secrets |
| Labels / component | `devops` + area (`ci`, `helm`, `terraform`, `monitoring`, `incident`) |
| Priority | from impact; incidents follow the RCA severity |

## Update

Transitions (To Do → In Progress → In Review → Done) and comments only after confirmation; link PRs by putting the key
in the branch name, commit message and PR title (`ABC-123: ...`) so the Jira dev panel picks them up.

## Bulk (RCA follow-ups, release scope)

Show a table of all issues to create/update; create only the rows the user approves.
