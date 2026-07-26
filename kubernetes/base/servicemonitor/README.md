# kubernetes/base/servicemonitor/

## Prerequisite
These are Prometheus Operator CRDs (`ServiceMonitor`, `PodMonitor`) — they
do NOT exist in a vanilla cluster. Install the Prometheus Operator (via
kube-prometheus-stack Helm chart, see `../../../monitoring/README.md`)
BEFORE applying anything in this folder, or `kubectl apply` will fail with
"no matches for kind ServiceMonitor."

## Files
| File | Scrapes | Status |
|---|---|---|
| `backend-servicemonitor.yaml` | backend `/metrics` | ✅ wired — `prom-client` instrumented in `website/backend/src/server.js`, verified locally |
| `mysql-servicemonitor.yaml` | mysqld_exporter sidecar | ✅ wired — sidecar added to `mysql-statefulset.yaml`, `metrics` port added to `mysql-headless-service.yaml` |
| (same file) PodMonitor | fluent-bit sidecar metrics | ⚠️ reference pattern only — fluent-bit is included as the sidecar-pattern example in `backend-deployment.yaml` but its container spec doesn't yet declare a named `metrics` port; add one (`containerPort: 2020, name: metrics` is fluent-bit's default) if you actually enable it, per that Deployment's comments |

Two of three are fully wired end-to-end (not just reference YAML) — verified
by actually curling `/metrics` locally before this repo was packaged.

## The #1 gotcha
Prometheus only scrapes ServiceMonitors/PodMonitors matching its
configured `serviceMonitorSelector`/`podMonitorSelector` — usually a
label like `release: <helm-release-name>`. Every file here includes it;
if you rename your kube-prometheus-stack Helm release, update this label
to match or your ServiceMonitors will silently be ignored.

## Interview questions
- ServiceMonitor vs PodMonitor?
- Why does Prometheus need a label-based selector to "find" a
  ServiceMonitor instead of watching all of them cluster-wide?
