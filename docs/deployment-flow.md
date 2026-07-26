# Deployment Flow

## Promotion pipeline: commit to production

```mermaid
flowchart LR
    Commit[Developer commits] --> Build[Build & Test]
    Build --> Scan[SAST + Dependency +<br/>Secrets Scan + SonarQube]
    Scan --> Docker[Docker Build<br/>+ SBOM + Image Scan<br/>+ Cosign Sign]
    Docker --> Validate[Manifest Validation<br/>kubeconform + Conftest + Checkov]
    Validate --> Dev[Deploy Dev<br/>auto, mutable tag]
    Dev --> IT[Integration Tests]
    IT --> QA[Deploy QA<br/>auto, pinned RC tag]
    QA --> UATGate{Manual<br/>Approval}
    UATGate -->|approved| UAT[Deploy UAT<br/>same RC tag]
    UAT --> StageGate{Manual<br/>Approval}
    StageGate -->|approved| Stage[Deploy Stage<br/>same RC tag,<br/>prod-scale validation]
    Stage --> ProdGate{Manual<br/>Approval}
    ProdGate -->|approved| Prod[Deploy Production<br/>exact release tag]
    Prod --> Sync[ArgoCD Sync<br/>triggered explicitly]
    Sync --> Health{Healthy?}
    Health -->|yes| Notify[Notify: Success]
    Health -->|no| Rollback[ArgoCD Rollback]
    Rollback --> NotifyFail[Notify: Failure + Rollback]

    style UATGate fill:#fff3cd
    style StageGate fill:#fff3cd
    style ProdGate fill:#ffe0b2
    style Prod fill:#f8d7da
```

## What determinism guarantee flows through this pipeline
The **exact same image**, built and scanned **once**, flows through every
stage — QA, UAT, and Stage all reference the identical
`1.4.2-rc.N` tag; nothing is rebuilt per environment. Production promotes
that same validated artifact under its final release tag (`1.4.2`), never
a fresh build. This is why the pipeline can trust that "passed Stage"
actually predicts "will work in Production" — a rebuild at any stage
would break that guarantee (different `npm ci` resolution, different base
image digest pulled at a different moment, etc.).

## Environment progression at a glance

| Stage | Auto-deploys? | Tag | Purpose |
|---|---|---|---|
| Dev | Yes | mutable (`dev`) | Fast feedback loop |
| QA | Yes | pinned RC (`1.4.2-rc.N`) | Automated integration testing |
| UAT | No — approval required | same RC | Business/stakeholder sign-off |
| Stage | No — approval required | same RC | Operational/scale readiness |
| Prod | No — approval required | exact release | Live traffic |

See `kubernetes/overlays/*/README.md` for each environment's full
resource/scaling deltas, and `cicd/README.md` for the pipeline
implementation across all three CI platforms.
