# monitoring/

The three pillars of observability for this platform: **metrics**
(Prometheus/Grafana), **logs** (Loki/Promtail), **alerting**
(Alertmanager). Tracing (OpenTelemetry) is intentionally scoped as a
lighter-weight addition — see the note at the bottom.

## Structure
```
monitoring/
├── prometheus/
│   ├── kube-prometheus-stack-values.yaml   Helm values: Prometheus + Grafana + Alertmanager + Operator
│   └── prometheus-rules.yaml                PrometheusRule CRD — actual alert definitions
├── alertmanager/
│   └── alertmanager-config.yaml             AlertmanagerConfig CRD — routing to Slack/PagerDuty
├── grafana/
│   ├── webapp-dashboard.json                Dashboard JSON, auto-provisioned via sidecar
│   └── kustomization.yaml                   Wraps the dashboard JSON in a labeled ConfigMap
└── loki/
    ├── loki-values.yaml                     Helm values: log aggregation backend
    └── promtail-values.yaml                 Helm values: per-node log shipping agent
```

## Install order
```bash
# 1. Prometheus Operator + Prometheus + Grafana + Alertmanager (one chart)
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace \
  -f monitoring/prometheus/kube-prometheus-stack-values.yaml

# 2. Log aggregation
helm install loki grafana/loki -n monitoring -f monitoring/loki/loki-values.yaml
helm install promtail grafana/promtail -n monitoring -f monitoring/loki/promtail-values.yaml

# 3. App-specific CRDs (needs the Operator from step 1 to exist first)
kubectl apply -f monitoring/prometheus/prometheus-rules.yaml
kubectl apply -f monitoring/alertmanager/alertmanager-config.yaml
kubectl apply -k monitoring/grafana/

# 4. Now that Prometheus Operator CRDs exist, the app's ServiceMonitors
# (deliberately excluded from kubernetes/base/kustomization.yaml — see
# that file's comments) can finally be applied:
kubectl apply -k kubernetes/base/servicemonitor/
```

## What's actually wired end-to-end vs. reference pattern
| Component | Status |
|---|---|
| Backend `/metrics` (prom-client) | ✅ real, verified locally |
| MySQL metrics (mysqld_exporter sidecar) | ✅ real, deployed in the StatefulSet |
| PrometheusRule alerts | ✅ real — queries the exact metric names the app/exporter emit |
| Alertmanager Slack/PagerDuty routing | reference pattern — needs your real webhook/integration-key Secrets |
| Grafana dashboard | starter dashboard — extend per your actual traffic patterns |
| Loki/Promtail | ✅ real Helm values, ready to install |
| Fluent Bit sidecar (backend-deployment.yaml) | reference pattern — alternative log-shipping path to Promtail's DaemonSet approach; pick ONE, not both, for a given deployment (see backend-deployment.yaml comments) |

## Tracing (OpenTelemetry) — scope note
Full distributed tracing (OTel Collector DaemonSet/sidecar + a
trace backend like Tempo/Jaeger) is a substantial fourth pillar in its own
right. It is not built out in this repo to keep this phase focused — the
recommended next step is the `grafana/tempo` Helm chart (same
label/ServiceMonitor patterns as Loki above) plus adding
`@opentelemetry/auto-instrumentations-node` to `website/backend`, using
the exact same env-var/ConfigMap-driven configuration pattern already
established for metrics.

## Troubleshooting / interview questions
See header comments in each file — every file documents its own specific
failure modes.
