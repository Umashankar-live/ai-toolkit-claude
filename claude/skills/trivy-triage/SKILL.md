---
name: trivy-triage
description: Triage Trivy and Amazon ECR scan findings for the Java and React images - decide upgrade vs time-boxed exception, apply the fix (base image, Maven dependency, npm package), and record exceptions. USE WHEN a pipeline fails in a Trivy scan step, ECR scan shows CRITICAL/HIGH, or the user says 'fix the CVEs', 'Trivy is failing', 'add a CVE exception'.
---

# trivy-triage

## Steps

1. Get the findings: pipeline log (skill `ci-failure-rca`), or locally `trivy image --severity HIGH,CRITICAL
   --ignore-unfixed <image>`, or ECR (`aws` MCP: `ecr describe-image-scan-findings`).
2. Group by source and fix in this order:

   | Source | Fix |
   |---|---|
   | OS packages (base image) | newer base tag (`eclipse-temurin:21-jre`, `nginx-unprivileged`), rebuild; mirror it (`ecr-image-mirror`) |
   | Java jar (Maven) | bump the dependency or Spring Boot parent; transitive → `<dependencyManagement>` override; check with `mvn dependency:tree -Dincludes=<g:a>` |
   | npm (build stage only) | not in runtime image → no action if runtime stage is nginx; otherwise `npm update <pkg>` / `overrides` in package.json |
   | No fix available | exception (below) |

3. Exception: add to `.trivyignore` at the service root:
   ```
   # <JIRA-KEY> <reason - not reachable / no fix>; owner <team>; expires 2025-12-31
   CVE-2024-XXXXX
   ```
   Max 90 days, Jira issue required, never for CRITICAL with a known exploit (KEV) without security sign-off.
4. Re-run Trivy; report before/after counts. App dependency upgrades go to the app team as a PR or Jira issue.
