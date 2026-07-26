# docker/

## Why this folder exists
Every container this platform runs is built from a Dockerfile in here. Nothing
in `kubernetes/` should ever reference a public, un-pinned base image directly
in an app workload — all app images are built here, scanned, signed, and
pushed by CI/CD before Kubernetes ever pulls them.

## Structure
```
docker/
├── frontend/   React SPA -> static build served by nginx-unprivileged
├── backend/    Node/Express REST API
└── mysql/      Config-only hardening layer on the official MySQL image
```

## How (build locally)
```bash
docker build -t frontend:local ./docker/frontend
docker build -t backend:local  ./docker/backend
docker build -t mysql-app:local ./docker/mysql
```

## Best practices applied everywhere in this folder
- Multi-stage builds (build tools never reach the runtime image)
- Non-root runtime user in every image except MySQL (see docker/mysql/README
  in the Dockerfile header comment for why MySQL is the one exception, and
  how non-root is still enforced at the Kubernetes layer)
- `HEALTHCHECK` in every image
- Pinned base image versions (never `:latest`)
- `.dockerignore` in every build context
- OCI labels for provenance/SBOM tooling

## Troubleshooting
| Symptom | Likely cause |
|---|---|
| `npm ci` fails in CI but works locally | `package-lock.json` not committed, or committed out of sync with `package.json` |
| Image builds huge (>500MB) for a simple API | Dev dependencies leaking into runtime stage — check `npm prune --omit=dev` ran |
| `docker build` can't reach registry.npmjs.org | Corporate proxy/firewall — check the CI runner's egress allowlist |

## Interview questions this layer prepares you for
- Multi-stage build tradeoffs vs. `docker-slim`/distroless
- How you'd handle a critical CVE found by Trivy in a base image at 2am
- Why `npm ci` over `npm install` in reproducible builds
- How non-root containers interact with Kubernetes `securityContext`
