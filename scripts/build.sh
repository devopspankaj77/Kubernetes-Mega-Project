#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/build.sh
# PURPOSE: Build (and optionally push) all three application images with
#          consistent tagging. This is what a CI pipeline's "Docker Build"
#          stage effectively wraps — kept as a standalone script so a
#          human can run the EXACT same build locally that CI runs,
#          eliminating "works in CI, doesn't build locally" drift.
#
# USAGE:
#   ./scripts/build.sh                       # build all three, tag=git-sha, no push
#   ./scripts/build.sh --push                # build and push
#   ./scripts/build.sh --tag v1.5.0 --push    # explicit tag
#   ./scripts/build.sh --service backend      # build only one service
# =============================================================================
set -euo pipefail   # exit on error, undefined var, or failed pipe stage — a script
                     # that silently continues after a failed `docker build` is worse
                     # than no script at all.

REGISTRY="${REGISTRY:-your-registry.example.com}"
TAG="${TAG:-$(git rev-parse --short HEAD 2>/dev/null || echo "local")}"
PUSH=false
SERVICES=(frontend backend mysql)

usage() {
  echo "Usage: $0 [--tag TAG] [--push] [--service frontend|backend|mysql]"
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag) TAG="$2"; shift 2 ;;
    --push) PUSH=true; shift ;;
    --service) SERVICES=("$2"); shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown argument: $1"; usage ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Building with tag: ${TAG}"
echo "==> Registry: ${REGISTRY}"
echo "==> Services: ${SERVICES[*]}"
echo "==> Push after build: ${PUSH}"
echo

for svc in "${SERVICES[@]}"; do
  context="${REPO_ROOT}/docker/${svc}"
  if [[ ! -d "$context" ]]; then
    echo "!! No docker/${svc} directory found — skipping" >&2
    continue
  fi

  image="${REGISTRY}/${svc}:${TAG}"
  echo "==> Building ${image}"
  docker build \
    --label "org.opencontainers.image.revision=${TAG}" \
    --label "org.opencontainers.image.created=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    -t "${image}" \
    "${context}"

  if [[ "${PUSH}" == "true" ]]; then
    echo "==> Pushing ${image}"
    docker push "${image}"
  fi
  echo
done

echo "==> Done. Built: ${SERVICES[*]/#/${REGISTRY}\/} (tag: ${TAG})"

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. "git rev-parse: not a git repository" warning on first run:
#    -> Harmless — TAG falls back to "local". Only matters if you actually
#       need a git-sha-traceable tag (i.e. before pushing anywhere real).
#
# 2. Build succeeds locally but `--push` fails with "unauthorized":
#    -> `docker login ${REGISTRY}` first — this script doesn't handle auth
#       itself, matching the CI pipelines' separate explicit login step.
# =============================================================================
