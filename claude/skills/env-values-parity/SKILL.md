---
name: env-values-parity
description: Compare a Helm chart's environment values files (dev, qa, stg, prd) and report keys that exist in some environments but not others. USE WHEN promoting a change to stg/prd, after adding a values key, when something works in dev but fails in another env, or the user asks 'what is different between qa and prd', 'did I miss an environment'.
---

# env-values-parity

## Steps

1. Run for the chart:
   - bash: `scripts/compare-helm-values.sh --chart <chart> [--envs dev,qa,stg,prd]`
   - pwsh: `pwsh scripts/Compare-HelmValues.ps1 -Chart <chart> [-Envs dev,qa,stg,prd]`
   Add `--fail-on-drift` / `-FailOnDrift` in CI or before a prd PR.
2. For each key missing somewhere, decide with the user:
   - feature should exist everywhere → add it with the env-appropriate value (disabled is fine);
   - key is obsolete → remove it from all files and from the templates.
3. To compare **values** (not only keys) for two envs, show a side-by-side of the flattened keys that differ:
   `helm template` both envs and diff the rendered manifests for the service.
4. Re-run until no drift. Then `helm-validate` for the chart.

Never copy secret values between files; secrets come from External Secrets.
