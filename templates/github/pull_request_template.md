## <JIRA-KEY>: Summary

What changes and why.

## Environments affected

- [ ] dev  - [ ] qa  - [ ] stg  - [ ] prd

## DevOps checklist

- [ ] Validation scripts run for changed areas (helm / values parity / pipelines / terraform) and exit 0
- [ ] Every env values file has the same keys
- [ ] No secrets, tokens or static AWS keys; images from ECR only
- [ ] Terraform plan attached (if infra changed) - no unexpected destroy/replace
- [ ] Alerts / dashboards updated if behaviour changed
- [ ] Rollback plan: <revert this PR / previous tag / other>

## Evidence

Validation output, plan summary, screenshots or links.
