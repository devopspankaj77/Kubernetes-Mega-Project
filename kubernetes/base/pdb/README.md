# kubernetes/base/pdb/

Three PodDisruptionBudgets, one per workload:

| Workload | Policy | Why |
|---|---|---|
| `backend` | `minAvailable: 2` | keep majority capacity during node drains regardless of HPA-driven replica count |
| `frontend` | `minAvailable: 2` | same reasoning |
| `mysql` | `maxUnavailable: 0` | single instance, no redundancy — this makes voluntary disruption of the DB require explicit, visible intervention rather than a silent side-effect of a node drain |

## How to test this actually works
```bash
kubectl get pdb -n webapp-prod
# ALLOWED DISRUPTIONS column shows how many pods could be evicted right now

kubectl drain <node-name> --ignore-daemonsets --dry-run=client
# shows what WOULD be evicted without actually doing it
```

## Troubleshooting / interview questions
See `pdb.yaml` header comments.
