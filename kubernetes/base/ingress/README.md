# kubernetes/base/ingress/

Single external entry point for the whole platform: TLS termination,
host/path routing, and edge hardening (rate limits, body size caps,
security headers).

## Prerequisites (install once per cluster, not part of this repo's app deploy)
```bash
# ingress-nginx controller
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm install ingress-nginx ingress-nginx/ingress-nginx -n ingress-nginx --create-namespace

# cert-manager (for automatic TLS via Let's Encrypt)
helm repo add jetstack https://charts.jetstack.io
helm install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set installCRDs=true
# then apply security/cert-manager-clusterissuer.yaml (Phase 6)
```

## Routing table
| Path | Backend Service | Port |
|---|---|---|
| `/api` | `backend` | 80 |
| `/` | `frontend` | 80 |

## Per-cloud Ingress controller notes
See `ingress.yaml`'s header comment for the annotation swaps needed for
AWS ALB Ingress Controller, Azure AGIC, and GKE Ingress — the path
`rules:` block is identical across all of them; only `ingressClassName`
and the annotation set change.

## Troubleshooting & interview questions
See `ingress.yaml` header comments — covers 404s despite healthy pods,
stuck certificate issuance, and the double-TLS-termination redirect loop
(a very common real-world incident when a cloud LB sits in front of
ingress-nginx).
