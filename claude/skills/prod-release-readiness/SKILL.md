---
name: prod-release-readiness
description: Run the stg/prd release go/no-go check - versions to ship, validation, values parity, Argo CD state, image scans, Terraform plan status, monitoring, rollback plan, approvals and Jira scope - and write a readiness report. USE WHEN the user says 'are we ready for prod', 'release checklist', 'go/no-go', 'prepare prd deployment'.
---

# prod-release-readiness

## Collect

| # | Check | Source | Go when |
|---|---|---|---|
| 1 | Versions: tag per service in stg vs prd | `values-stg.yaml` / `values-prd.yaml`, `argocd` MCP | list of changes is known |
| 2 | Scope: Jira issues in the release | `jira` MCP (fixVersion / sprint), commit messages | all Done or explicitly accepted |
| 3 | stg soak: Synced + Healthy, no firing alerts 24h | `argocd`, `grafana` | true |
| 4 | Validation | `validate-helm`, `compare-helm-values --fail-on-drift` for changed charts | exit 0 |
| 5 | Images scanned | CI Trivy result / ECR findings for the prd tags | no unexcepted HIGH/CRITICAL |
| 6 | Infra | Terraform plan for prd reviewed and approved (if infra changed) | no unexpected destroy |
| 7 | Data | DB migrations backward compatible (Flyway/Liquibase) and backed up | confirmed by app team |
| 8 | Rollback | previous prd tags recorded; revert PR ready; migrations reversible or forward-fix plan | written |
| 9 | Monitoring | alerts + dashboards for new services/endpoints | present |
| 10 | Approvals / window | change approval, on-call aware, outside freeze | confirmed |

## Output

Write `docs/releases/<yyyy-mm-dd>-<release>.md`: verdict **GO / GO with conditions / NO-GO**, the table with evidence
links, blockers with owners, and the exact promotion PRs to merge in order (skill `argocd-gitops-deploy`). Do not
merge or sync anything.
