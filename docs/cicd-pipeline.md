# CI/CD Pipeline

## Full pipeline stage diagram

```mermaid
flowchart TD
    A[Checkout] --> B[Build]
    B --> C[Unit Tests]
    C --> D[SAST - Semgrep]
    D --> E[Dependency Scan - npm audit]
    E --> F[SonarQube Quality Gate]
    F --> G[Secrets Scan - Gitleaks]
    G --> H[Docker Build]
    H --> I[SBOM - Syft]
    I --> J[Image Scan - Trivy + Grype]
    J --> K[Cosign Sign - keyless/OIDC]
    K --> L[Push Image]
    L --> M[Manifest Validation]
    M --> M1[kubeconform]
    M --> M2[Conftest/OPA]
    M --> M3[Checkov]
    M1 --> N[Deploy Dev]
    M2 --> N
    M3 --> N
    N --> O[Integration Tests]
    O --> P[Deploy QA]
    P --> Q{Manual Approval}
    Q -->|approved| R[Deploy UAT]
    R --> S{Manual Approval}
    S -->|approved| T[Deploy Stage]
    T --> U{Manual Approval}
    U -->|approved| V[Deploy Production]
    V --> W[GitOps Sync - ArgoCD]
    W --> X{Health Check}
    X -->|pass| Y[Notifications: Success]
    X -->|fail| Z[Rollback]
    Z --> Y2[Notifications: Failure]

    style J fill:#f9d5d5
    style K fill:#f9d5d5
    style Q fill:#fff3cd
    style S fill:#fff3cd
    style U fill:#fff3cd
    style V fill:#ffe0b2
```

## Three platforms, one design

```mermaid
graph LR
    subgraph "Same pipeline design"
        Design[Build → Scan → Sign → Validate →<br/>Dev → QA → UAT → Stage → Prod]
    end
    Design -.implemented in.-> GHA[GitHub Actions<br/>.github/workflows/ci-cd.yml]
    Design -.implemented in.-> ADO[Azure DevOps<br/>cicd/azure-devops/azure-pipelines.yml]
    Design -.implemented in.-> Jenkins[Jenkins<br/>cicd/jenkins/Jenkinsfile]

    GHA --> Approval1["environment: uat<br/>(repo Settings)"]
    ADO --> Approval2["environment: uat<br/>(Pipelines → Environments)"]
    Jenkins --> Approval3["input() step<br/>(inline in Jenkinsfile)"]
```

## Security scanning defense-in-depth
```mermaid
flowchart LR
    Code[Source Code] --> Semgrep[Semgrep<br/>code-pattern SAST]
    Code --> Gitleaks[Gitleaks<br/>secrets in git history]
    Deps[package-lock.json] --> Audit[npm audit<br/>known-CVE dependencies]
    Deps --> Sonar[SonarQube<br/>code quality + coverage]
    Image[Built Docker Image] --> Trivy[Trivy]
    Image --> Grype[Grype]
    Manifests[Rendered K8s YAML] --> Kubeconform[kubeconform<br/>schema validation]
    Manifests --> Conftest[Conftest/OPA<br/>org policy]
    Manifests --> Checkov[Checkov<br/>IaC misconfig]
    Running[Running Cluster] --> Kyverno[Kyverno/Gatekeeper<br/>admission control]
    Running --> Falco[Falco<br/>runtime syscall monitoring]
```
Six different tool categories, each catching a class of problem the
others structurally cannot — see `cicd/README.md` and `security/README.md`
for why this redundancy is intentional, not wasteful.
