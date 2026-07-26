# Security

## The layered defense model

```mermaid
flowchart TB
    subgraph "Layer 1: Supply Chain (before an image exists)"
        A1[Trivy + Grype image scan]
        A2[Cosign signing]
        A3[SBOM generation]
    end

    subgraph "Layer 2: CI-time policy (before merge)"
        B1[Conftest/OPA on rendered manifests]
        B2[Checkov IaC scan]
    end

    subgraph "Layer 3: Admission control (at kubectl apply / ArgoCD sync)"
        C1[Pod Security Standards - restricted]
        C2[Kyverno ClusterPolicies]
        C3[OPA Gatekeeper Constraints]
        C4[ArgoCD AppProject boundaries]
    end

    subgraph "Layer 4: Network (every packet, always)"
        D1[NetworkPolicy default-deny + allow-list]
    end

    subgraph "Layer 5: Runtime (a container is already executing)"
        E1[Falco syscall monitoring]
    end

    A1 --> B1 --> C1 --> D1 --> E1

    style A1 fill:#d5e8f9
    style B1 fill:#d5f9d8
    style C1 fill:#fff3cd
    style D1 fill:#ffe0b2
    style E1 fill:#f9d5d5
```

## Why five layers instead of one strong one
Each layer catches a **structurally different** class of problem — none
of them is redundant with the others:

| Layer | Catches | Cannot catch |
|---|---|---|
| Supply chain | A known-CVE'd dependency baked into the image | A perfectly patched image running malicious application logic |
| CI-time policy | A manifest that violates org policy, before merge | Anything that happens only at runtime |
| Admission control | A non-compliant resource, at the moment of apply | Behavior of an already-admitted, compliant pod |
| Network | Unauthorized pod-to-pod communication | What a pod does *within* its own allowed connections |
| Runtime | Anomalous process/file/syscall behavior in a live container | A vulnerability that's never actually exploited |

A fully compliant, network-restricted, signed-and-scanned pod can **still**
be compromised via an application-layer vulnerability in a dependency —
that's precisely the gap Falco (Layer 5) exists to close, and no earlier
layer could have caught it.

## Secret management flow

```mermaid
flowchart LR
    subgraph "Never in Git"
        Real[Real password]
    end
    Real -->|stored in| AWS[AWS Secrets Manager]
    AWS -->|synced by| ESO[External Secrets Operator]
    ESO -->|creates| K8sSecret[Native K8s Secret<br/>mysql-secret]
    K8sSecret -->|envFrom| Backend[Backend pod]
    K8sSecret -->|envFrom| MySQL[MySQL pod]

    subgraph "Alternative: no cloud secrets manager"
        Git[Git repo] -->|contains| Sealed[SealedSecret<br/>ciphertext only]
        Sealed -->|decrypted only by| Controller[in-cluster<br/>sealed-secrets controller]
        Controller --> K8sSecret2[Native K8s Secret]
    end
```

## RBAC least-privilege chain

```mermaid
flowchart TD
    CIRunner[CI Pipeline Runner] -->|Git write access ONLY| Git[(Git Repo)]
    Git -->|watched by| ArgoCD
    ArgoCD -->|AppProject restricts:<br/>which repos, which namespaces,<br/>which resource kinds| K8sAPI[Kubernetes API]
    K8sAPI -->|CI/CD ServiceAccount:<br/>no delete, no secret writes,<br/>NOT built-in 'edit' role| Namespace[webapp-prod namespace]

    style CIRunner fill:#d5f9d8
```
The CI runner never holds live cluster credentials at all — see
`cicd/gitops/README.md`. Even ArgoCD itself is bounded by an AppProject
restricting which repos/namespaces/kinds it may touch on this
project's behalf.

See also: `security/README.md` for install order and the full
Kyverno-vs-Gatekeeper decision guide.
