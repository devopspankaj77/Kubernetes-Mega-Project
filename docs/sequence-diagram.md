# Sequence Diagram — Request Lifecycle

## A user loading the app and fetching data

```mermaid
sequenceDiagram
    participant U as Browser
    participant LB as Cloud LB
    participant IC as Ingress Controller
    participant FE as Frontend (nginx)
    participant BE as Backend (Node)
    participant DB as MySQL

    U->>LB: GET https://webapp.example.com/
    LB->>IC: forward (TLS terminated at Ingress)
    IC->>FE: route "/" to frontend Service
    FE-->>IC: index.html + JS bundle
    IC-->>U: 200 OK

    Note over U: Browser executes React app,<br/>fetches runtime-config.json,<br/>then calls the API

    U->>LB: GET /api/widgets
    LB->>IC: forward
    IC->>BE: route "/api" to backend Service
    BE->>BE: readinessProbe already confirmed<br/>DB connectivity — safe to query
    BE->>DB: SELECT id, name FROM widgets LIMIT 50
    DB-->>BE: rows
    BE-->>IC: 200 OK, JSON
    IC-->>U: 200 OK, JSON
    U->>U: render widget list
```

## A deploy triggering a rolling update (zero-downtime)

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant CI as CI Pipeline
    participant Git as Git Repo
    participant Argo as ArgoCD
    participant K8s as Kubernetes API
    participant Old as Old Pod
    participant New as New Pod
    participant Svc as Service Endpoints

    Dev->>CI: push commit / merge PR
    CI->>CI: build, test, scan, sign, push image
    CI->>Git: commit new image tag to kubernetes/overlays/<env>/
    Git-->>Argo: webhook / poll detects change
    Argo->>K8s: apply updated Deployment manifest

    K8s->>New: create new ReplicaSet pod (maxSurge: 1)
    New->>New: startupProbe passing
    New->>New: readinessProbe passing
    K8s->>Svc: add New pod to endpoints
    Note over Svc: Old AND New both receiving<br/>traffic briefly (maxSurge)

    K8s->>Old: send SIGTERM (maxUnavailable: 0 respected —<br/>only after New is Ready)
    Old->>Svc: preStop hook sleeps 5s,<br/>removed from endpoints
    Old->>Old: drain in-flight requests, exit 0

    Note over Svc: Only New pod(s) remain —<br/>zero dropped requests throughout
```

## Interview questions this illustrates
- Why does the readiness probe (not liveness) gate whether a pod receives
  traffic during a rollout?
- Where exactly does the `preStop` sleep close a race condition, and what
  would break without it? (See `kubernetes/base/deployment/README.md`.)
- Why does ArgoCD apply the change instead of the CI pipeline doing
  `kubectl apply` directly? (See `cicd/gitops/README.md`.)
