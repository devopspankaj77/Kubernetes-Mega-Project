# kubernetes/overlays/qa/

Validates a specific, immutably-tagged release candidate before further
promotion. Unlike dev, image tags here are pinned (`1.4.2-rc.3`) and must
be bumped deliberately per release candidate — never `:latest`/`:dev`.

| Setting | Value |
|---|---|
| Namespace | `webapp-qa` |
| Replicas | 2 / 2 |
| Image tag | pinned RC tag, e.g. `1.4.2-rc.3` |
| HPA range | 2-5 / 2-4 |
| PDB | `minAvailable: 1` |
| cert-manager issuer | `letsencrypt-staging` |
| Ingress host | `qa.webapp.example.com` |

## Apply
```bash
kubectl apply -k kubernetes/overlays/qa
```

## Promotion in
The RC tag deployed here should be the SAME immutable image built once by
CI and pushed to the registry (see `cicd/`) — QA never rebuilds from
source; it only re-tags/re-points to an already-built, already-scanned
artifact. This is what "build once, promote everywhere" means in practice.
