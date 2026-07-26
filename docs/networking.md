# Networking

## Traffic flow and NetworkPolicy enforcement

```mermaid
flowchart TB
    subgraph "Outside cluster"
        Browser
    end

    subgraph "ingress-nginx namespace"
        IngressCtrl[Ingress Controller]
    end

    subgraph "webapp-prod namespace — default-deny-all baseline"
        direction TB
        FE[Frontend pods]
        BE[Backend pods]
        MySQL[(MySQL pod)]
    end

    subgraph "kube-system namespace"
        DNS[CoreDNS]
    end

    Browser -->|"443, TLS"| IngressCtrl
    IngressCtrl -->|"allowed: allow-ingress-to-frontend<br/>port 8080"| FE
    IngressCtrl -->|"allowed: allow-ingress-to-backend<br/>port 3000"| BE
    BE -->|"allowed: allow-backend-to-mysql<br/>+ allow-backend-egress-to-mysql<br/>port 3306"| MySQL
    BE -->|"allowed: allow-backend-egress-https<br/>port 443"| Internet((Third-party APIs))
    FE -.->|"allowed: allow-dns-egress"| DNS
    BE -.->|"allowed: allow-dns-egress"| DNS
    MySQL -.->|"allowed: allow-dns-egress"| DNS

    FE -.->|"BLOCKED — no policy allows this"| MySQL
    Browser -.->|"BLOCKED — Ingress only routes / and /api"| MySQL

    style MySQL fill:#f9d5d5
    style FE fill:#d5e8f9
    style BE fill:#d5f9d8
```

## The complete allow-list (everything else is denied)

| From | To | Port | Policy file |
|---|---|---|---|
| ingress-nginx namespace | frontend | 8080 | `allow-ingress-to-frontend-backend.yaml` |
| ingress-nginx namespace | backend | 3000 | `allow-ingress-to-frontend-backend.yaml` |
| backend | mysql | 3306 | `allow-backend-to-mysql.yaml` + `allow-egress.yaml` |
| backend | internet | 443 | `allow-egress.yaml` |
| any pod | kube-dns | 53 | `allow-egress.yaml` |

Notably absent: **frontend → backend** (the browser calls the backend
directly through the Ingress, not via the frontend as a proxy) and
**anything → mysql except backend**.

## Why default-deny + explicit-allow, not the reverse
A cluster with no NetworkPolicy at all is fully open by default — any pod
can reach any other pod. Starting from `default-deny-all` and punching
explicit holes means a **newly added pod is unreachable until someone
deliberately writes a rule for it** — fail closed, not fail open. See
`kubernetes/base/networkpolicy/README.md` for the full reasoning and how
to verify enforcement (NetworkPolicy is a no-op without a CNI that
actually enforces it — Calico, Cilium, etc.).

## Ingress routing
```mermaid
flowchart LR
    A["/api/*"] -->|Prefix match| Backend[backend Service :3000]
    B["/*"] -->|Prefix match, catch-all| Frontend[frontend Service :8080]
```
Path precedence matters: `/api` must be listed before the catch-all `/`
in `kubernetes/base/ingress/ingress.yaml`, or every request would match
the frontend rule first.
