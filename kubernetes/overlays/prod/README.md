# kubernetes/overlays/prod/

Production. Deliberately the *thinnest* overlay in this repo — see the
interview question at the bottom of `kustomization.yaml` for why that's a
feature, not an oversight.

| Setting | Base | Prod override |
|---|---|---|
| Namespace | (n/a) | `webapp-prod` |
| Replicas | 3 / 3 | unchanged |
| Image tag | `1.4.2` | `1.4.2` (explicit, identical — the exact build stage validated) |
| Secret management | plain `mysql-secret.yaml` template | **swapped** for `external-secrets.yaml` (real AWS Secrets Manager sync) |
| ServiceMonitor/PodMonitor | not in base's default build | **added** — requires Prometheus Operator pre-installed |
| cert-manager issuer | `letsencrypt-prod` | unchanged |
| Ingress host | `webapp.example.com` | unchanged |

## Required pre-flight (once per cluster — not per deploy)
```bash
kubectl apply -f Namespace/priorityclass.yaml
kubectl apply -f kubernetes/base/rbac/clusterrole-clusterrolebinding.yaml
# Full stack install order: see monitoring/README.md and security/README.md
```

## Apply
```bash
kubectl apply -k kubernetes/overlays/prod
```

## Always dry-run first
```bash
kubectl kustomize kubernetes/overlays/prod | less
kubectl apply -k kubernetes/overlays/prod --dry-run=server
```

## The one thing to never do
Never hand-edit an image tag directly in this file outside the CI/CD
promotion pipeline (`cicd/`) — the whole point of the
dev→qa→uat→stage→prod flow is that the artifact reaching this file has
already been validated at each prior stage. A manual edit here bypasses
every one of those gates.
