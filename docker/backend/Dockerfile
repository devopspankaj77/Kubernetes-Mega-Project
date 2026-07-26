# =============================================================================
# FILE: docker/backend/Dockerfile
# PURPOSE: Multi-stage production build for the Node.js/Express REST API.
# =============================================================================

# ---- Stage 1: Dependencies ---------------------------------------------------
# Isolated dep-install stage so `npm ci` layer caches independently of any
# later COPY of source, and so we can install with devDependencies for any
# build step (e.g. TypeScript) without shipping them to runtime.
FROM node:20.17.0-alpine3.20 AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

# ---- Stage 2: Build (TypeScript compile / lint / test) -----------------------
FROM node:20.17.0-alpine3.20 AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
# If this is a plain JS Express app, `npm run build` can be a no-op script.
# Keeping the stage means TS projects and JS projects share one Dockerfile.
RUN npm run build --if-present && npm prune --omit=dev

# ---- Stage 3: Runtime ---------------------------------------------------------
FROM node:20.17.0-alpine3.20 AS runtime

LABEL org.opencontainers.image.title="backend-api" \
      org.opencontainers.image.description="Node.js Express REST API" \
      org.opencontainers.image.vendor="Platform Engineering"

# Alpine's `node` user/group already exist in the official image (uid 1000).
# We reuse it instead of inventing a new one — one less thing to keep in
# sync with the securityContext.runAsUser field in the k8s Deployment.
ENV NODE_ENV=production \
    PORT=3000

WORKDIR /app

# dumb-init reaps zombie processes and correctly forwards SIGTERM to Node so
# `kubectl delete pod` / rolling updates trigger a real graceful shutdown
# instead of Node ignoring signal 1 (a classic containerized-Node gotcha).
RUN apk add --no-cache dumb-init=1.2.5-r3

COPY --from=builder --chown=node:node /app/node_modules ./node_modules
COPY --from=builder --chown=node:node /app/dist ./dist
COPY --from=builder --chown=node:node /app/package.json ./package.json

# Drop root BEFORE running anything.
USER node

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD node -e "require('http').get('http://127.0.0.1:3000/healthz', r => process.exit(r.statusCode===200?0:1)).on('error', () => process.exit(1))"

ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "dist/server.js"]

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. Pod stuck 30s in "Terminating" on every rollout:
#      -> Missing dumb-init/tini as PID 1. Node.js does not forward SIGTERM
#         to child processes by default when run directly as PID 1; k8s waits
#         out `terminationGracePeriodSeconds` then SIGKILLs.
#
# 2. "Cannot find module" at runtime despite building fine:
#      -> `npm prune --omit=dev` removed a package that's actually needed at
#         runtime because it was incorrectly listed under devDependencies.
#
# 3. Healthcheck/probe fails immediately after deploy but app is fine:
#      -> `start-period`/`initialDelaySeconds` too short for cold-start
#         (DB connection pool warmup, etc). Tune startupProbe, not
#         livenessProbe, for slow-starting apps.
#
# INTERVIEW QUESTIONS
# -----------------------------------------------------------------------------
# Q: Why do you need dumb-init/tini in a Node container?
# A: Node was never designed to run as PID 1. PID 1 has special kernel
#    responsibilities (reaping zombies, default signal handling) that Node
#    doesn't implement. An init system forwards signals correctly and reaps
#    orphaned children, enabling fast, clean graceful shutdown.
#
# Q: Difference between `npm ci` in the deps stage vs prune in build stage?
# A: `npm ci` installs the full dependency tree (including dev deps needed to
#    run a TS/webpack build). `npm prune --omit=dev` then removes dev-only
#    packages before that layer is copied into the runtime stage, so the
#    final image doesn't ship compilers/test frameworks.
# =============================================================================
