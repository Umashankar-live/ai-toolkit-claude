---
paths:
  - "docs/**"
---

# Documentation conventions

- Location `docs/`, file names lowercase kebab-case (`docs/rca/2025-01-31-qa-backend-502.md`).
- Sub-folders: `docs/rca/`, `docs/runbooks/`, `docs/plans/`, `docs/releases/`, `docs/adr/`.
- Start with a one-paragraph summary, then details. Use tables for comparisons and checklists.
- Times in UTC with the date. Link Jira keys, PRs, pipeline runs and dashboards instead of pasting long logs;
  quote at most the decisive log lines.
- Never include secrets, tokens, account passwords, internal IPs of production databases or personal data.
- RCA format: Summary, Impact, Timeline, Root cause, Contributing factors, Resolution, Prevention (each with a Jira
  key and owner), Evidence. Blameless wording.
