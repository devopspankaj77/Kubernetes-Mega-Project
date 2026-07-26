# Namespace/

Cluster-scoped and namespace-scoped isolation/governance objects, applied
BEFORE any workload manifests.

## Files (apply order matters)
1. `namespace.yaml` — creates the namespace + Pod Security Standard labels
2. `resourcequota.yaml` — namespace-wide aggregate resource ceiling
3. `limitrange.yaml` — per-container defaults/min/max
4. `priorityclass.yaml` — cluster-scoped scheduling priority tiers

```bash
kubectl apply -f Namespace/namespace.yaml
kubectl apply -f Namespace/resourcequota.yaml
kubectl apply -f Namespace/limitrange.yaml
kubectl apply -f Namespace/priorityclass.yaml
```

## Why this exists as its own top-level folder (not under kubernetes/base)
These objects are cluster-governance concerns owned by platform/SRE teams,
often applied via a separate pipeline/RBAC scope than application
Deployments, which app teams own. Keeping them physically separate makes
that ownership boundary explicit and lets you gate them behind stricter
RBAC/approval in CI/CD.

## Troubleshooting
See the header comments in each YAML file — every file documents its own
specific failure modes and `kubectl describe` commands to diagnose them.
