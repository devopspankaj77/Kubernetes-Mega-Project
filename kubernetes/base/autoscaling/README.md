# kubernetes/base/autoscaling/

| File | Targets | Mode |
|---|---|---|
| `backend-hpa.yaml` | backend Deployment | Auto (CPU 65% / mem 75%, 3-15 replicas) |
| `frontend-hpa.yaml` | frontend Deployment | Auto (CPU 75%, 3-10 replicas) |
| `vpa.yaml` | backend, frontend (Off/recommend-only), mysql (Auto) | mixed — see file comments for why |

## Prerequisites
- **HPA** needs `metrics-server` in-cluster.
- **VPA** needs the Kubernetes autoscaler project's VPA components
  installed separately (not bundled with core Kubernetes or metrics-server).

## The one rule that matters
**Never run HPA and VPA in "Auto" mode on the same metric for the same
workload** — it creates a resize/rescale feedback loop. This repo's
pattern: HPA owns replica count for stateless services; VPA runs
"Off"/recommendation-only for those same services (human reviews and
manually tunes `resources.requests`); VPA runs "Auto" only for MySQL,
which has no HPA competing with it.

## Troubleshooting / interview questions
See header comments in each file.
