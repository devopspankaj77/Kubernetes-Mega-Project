# kubernetes/overlays/stage/

Final pre-production validation environment — deliberately kept as close
to prod's actual scale/topology as affordable, unlike dev/qa/uat's
progressively scaled-down footprints.

| Setting | Base (=prod-shaped) | Stage override |
|---|---|---|
| Namespace | (n/a) | `webapp-stage` |
| Replicas | 3 / 3 | 3 / 3 (unchanged) |
| Resources | full base sizing | unchanged — deliberately NOT trimmed, so resource bugs surface here first |
| HPA range | 3-15 / 3-10 | 3-8 / 3-6 (floor matches prod, ceiling capped for cost) |
| PDB | `minAvailable: 2` | unchanged |
| cert-manager issuer | `letsencrypt-prod` | `letsencrypt-prod` (unchanged — real TLS) |
| Ingress host | `webapp.example.com` | `stage.webapp.example.com` |

## Apply
```bash
kubectl apply -k kubernetes/overlays/stage
```

## What stage is for (and isn't)
- **Is for**: load/soak testing, rehearsing the actual deploy/rollback
  procedure, catching resource-sizing bugs before prod, canary/blue-green
  rehearsal.
- **Isn't for**: functional/business sign-off — that's UAT's job. See
  `../uat/README.md` for the distinction.

## Promotion flow
The exact same pinned image tag flows `qa -> uat -> stage -> prod`
unchanged — stage validates the identical artifact that's about to reach
production, never a rebuild. See `cicd/README.md`.
