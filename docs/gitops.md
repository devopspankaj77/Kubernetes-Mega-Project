# GitOps

## The reconciliation loop

```mermaid
flowchart LR
    Dev[Developer] -->|git push| Repo[(Git Repository<br/>source of truth)]
    CI[CI Pipeline] -->|commits image tag bump| Repo
    Repo -->|watched continuously| ArgoCD[ArgoCD Controller]
    ArgoCD -->|compares desired vs actual| Cluster[Kubernetes Cluster]
    Cluster -.->|reports current state| ArgoCD
    ArgoCD -->|OutOfSync detected| Sync[Sync: apply the diff]
    Sync --> Cluster

    SomeoneEdit[Someone runs<br/>kubectl edit directly] -.->|creates drift| Cluster
    Cluster -.->|detected as OutOfSync| ArgoCD
    ArgoCD -->|next sync REVERTS it| Cluster

    style SomeoneEdit fill:#f9d5d5
    style Repo fill:#d5e8f9
```

**The key property**: a direct `kubectl edit` against the cluster isn't a
"more current" state — it's *drift* that ArgoCD will detect and correct
back to whatever Git says, on the next sync. This is what makes Git the
actual, enforced source of truth rather than just documentation of intent.

## Application/AppProject/ApplicationSet relationship

```mermaid
flowchart TB
    AppProject[AppProject: webapp-platform<br/>— security boundary —<br/>allowed repos/namespaces/kinds]
    AppProject --> AppSet[ApplicationSet: webapp-platform<br/>— generator —]
    AppSet -->|generates| AppDev[Application: webapp-dev]
    AppSet -->|generates| AppQA[Application: webapp-qa]
    AppSet -->|generates| AppUAT[Application: webapp-uat]
    AppSet -->|generates| AppStage[Application: webapp-stage]
    AppSet -->|generates| AppProd[Application: webapp-prod]

    AppDev -->|autoSync: true| NSDev[(namespace: webapp-dev)]
    AppQA -->|autoSync: true| NSQA[(namespace: webapp-qa)]
    AppUAT -->|autoSync: false| NSUAT[(namespace: webapp-uat)]
    AppStage -->|autoSync: false| NSStage[(namespace: webapp-stage)]
    AppProd -->|autoSync: false<br/>explicit trigger only| NSProd[(namespace: webapp-prod)]

    style AppProject fill:#fff3cd
    style AppProd fill:#ffe0b2
```

## Sync wave ordering (within a single sync)

```mermaid
flowchart LR
    W1["Wave -1<br/>Namespace, ResourceQuota"] --> W2["Wave 0<br/>ConfigMap, Secret, StorageClass"]
    W2 --> W3["Wave 1<br/>StatefulSet (mysql)"]
    W3 --> W4["Wave 2<br/>Deployment (frontend, backend)"]
    W4 --> W5["Wave 3<br/>Ingress, HPA, PDB, NetworkPolicy"]
```
The database comes up before the app tier that depends on it; routing/
policy layers on top once workloads actually exist. See
`cicd/gitops/argocd-application.yaml` for why this repo's Kustomize-based
ordering doesn't currently NEED explicit wave annotations, and when you
would add them (e.g. a migration Job that must run before a Deployment).

## Rollback flow

```mermaid
sequenceDiagram
    participant Op as Operator
    participant Argo as ArgoCD
    participant Git as Git Repo
    participant K8s as Cluster

    Op->>Argo: argocd app rollback webapp-prod <revision>
    Argo->>K8s: apply the PREVIOUS synced revision's manifests
    K8s-->>Argo: healthy
    Note over Git: Git still points at the BROKEN commit —<br/>the rollback is NOT yet reflected in Git
    Op->>Git: revert the actual commit (follow-up, required)
    Note over Argo,Git: Without this follow-up, the NEXT sync<br/>would move forward again and re-break prod
```

See `scripts/rollback.sh` for the script implementing this exact flow,
and `cicd/gitops/README.md` for the full CI-writes-Git,
ArgoCD-applies-to-cluster architecture.
