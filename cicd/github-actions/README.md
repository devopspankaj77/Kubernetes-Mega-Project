# cicd/github-actions/

The actual, functioning GitHub Actions workflow lives at
**`.github/workflows/ci-cd.yml`** (repo root) — this is a hard GitHub
platform requirement, not a style choice; workflows anywhere else are
never discovered or triggered. This folder documents that pipeline's
design without duplicating its content, so the two never drift out of
sync with each other.

## Pipeline stages (in order)
1. **Build & Test** (matrix: frontend/backend) — `npm ci`, unit tests, build
2. **SAST** — Semgrep (OWASP Top 10 ruleset)
3. **Dependency scan** — `npm audit`
4. **SonarQube** — code quality gate
5. **Secrets scan** — Gitleaks, against full git history
6. **Docker build** (matrix: frontend/backend/mysql)
7. **SBOM generation** — Syft, CycloneDX format
8. **Image scan** — Trivy AND Grype (deliberately both, see workflow's interview question)
9. **Cosign sign** — keyless, via GitHub OIDC (no stored signing key)
10. **Push image**
11. **Manifest validation** — kubeconform (schema) + Conftest/OPA (`cicd/conftest-policies/`) + Checkov
12. **Deploy Dev** — auto, commits image tag back to `kubernetes/overlays/dev/`
13. **Integration tests** — against the live dev environment
14. **Deploy QA** — auto, tags a `1.4.2-rc.N` release candidate
15. **Deploy UAT** — **manual approval gate** (GitHub Environment protection rule)
16. **Deploy Stage** — separate manual approval gate
17. **Deploy Production** — highest-scrutiny approval gate, then explicitly triggers `argocd app sync` (prod auto-sync is disabled by design)
18. **Rollback** — `argocd app rollback` on failure
19. **Notifications** — Slack/Teams, reports final status

## Required repo configuration (not expressible in the workflow YAML itself)
- **Settings → Environments**: create `dev`, `qa`, `uat`, `stage`,
  `production` environments. Add required reviewers to `uat`, `stage`,
  and (most restrictively) `production` — this is what actually creates
  the manual approval gates; the `environment:` key in the workflow only
  references them.
- **Settings → Secrets and variables → Actions**: `SONAR_TOKEN`,
  `SONAR_HOST_URL`, `REGISTRY_USERNAME`, `REGISTRY_PASSWORD`,
  `GITOPS_COMMIT_TOKEN` (a PAT with `contents: write`, since the default
  `GITHUB_TOKEN` is often blocked by branch protection from pushing to
  `main` directly), `ARGOCD_SERVER`, `ARGOCD_AUTH_TOKEN`.

## Why CI never runs `kubectl apply` directly
See `../gitops/README.md` — this pipeline only ever writes to Git
(bumping image tags in `kubernetes/overlays/*/kustomization.yaml`) and
triggers an ArgoCD sync via the ArgoCD API for prod; it never holds live
Kubernetes cluster credentials.
