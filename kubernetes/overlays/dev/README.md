# kubernetes/overlays/dev/

Cheapest-footprint environment that still runs the REAL manifests — no
security shortcuts, only scale-down.

| Setting | Base | Dev override |
|---|---|---|
| Namespace | (n/a) | `webapp-dev` |
| Replicas | 3 / 3 | 1 / 1 |
| Image tag | `1.4.2` (pinned) | `dev` (mutable, tracks latest merge) |
| HPA range | 3-15 / 3-10 | 1-3 / 1-2 |
| PDB | `minAvailable: 2` | `minAvailable: 0` (impossible to satisfy at replicas:1) |
| TopologySpreadConstraints | present | removed (single-node cluster friendly) |
| cert-manager issuer | `letsencrypt-prod` | `letsencrypt-staging` |
| Ingress host | `webapp.example.com` | `dev.webapp.example.com` |

## Apply
```bash
kubectl apply -k kubernetes/overlays/dev
```

## Verify before applying (always do this for a new overlay)
```bash
kubectl kustomize kubernetes/overlays/dev | less
kubectl apply -k kubernetes/overlays/dev --dry-run=server
```

## Why `:dev` mutable tags are safe here but nowhere else
Kyverno's `disallow-latest-tag` policy (`security/kyverno/`) targets the
`webapp-prod` namespace specifically in this repo's example scope — dev's
fast-iteration tag-tracking workflow trades the rollback-determinism
guarantee (see that policy's rationale) for deploy speed, an acceptable
tradeoff ONLY for a disposable, non-production environment. Never extend
that policy exception to qa/uat/stage/prod.
