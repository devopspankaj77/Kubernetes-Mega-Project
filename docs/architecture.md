# Architecture

## System overview

```mermaid
graph TB
    subgraph Internet
        User[Browser]
    end

    subgraph "Cloud Load Balancer"
        LB[L4/L7 Load Balancer]
    end

    subgraph "Kubernetes Cluster"
        subgraph "ingress-nginx namespace"
            Ingress[nginx Ingress Controller]
        end

        subgraph "webapp-prod namespace"
            FE[Frontend Deployment<br/>React + nginx<br/>3-10 replicas]
            BE[Backend Deployment<br/>Node/Express<br/>3-15 replicas]
            DB[(MySQL StatefulSet<br/>1 replica<br/>50Gi PVC)]
            Exporter[mysqld_exporter<br/>sidecar]
        end

        subgraph "monitoring namespace"
            Prom[Prometheus]
            Grafana[Grafana]
            Loki[Loki]
            AM[Alertmanager]
        end

        subgraph "cert-manager namespace"
            CM[cert-manager]
        end

        subgraph "argocd namespace"
            ArgoCD[ArgoCD]
        end
    end

    subgraph "External Services"
        Registry[(Container Registry)]
        SecretsManager[(AWS Secrets Manager)]
        LE[Let's Encrypt]
        Slack[Slack/PagerDuty]
    end

    User -->|HTTPS| LB
    LB --> Ingress
    Ingress -->|"/"| FE
    Ingress -->|"/api"| BE
    BE -->|3306, NetworkPolicy-restricted| DB
    DB --- Exporter

    Prom -.->|scrape /metrics| BE
    Prom -.->|scrape /metrics| Exporter
    Grafana -->|query| Prom
    Grafana -->|query| Loki
    Prom -->|alerts| AM
    AM -->|notify| Slack

    CM -->|ACME HTTP-01| LE
    CM -->|issues cert| Ingress

    ArgoCD -->|pulls manifests| GitRepo[(Git Repository)]
    ArgoCD -->|applies| FE
    ArgoCD -->|applies| BE
    ArgoCD -->|applies| DB

    BE -.->|pulls image| Registry
    FE -.->|pulls image| Registry
    BE -.->|syncs secret| SecretsManager

    style DB fill:#f9d5d5
    style FE fill:#d5e8f9
    style BE fill:#d5f9d8
```

## Component responsibilities

| Component | Responsibility | Manifests |
|---|---|---|
| Ingress Controller | TLS termination, path-based routing, rate limiting | `kubernetes/base/ingress/` |
| Frontend | Serves the compiled React SPA (static files via nginx) | `kubernetes/base/deployment/frontend-deployment.yaml` |
| Backend | REST API, business logic, MySQL client | `kubernetes/base/deployment/backend-deployment.yaml` |
| MySQL | Persistent relational data store | `kubernetes/base/storage/mysql-statefulset.yaml` |
| cert-manager | Automated TLS certificate issuance/renewal | `security/cert-manager-clusterissuer.yaml` |
| Prometheus/Grafana/Loki/Alertmanager | Metrics, dashboards, logs, alert routing | `monitoring/` |
| ArgoCD | GitOps continuous delivery | `cicd/gitops/` |
| Kyverno/Gatekeeper/Falco | Admission policy + runtime threat detection | `security/` |

## Why this shape
- **Frontend and backend are separate Deployments**, not one combined
  container — independent scaling (the API tier needs far more compute
  per request than static file serving) and independent deploy cadence.
- **The browser calls the backend directly through the Ingress**
  (`/api/*` path-routed straight to the backend Service), not through the
  frontend as a proxy — one fewer network hop, and the frontend container
  stays a pure static-file server with zero backend awareness.
- **MySQL is a StatefulSet, not a Deployment** — see
  `kubernetes/base/storage/README.md` for the full reasoning and the
  explicit production recommendation (managed database or a dedicated
  operator for real HA).

See also: `sequence-diagram.md`, `networking.md`, `storage.md`,
`security.md`, `gitops.md`, `cicd-pipeline.md`.
