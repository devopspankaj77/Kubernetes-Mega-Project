#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/rollback.sh
# PURPOSE: Roll back an environment to its previous known-good state.
#          Prefers ArgoCD (rolls back to the previous Git-tracked
#          revision, keeping Git and cluster state consistent) and falls
#          back to a raw `kubectl rollout undo` only if ArgoCD isn't
#          available — the fallback path intentionally WARNS that it
#          creates GitOps drift (cluster now differs from what Git says,
#          until the next sync corrects it back to the BROKEN state you
#          just rolled back from — a real footgun worth knowing about).
#
# USAGE:
#   ./scripts/rollback.sh prod
#   ./scripts/rollback.sh prod backend      # roll back a single workload only
# =============================================================================
set -euo pipefail

ENV="${1:-}"
WORKLOAD="${2:-}"

if [[ -z "$ENV" ]]; then
  echo "Usage: $0 <env> [workload]" >&2
  exit 1
fi

NAMESPACE="webapp-${ENV}"
APP_NAME="webapp-${ENV}"

if command -v argocd >/dev/null 2>&1 && argocd app get "$APP_NAME" >/dev/null 2>&1; then
  echo "==> ArgoCD Application '${APP_NAME}' found — rolling back via ArgoCD (keeps Git/cluster consistent)."
  echo "==> History:"
  argocd app history "$APP_NAME"
  read -r -p "Enter the revision ID to roll back to (from the list above): " revision_id
  argocd app rollback "$APP_NAME" "$revision_id"
  argocd app wait "$APP_NAME" --health --timeout 300
  echo "==> Rolled back via ArgoCD. Consider also reverting the corresponding commit in kubernetes/overlays/${ENV}/ so Git matches reality — an ArgoCD rollback alone does NOT rewrite Git history, it only re-syncs an older revision; the NEXT auto-sync (dev/qa) or manual sync (uat/stage/prod) would otherwise move forward again."
  exit 0
fi

echo "!! ArgoCD not available/configured — falling back to direct kubectl rollback."
echo "!! WARNING: this creates GitOps drift. The cluster will no longer match"
echo "!! what's declared in Git. If ArgoCD (or any GitOps controller) later"
echo "!! syncs this environment, it will REVERT this rollback and reapply the"
echo "!! broken version, since Git still points at it. Follow up by reverting"
echo "!! the actual commit in kubernetes/overlays/${ENV}/kustomization.yaml."
echo

if [[ -n "$WORKLOAD" ]]; then
  echo "==> Rolling back deployment/${WORKLOAD} in ${NAMESPACE}..."
  kubectl rollout undo "deployment/${WORKLOAD}" -n "$NAMESPACE"
  kubectl rollout status "deployment/${WORKLOAD}" -n "$NAMESPACE" --timeout=180s
else
  echo "==> Rolling back frontend and backend in ${NAMESPACE}..."
  kubectl rollout undo deployment/frontend -n "$NAMESPACE"
  kubectl rollout undo deployment/backend -n "$NAMESPACE"
  kubectl rollout status deployment/frontend -n "$NAMESPACE" --timeout=180s
  kubectl rollout status deployment/backend -n "$NAMESPACE" --timeout=180s
fi

echo "==> Rollback complete. Run scripts/healthcheck.sh ${ENV} to verify."

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. `kubectl rollout undo` succeeds but the SAME bug reappears minutes
#    later:
#    -> Classic GitOps-drift symptom described above — ArgoCD (or
#       whatever's watching Git) re-synced and reapplied the still-broken
#       version from Git. Revert the actual Git commit, don't just
#       kubectl-undo repeatedly.
#
# INTERVIEW QUESTIONS
# -----------------------------------------------------------------------------
# Q: Why prefer an ArgoCD-native rollback over `kubectl rollout undo` in a
#    GitOps-managed environment?
# A: `kubectl rollout undo` only rewinds the Deployment's ReplicaSet
#    history INSIDE the cluster — it has no awareness of Git at all. In a
#    GitOps setup, Git is the source of truth ArgoCD continuously
#    reconciles TOWARD; a kubectl-only rollback is invisible to that
#    reconciliation loop and gets silently reverted on the next sync.
#    `argocd app rollback` instead moves the Application's tracked state
#    to a PREVIOUS SYNCED REVISION, which ArgoCD itself considers
#    authoritative until something changes that again — consistent with
#    how the system is actually supposed to work.
# =============================================================================
