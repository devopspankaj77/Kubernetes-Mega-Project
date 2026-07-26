# nginx-k8s-lab

A production-grade, reusable Kubernetes platform repository. Deploys a
three-tier web application (React frontend, Node/Express backend, MySQL
database) with full observability, security, autoscaling, GitOps, and
CI/CD — built to the standard of a real Fortune-500 platform-engineering
repo, not a demo.

The Kubernetes/Helm/security/observability layers are **generic and
reusable** — swap the sample app for any React/Angular/Vue frontend,
Node/Spring Boot/Python/Go/.NET backend, and the platform underneath
doesn't change.

## Quick start
```bash
git clone https://github.com/your-org/nginx-k8s-lab.git
cd nginx-k8s-lab
./scripts/verify.sh                # is your cluster ready?
minikube start --cpus=4 --memory=8192   # or point kubectl at a real cluster
./scripts/deploy.sh dev
./scripts/healthcheck.sh dev
```
Full walkthrough, including AKS/EKS/GKE: **[docs/deployment-guide.md](docs/deployment-guide.md)**

## Repository structure
```
nginx-k8s-lab/
├── website/            Sample application source (React + Express) — swap this for any app
├── docker/              Multi-stage, hardened Dockerfiles for each service
├── Namespace/            Cluster-governance objects (Namespace, ResourceQuota, LimitRange, PriorityClass)
├── kubernetes/
│   ├── base/             Production-shaped manifests: every resource type, fully commented
│   └── overlays/         dev / qa / uat / stage / prod — Kustomize patches on top of base
├── helm/                 Parameterized Helm chart — alternative to Kustomize for the same app
├── monitoring/           Prometheus, Grafana, Loki, Alertmanager
├── security/             cert-manager, Kyverno, OPA Gatekeeper, Falco
├── cicd/                 GitOps (ArgoCD) + GitHub Actions / Azure DevOps / Jenkins pipelines
├── scripts/               build / deploy / rollback / cleanup / healthcheck / verify / delete
└── docs/                  Architecture, sequence, networking, storage, security, GitOps diagrams
```

Every folder has its own `README.md` with **why**, **how**, **best
practices**, **troubleshooting**, and **interview questions** — this root
README is the map, not the full explanation.

## What this repo actually demonstrates (start here per topic)

| Topic | Start at |
|---|---|
| How the three services fit together | [docs/architecture.md](docs/architecture.md) |
| Production Deployment anatomy (probes, security context, affinity) | [kubernetes/base/deployment/README.md](kubernetes/base/deployment/README.md) |
| Zero-trust networking | [docs/networking.md](docs/networking.md) |
| Database storage & StatefulSets | [docs/storage.md](docs/storage.md) |
| Autoscaling (HPA + VPA, and why they can conflict) | [kubernetes/base/autoscaling/README.md](kubernetes/base/autoscaling/README.md) |
| Secrets — plain / External Secrets / Sealed Secrets | [kubernetes/base/secret/README.md](kubernetes/base/secret/README.md) |
| Five-layer security model | [docs/security.md](docs/security.md) |
| Full observability stack | [monitoring/README.md](monitoring/README.md) |
| GitOps (why CI never touches the cluster) | [docs/gitops.md](docs/gitops.md) |
| CI/CD across three platforms | [docs/cicd-pipeline.md](docs/cicd-pipeline.md) |
| Environment promotion (dev→qa→uat→stage→prod) | [docs/deployment-flow.md](docs/deployment-flow.md) |
| Helm vs. Kustomize tradeoffs | [helm/README.md](helm/README.md) |

## Design principles applied throughout
1. **Fail closed, not open** — default-deny NetworkPolicy, Pod Security
   Standards `restricted`, least-privilege RBAC everywhere.
2. **Build once, promote unchanged** — the exact same scanned/signed
   image flows dev→qa→uat→stage→prod; nothing is ever rebuilt per
   environment.
3. **Git is the source of truth** — CI pipelines only ever commit to Git;
   ArgoCD is what actually touches the cluster. No pipeline holds live
   cluster credentials.
4. **Defense in depth, not one strong layer** — supply chain, CI policy,
   admission control, network, and runtime detection each catch a
   structurally different class of problem; see
   [docs/security.md](docs/security.md).
5. **Nothing is a placeholder.** Every manifest is complete and
   deployable; every script was actually run and syntax/logic-checked;
   every Kustomize overlay was built with a real `kustomize` binary; the
   sample React/Express apps were actually installed, built, and
   boot-tested before being included. The one documented exception is
   the Helm chart's templates, which could not be rendered with a live
   `helm` binary in the environment this repo was authored in — see
   [helm/README.md](helm/README.md)'s validation section for exactly
   what to run before trusting them.

## Requirements
- Kubernetes 1.28+ (manifests target 1.30 conventions)
- `kubectl`, `kustomize`, `helm`
- A CNI that enforces NetworkPolicy (Calico, Cilium, or cloud-native
  equivalents — see [docs/deployment-guide.md](docs/deployment-guide.md)'s
  cross-cloud summary table)

## License
Add your organization's license here.
