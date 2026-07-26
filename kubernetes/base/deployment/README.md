# kubernetes/base/deployment/

Stateless application workloads. MySQL is intentionally NOT here — it's a
StatefulSet in `kubernetes/base/storage/` (see that folder's README for why).

## Files
| File | Replicas | Notes |
|---|---|---|
| `frontend-deployment.yaml` | 3 | Static SPA, config via mounted volume, `readOnlyRootFilesystem: true` |
| `backend-deployment.yaml` | 3 | REST API, config via env vars, includes a Fluent Bit sidecar example |

## Every Deployment in this folder includes
- RollingUpdate with `maxUnavailable: 0` (zero-downtime deploys)
- `startupProbe` + `readinessProbe` + `livenessProbe` (three distinct
  purposes — see file header comments)
- Pod-level `securityContext` satisfying the `restricted` Pod Security
  Standard (non-root, seccomp RuntimeDefault)
- Container-level `securityContext` (dropped capabilities, no privilege
  escalation, read-only root filesystem)
- `preStop` lifecycle hook for graceful shutdown coordination with Service
  endpoint removal
- Soft pod anti-affinity + topology spread across zones
- `priorityClassName`, `nodeSelector`, and an example `toleration`
- Init containers (dependency-wait pattern for backend, config-verify
  pattern for frontend)

## Apply order
These depend on `configmap/`, `secret/`, and (for backend) `storage/`
(MySQL) already existing — see the root `kubernetes/base/kustomization.yaml`
for the full ordering, or just `kubectl apply -k kubernetes/base/`, which
lets Kustomize/the API server handle it (missing ConfigMap/Secret refs at
apply time still create the Deployment; pods just won't start until the
reference resolves, then self-heal).

## Troubleshooting & interview questions
See header comments in each file — startup/readiness/liveness distinctions
and the readOnlyRootFilesystem migration gotchas are the two things worth
being fluent in for a platform engineering interview.
