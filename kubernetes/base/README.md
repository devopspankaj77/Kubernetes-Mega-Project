# kubernetes/base/

The production-shaped foundation every environment overlay
(`../overlays/*`) patches. Every subfolder here has its own README with
full detail — this file is the map.

## Subfolders (apply order matters — Kustomize handles this automatically via `kubectl apply -k .`)
| Folder | Contains |
|---|---|
| `configmap/` | Non-secret config for all three services |
| `secret/` | Plain template, External Secrets, Sealed Secrets, imagePullSecrets |
| `storage/` | StorageClass, MySQL headless Service, MySQL StatefulSet |
| `deployment/` | Frontend and backend Deployments |
| `service/` | ClusterIP Services for all three tiers |
| `ingress/` | TLS-terminating Ingress with path-based routing |
| `autoscaling/` | HPA (frontend, backend) + VPA (all three) |
| `pdb/` | PodDisruptionBudgets |
| `rbac/` | ServiceAccounts, Roles, RoleBindings, ClusterRole example |
| `networkpolicy/` | Default-deny + explicit allow-list |
| `servicemonitor/` | Prometheus scrape configs (requires Prometheus Operator CRDs — not in the default `kubectl apply -k .` build, see `kustomization.yaml`) |

## Build and inspect without applying anything
```bash
kubectl kustomize kubernetes/base/ | less
```

## Deliberately excluded from this base build
- `servicemonitor/` — requires cluster-scoped CRDs that may not exist yet
- `rbac/clusterrole-clusterrolebinding.yaml` — cluster-scoped, applied separately
- `secret/external-secrets/`, `secret/sealed-secret/` — alternative
  patterns, opted into per-overlay (see `../overlays/prod/kustomization.yaml`)

Each exclusion is explained in-line in `kustomization.yaml` and in the
relevant subfolder's own README — this isn't an oversight, it's Kustomize's
namespace-transform and security-sandboxing behavior working correctly
with cluster-scoped/optional resources.

## This IS "production shape"
Every other environment overlay in `../overlays/` is a set of DOWNWARD
deltas from what's here (smaller resource requests, relaxed scheduling
constraints, mutable tags) — not upward. See `../overlays/prod/README.md`'s
interview question for why prod's own overlay is the thinnest of the five.
