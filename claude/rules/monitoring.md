---
paths:
  - "monitoring/**"
---

# Monitoring conventions

- Rules as code in `monitoring/`:
  - self-hosted Prometheus (kube-prometheus-stack): `PrometheusRule` CRDs in `monitoring/prometheus-rules/`
  - Amazon Managed Prometheus: plain rule files in `monitoring/amp/`, deployed with Terraform
    `aws_prometheus_rule_group_namespace`
  - dashboards: JSON in `monitoring/grafana/dashboards/`, datasource as the `${datasource}` variable
  Starters in `templates/monitoring/`.
- Every alert has labels `severity` (`critical`/`warning`/`info`), `service`, `env` and annotations `summary`,
  `description`, `runbook_url`. Use `for:` ≥ 5m except for hard-down alerts.
- Alert on symptoms first (error rate, latency, availability, saturation), causes second (restarts, OOM, heap).
- Test every expression against real data before committing (grafana or prometheus-amp MCP); record the query result
  in the PR description.
- Contact points and notification policies are provisioned as code; never edit them only in the Grafana UI.
- No secrets (webhook URLs, tokens) in files — reference them from Secrets Manager / Grafana secure fields.
