# kubernetes/base/service/

All Services here are `ClusterIP` — internal only. The Ingress
(`kubernetes/base/ingress/`) is the sole external entry point.

| Service | Selector | Consumed by |
|---|---|---|
| `frontend` | `app.kubernetes.io/name: frontend` | Ingress `/` path rule |
| `backend` | `app.kubernetes.io/name: backend` | Ingress `/api` path rule |
| `mysql` | `app.kubernetes.io/name: mysql` | backend's `DB_HOST` |

Note: `mysql-headless` (used for StatefulSet pod identity) lives in
`kubernetes/base/storage/`, not here — see that folder's README and
`mysql-service.yaml`'s header comment for why there are two separate
Service objects for the same pods.

## Why no LoadBalancer/NodePort anywhere
Every external-facing concern (TLS termination, host/path routing, rate
limiting, WAF) belongs at the Ingress layer, which is purpose-built for it
and gives you ONE audited entry point instead of several. See each
Service file's troubleshooting section for what a bypassed Ingress
actually looks like operationally (502s that don't show up if you test
against a NodePort directly).
