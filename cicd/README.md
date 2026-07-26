# cicd/

Three CI/CD platform implementations of the SAME pipeline design, plus the
GitOps layer they all deploy through.

```
cicd/
├── gitops/                    ArgoCD Application/ApplicationSet/AppProject
├── github-actions/            README pointing to .github/workflows/ci-cd.yml (the real file)
├── azure-devops/
│   └── azure-pipelines.yml
├── jenkins/
│   └── Jenkinsfile
└── conftest-policies/
    └── kubernetes.rego        shared across all three pipelines' manifest-validation stage
```

## The pipeline design (same across all three platforms)
```
Checkout → Build → Unit Tests → SAST (Semgrep) → Dependency Scan (npm audit)
  → SonarQube → Secrets Scan (Gitleaks) → Docker Build → SBOM (Syft)
  → Image Scan (Trivy + Grype) → Cosign Sign → Push Image
  → Manifest Validation (kubeconform + Conftest/OPA + Checkov)
  → Deploy Dev → Integration Tests → Deploy QA
  → [Manual Approval] → Deploy UAT
  → [Manual Approval] → Deploy Stage
  → [Manual Approval] → Deploy Production → GitOps Sync
  → Rollback (on failure) → Notifications
```

## Critical design decision: CI never touches the cluster directly
Every deploy stage in all three pipelines does the SAME thing: **commit an
image-tag change to `kubernetes/overlays/<env>/kustomization.yaml` and
push to Git.** ArgoCD (`gitops/`) — already watching the repo — is what
actually applies that change to the cluster. See `gitops/README.md` for
the full reasoning; in short, this means none of these three pipelines
ever needs live Kubernetes credentials, only Git write access.

## Manual approval — same concept, three different mechanisms
| Platform | Mechanism | Configured where |
|---|---|---|
| GitHub Actions | `environment: uat` on a job | Repo Settings → Environments → Required reviewers |
| Azure DevOps | `environment: uat` on a deployment job | Pipelines → Environments → Approvals and checks |
| Jenkins | `input()` step, inline in the Jenkinsfile | `submitter:` parameter, directly in code |

See each pipeline file's own "interview questions" section for the deeper
tradeoff between externalized (GitHub/Azure) vs. inline (Jenkins) approval
configuration.

## Why Trivy AND Grype, not just one image scanner
Different vulnerability databases, different detection heuristics — a
newly-disclosed CVE can appear in one before the other. Redundant
coverage, not redundant effort; see any pipeline file's interview
questions section for the full reasoning.

## Pick ONE platform for a real deployment
All three are included because the spec asked for all three, and because
knowing the platform-specific mechanics (especially around approval
gates) is common interview ground. A real organization runs ONE of
these, not all three in parallel against the same repo — maintaining
three pipelines that must stay in lockstep is pure overhead with zero
benefit once you've picked a platform.

## Troubleshooting / interview questions
See each file's own header comments — failure modes differ across
platforms (GitHub token permission errors vs. Azure DevOps repo
"Contribute" permission vs. Jenkins credential-store binding issues).
