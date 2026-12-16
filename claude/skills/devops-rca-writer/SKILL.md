---
name: devops-rca-writer
description: Write a blameless root cause analysis document for an incident, failed deployment or production defect from collected evidence, in the team's RCA format under docs/rca/. USE WHEN the user says 'write an RCA', 'post-mortem', 'document this incident', or after incident-investigator or ci-failure-rca found the cause.
---

# devops-rca-writer

## Steps

1. Gather (from the conversation or ask): incident title, env, services, start/detect/mitigate/resolve times (UTC),
   impact (users, requests, data), evidence links, cause, fix, follow-ups.
2. Write `docs/rca/<yyyy-mm-dd>-<env>-<short-slug>.md`:

```
# RCA: <title>
| Date | Env | Services | Severity | Duration | Author | Jira |

## Summary            (3-5 sentences: what happened, impact, cause, fix)
## Impact             (who/what, numbers)
## Timeline (UTC)     (detect → mitigate → resolve; include deploys/PRs)
## Root cause         (the technical cause, with the decisive evidence)
## Contributing factors
## Resolution         (what fixed it, links to PR/run)
## Detection          (how we found out; how fast; what alert should have fired)
## Prevention         (| action | type: prevent/detect/mitigate | owner | Jira | due |)
## Evidence           (links, 5-15 decisive log lines max)
```

3. Blameless wording (systems and process, not people). No secrets, tokens or personal data.
4. Offer to create the Prevention items in Jira (skill `jira-workflow`) after the user confirms them.
