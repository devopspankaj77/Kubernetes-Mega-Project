# docs/

| Document | Covers |
|---|---|
| `architecture.md` | System diagram, component responsibilities, design rationale |
| `sequence-diagram.md` | Request lifecycle, rolling-update sequence |
| `deployment-flow.md` | Full dev→qa→uat→stage→prod promotion pipeline |
| `networking.md` | NetworkPolicy traffic matrix, Ingress routing |
| `storage.md` | PVC lifecycle, StatefulSet volume binding, cross-cloud storage mapping |
| `cicd-pipeline.md` | Pipeline stages, three-platform comparison, security scanning layers |
| `security.md` | The five-layer defense model, secret management flow, RBAC chain |
| `gitops.md` | ArgoCD reconciliation loop, Application/AppProject/ApplicationSet relationship, sync waves |
| `deployment-guide.md` | Step-by-step: Minikube → AKS → EKS → GKE |

All diagrams are Mermaid, rendered natively by GitHub/GitLab — no
external tooling needed to view them; open any `.md` file directly.

Every diagram cross-references the actual manifests/scripts it
illustrates rather than standing alone — treat these as a reading guide
into the repo, not a separate spec.
