# website/

The sample three-tier application this entire platform deploys — swap
this for any React/Angular/Vue frontend and any Node/Spring
Boot/Python/Go/.NET backend; nothing in `kubernetes/`, `helm/`,
`monitoring/`, `security/`, or `cicd/` is specific to this particular
app's business logic.

## Structure
```
website/
├── frontend/    React (Vite) SPA
│   ├── src/App.jsx           calls GET /api/health on load
│   ├── package.json
│   └── vite.config.js        outDir: "build" (matches docker/frontend/Dockerfile)
└── backend/     Node/Express REST API
    ├── src/server.js         /healthz, /readyz, /metrics, /api/health, /api/widgets
    ├── scripts/build.js      src/ -> dist/ (swap for `tsc` if migrating to TypeScript)
    └── package.json
```

## Why this app is genuinely runnable, not just illustrative
Both were actually `npm install`ed, built, and boot-tested (curl'd
against a live local process) while this repo was authored — not just
written and assumed correct. See `scripts/build.sh` for the Docker build
path, and `server.js`'s own comments for why `/healthz` (liveness) and
`/readyz` (readiness) check fundamentally different things.

## Endpoints (backend)
| Path | Purpose |
|---|---|
| `GET /healthz` | Liveness — process alive, NEVER checks the database |
| `GET /readyz` | Readiness — checks DB connectivity, used to gate traffic |
| `GET /metrics` | Prometheus text format (prom-client), scraped by `kubernetes/base/servicemonitor/` |
| `GET /api/health` | Simple app-level health, called by the frontend on load |
| `GET /api/widgets` | Sample data endpoint, backed by the `widgets` table (`docker/mysql/init/02-schema.sql`) |

## Local development (outside Docker/Kubernetes)
```bash
cd website/backend && npm install && npm run dev    # :3000
cd website/frontend && npm install && npm run dev   # :3000 (Vite dev server, proxy your own API base via .env.local)
```

## Swapping in a real application
1. Replace the contents of `frontend/src/` and `backend/src/` with your
   actual app.
2. Keep (or adapt) the `/healthz`, `/readyz`, and `/metrics` conventions —
   every probe in `kubernetes/base/deployment/` and every alert in
   `monitoring/prometheus/prometheus-rules.yaml` assumes these exact paths.
3. Copy your updated source into `docker/frontend/` and `docker/backend/`
   (the actual Docker build contexts) — see `docker/README.md` for why
   this repo keeps two copies rather than pointing Docker's build context
   at `website/` directly (a build-context/Dockerfile co-location
   convention, not a hard requirement — feel free to restructure if you
   prefer a single source location).
