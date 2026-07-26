#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/deploy.sh
# PURPOSE: Deploy a given environment via Kustomize, WITH the same
#          pre-flight checks the CI pipelines run (kubeconform + conftest)
#          so a human running this manually gets the same safety net as
#          the automated path — this script is for local/break-glass use,
#          not a replacement for the GitOps flow (cicd/gitops/README.md).
#
# USAGE:
#   ./scripts/deploy.sh dev
#   ./scripts/deploy.sh prod --dry-run
#   SKIP_VALIDATION=1 ./scripts/deploy.sh dev   # emergency bypass, logs a warning
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV="${1:-}"
DRY_RUN=false
[[ "${2:-}" == "--dry-run" ]] && DRY_RUN=true

VALID_ENVS=(dev qa uat stage prod)

if [[ -z "$ENV" ]]; then
  echo "Usage: $0 <dev|qa|uat|stage|prod> [--dry-run]" >&2
  exit 1
fi
if [[ ! " ${VALID_ENVS[*]} " =~ " ${ENV} " ]]; then
  echo "!! Unknown environment '${ENV}'. Valid: ${VALID_ENVS[*]}" >&2
  exit 1
fi

OVERLAY_PATH="${REPO_ROOT}/kubernetes/overlays/${ENV}"
if [[ ! -d "$OVERLAY_PATH" ]]; then
  echo "!! Overlay directory not found: ${OVERLAY_PATH}" >&2
  exit 1
fi

# Extra confirmation for prod — a deliberate speed bump, not a technical
# control (the real control is the CI pipeline's manual approval gate +
# GitOps; this is just a local-script guard rail against fat-fingering
# `./scripts/deploy.sh prod` when you meant `dev`).
if [[ "$ENV" == "prod" && "$DRY_RUN" == "false" ]]; then
  read -r -p "You are about to deploy to PRODUCTION directly (bypassing GitOps/CI approval gates). Type 'yes-deploy-prod' to continue: " confirm
  if [[ "$confirm" != "yes-deploy-prod" ]]; then
    echo "Aborted."
    exit 1
  fi
  echo "!! REMINDER: prod should normally be deployed via cicd/gitops/ (ArgoCD),"
  echo "!! not this script directly. Proceeding only because you confirmed."
fi

echo "==> Rendering ${ENV} overlay..."
RENDERED="$(mktemp)"
kubectl kustomize "$OVERLAY_PATH" > "$RENDERED"

if [[ "${SKIP_VALIDATION:-0}" != "1" ]]; then
  if command -v kubeconform >/dev/null 2>&1; then
    echo "==> Validating against Kubernetes schema (kubeconform)..."
    kubeconform -strict -summary -kubernetes-version 1.30.0 "$RENDERED"
  else
    echo "!! kubeconform not installed — skipping schema validation. Install it or set SKIP_VALIDATION=1 to silence this warning." >&2
  fi

  if command -v conftest >/dev/null 2>&1; then
    echo "==> Validating against org policy (conftest)..."
    conftest test "$RENDERED" --policy "${REPO_ROOT}/cicd/conftest-policies/"
  else
    echo "!! conftest not installed — skipping policy validation." >&2
  fi
else
  echo "!! SKIP_VALIDATION=1 set — skipping kubeconform/conftest checks. Use only for genuine emergencies."
fi

if [[ "$DRY_RUN" == "true" ]]; then
  echo "==> --dry-run set. Would apply the following (server-side dry-run):"
  kubectl apply -k "$OVERLAY_PATH" --dry-run=server
  exit 0
fi

echo "==> Applying ${ENV} overlay..."
kubectl apply -k "$OVERLAY_PATH"

echo "==> Waiting for rollout..."
kubectl rollout status deployment/frontend -n "webapp-${ENV}" --timeout=180s || true
kubectl rollout status deployment/backend  -n "webapp-${ENV}" --timeout=180s || true
kubectl rollout status statefulset/mysql   -n "webapp-${ENV}" --timeout=300s || true

echo "==> Done. Run scripts/healthcheck.sh ${ENV} to verify."

rm -f "$RENDERED"

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. "kubeconform not installed" warning:
#    -> See cicd/README.md for install commands, or run with
#       SKIP_VALIDATION=1 (not recommended outside emergencies — this is
#       the same check CI runs before ANY environment deploy).
#
# 2. Rollout status times out even though pods look fine in `kubectl get
#    pods`:
#    -> `kubectl describe deployment/backend -n webapp-<env>` — often a
#       readinessProbe that's failing intermittently; rollout status
#       waits for the ENTIRE desired replica count to be continuously
#       Ready, not just briefly.
# =============================================================================
