---
name: grafana-alert-authoring
description: Create or change Prometheus alert rules and Grafana dashboards as code for services on EKS - Amazon Managed Prometheus/Grafana or self-hosted - testing queries against real data with the grafana / prometheus-amp MCP servers. USE WHEN the user says 'add an alert', 'alert when pods restart', 'create a dashboard', 'why did this alert fire', or works under monitoring/.
---

# grafana-alert-authoring

Rules: `.claude/rules/monitoring.md`. Starters: `templates/monitoring/`.

## Which format

| Metrics backend | Rules go to | Deployed by |
|---|---|---|
| self-hosted Prometheus (kube-prometheus-stack) | `monitoring/prometheus-rules/*.yaml` (`PrometheusRule`) | Argo CD |
| Amazon Managed Prometheus | `monitoring/amp/*.yaml` (rule-file format) | Terraform `aws_prometheus_rule_group_namespace` |
| Grafana-managed alerts | provisioning YAML in `monitoring/grafana/alerting/` | Grafana provisioning / Terraform grafana provider |

## Steps

1. Write the PromQL. Useful series: `kube_pod_container_status_restarts_total`, `kube_pod_status_ready`,
   `http_server_requests_seconds_count|bucket` (Spring Boot Micrometer), `jvm_memory_used_bytes{area="heap"}`,
   `container_memory_working_set_bytes`, `kube_horizontalpodautoscaler_status_current_replicas`, `argocd_app_info`.
2. Test it: `prometheus-amp` MCP (AMP) or `grafana` MCP datasource query (self-hosted / AMG) for the last 24h. Confirm
   it returns series and would not have fired constantly. Record the result for the PR.
3. Add labels `severity`, `service`, `env`, annotations `summary`, `description`, `runbook_url`; `for:` ≥ 5m.
4. Dashboards: export JSON, set datasource to `${datasource}`, remove ids/versions, save under
   `monitoring/grafana/dashboards/`.
5. Validate YAML (`validate-pipelines --path <file>` parses YAML) and, if `promtool` is installed,
   `promtool check rules <file>` (for PrometheusRule, check the `spec` part).

"Why did this alert fire" → query the expression at the firing time, show the series that crossed the threshold, link
the dashboard panel; hand over to `incident-investigator` if it is a real incident.
