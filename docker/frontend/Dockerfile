# =============================================================================
# FILE: docker/frontend/Dockerfile
# PURPOSE: Multi-stage production build for the React frontend.
#
# WHY MULTI-STAGE:
#   Stage 1 ("builder") has the full Node toolchain (~1GB) needed to compile
#   the React app. Stage 2 ("runtime") copies ONLY the compiled static assets
#   into a minimal nginx image. The final image never contains node_modules,
#   source code, or build tools -> smaller attack surface, smaller image,
#   faster pulls/rollouts.
#
# BEST PRACTICE REFERENCES:
#   - CIS Docker Benchmark 4.1  (do not run as root)
#   - CIS Docker Benchmark 4.6  (add HEALTHCHECK)
#   - NIST SP 800-190           (minimize image contents)
# =============================================================================

# ---- Stage 1: Build ---------------------------------------------------------
# Pin the exact digest in real production (not just the tag) so builds are
# byte-for-byte reproducible and immune to upstream tag mutation attacks.
FROM node:20.17.0-alpine3.20 AS builder

# Metadata labels — used by scanners, provenance tools (SBOM), and humans
# doing `docker inspect` during an incident.
LABEL org.opencontainers.image.title="frontend-builder" \
      org.opencontainers.image.description="React frontend build stage" \
      org.opencontainers.image.vendor="Platform Engineering" \
      org.opencontainers.image.source="https://github.com/your-org/nginx-k8s-lab"

WORKDIR /app

# Copy ONLY manifest files first. Docker caches layers by content hash of the
# COPY source — if package*.json hasn't changed, this layer (and the
# `npm ci` layer below) is reused from cache even if application code changed.
# This is the single biggest build-speed lever in a Node Dockerfile.
COPY package.json package-lock.json ./

# `npm ci` (not `npm install`) — it is deterministic: installs EXACTLY what is
# in package-lock.json and fails if the lockfile is out of sync with
# package.json, instead of silently "fixing" it. Required for reproducible,
# auditable builds.
RUN npm ci --no-audit --no-fund

# Now copy the rest of the source. Changes here do NOT invalidate the
# npm ci layer above.
COPY . .

# Production build. CI=true makes create-react-app/most tooling fail the
# build on warnings instead of silently continuing.
ENV CI=true
RUN npm run build

# ---- Stage 2: Runtime --------------------------------------------------------
# nginx-unprivileged is purpose-built to run as a non-root user out of the
# box (listens on 8080, not 80; writable dirs pre-chowned). Using the
# vendor-hardened base is safer than manually patching the official nginx
# image's permissions.
FROM nginxinc/nginx-unprivileged:1.27-alpine3.20-slim AS runtime

LABEL org.opencontainers.image.title="frontend" \
      org.opencontainers.image.description="React SPA served by nginx" \
      org.opencontainers.image.vendor="Platform Engineering" \
      org.opencontainers.image.licenses="Apache-2.0"

# Custom nginx config: SPA fallback routing (try_files -> index.html),
# gzip, security headers, and a /healthz endpoint for probes.
COPY --chown=nginx:nginx nginx.conf /etc/nginx/conf.d/default.conf

# Copy ONLY the compiled static assets from the builder stage.
COPY --from=builder --chown=nginx:nginx /app/build /usr/share/nginx/html

# Defense in depth: explicitly declare non-root even though the base image
# already defaults to it. Explicit is safer than implicit if the base image
# changes upstream.
USER 101

EXPOSE 8080

# Kubernetes liveness/readiness probes duplicate this, but HEALTHCHECK is
# still required for CIS Docker Benchmark compliance and lets `docker run`
# work standalone (e.g., in local dev / docker-compose) without k8s.
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:8080/healthz || exit 1

ENTRYPOINT ["nginx", "-g", "daemon off;"]

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. Build fails at `npm ci` with "lockfile out of sync":
#      -> package.json was edited without running `npm install` locally to
#         regenerate package-lock.json. Run it locally, commit the lockfile.
#
# 2. Container runs but shows nginx default page instead of the app:
#      -> `builder` stage produced an empty /app/build. Check the build logs
#         for a silent failure; run `docker build --target builder .` and
#         `docker run -it <id> ls build/` to inspect.
#
# 3. "Permission denied" writing to /var/cache/nginx at runtime:
#      -> You are using the STANDARD nginx image (not nginx-unprivileged) and
#         changed USER without chown'ing nginx's writable directories first.
#
# 4. Refreshing a client-side route (e.g. /dashboard) gives 404:
#      -> nginx.conf is missing `try_files $uri /index.html;` SPA fallback.
#
# COMMON MISTAKES
# -----------------------------------------------------------------------------
# - Using `npm install` instead of `npm ci` in CI/Docker (non-deterministic).
# - Copying the whole repo before installing deps (busts the cache every
#   single commit, slow CI).
# - Running as root "just for now" — this becomes permanent technical debt.
# - Not pinning the base image tag/digest -> silent supply-chain drift.
#
# INTERVIEW QUESTIONS THIS FILE PREPARES YOU FOR
# -----------------------------------------------------------------------------
# Q: Why multi-stage builds instead of a single Dockerfile?
# A: Separates build-time dependencies from runtime dependencies, shrinking
#    the final image and removing tools an attacker could otherwise abuse
#    (compilers, shells with package managers, source code).
#
# Q: How do you keep Docker layer caching effective in a Node project?
# A: Copy dependency manifests (package*.json) and install dependencies
#    BEFORE copying application source code, so source-only changes don't
#    invalidate the expensive `npm ci` layer.
#
# Q: Why `npm ci` over `npm install` in pipelines?
# A: `npm ci` is deterministic and fails fast on lockfile drift; `npm install`
#    can silently mutate the lockfile and introduce unreviewed versions.
# =============================================================================
