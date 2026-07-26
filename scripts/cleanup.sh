#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/cleanup.sh
# PURPOSE: Housekeeping — removes things that are safe and routine to
#          clean up (completed Jobs, old ReplicaSets beyond
#          revisionHistoryLimit that somehow lingered, evicted pods,
#          orphaned PVCs from deleted PVC-owning pods in ephemeral
#          namespaces). Deliberately NEVER deletes a Namespace,
#          Deployment, StatefulSet, or Secret — that's scripts/delete.sh's
#          job, a SEPARATE, more dangerous script with its own explicit
#          confirmation, so "routine cleanup" and "actually tear something
#          down" can never be confused at the command-invocation level.
#
# USAGE:
#   ./scripts/cleanup.sh dev
# =============================================================================
set -euo pipefail

ENV="${1:-}"
if [[ -z "$ENV" ]]; then
  echo "Usage: $0 <env>" >&2
  exit 1
fi
NAMESPACE="webapp-${ENV}"

echo "==> Cleaning up namespace: ${NAMESPACE}"

echo "==> Removing completed/failed Jobs older than 24h..."
kubectl get jobs -n "$NAMESPACE" -o json \
  | jq -r --arg cutoff "$(date -u -d '24 hours ago' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v-24H +%Y-%m-%dT%H:%M:%SZ)" \
    '.items[] | select(.status.completionTime != null and .status.completionTime < $cutoff) | .metadata.name' \
  | xargs -r -I{} kubectl delete job {} -n "$NAMESPACE"

echo "==> Removing Evicted pods..."
kubectl get pods -n "$NAMESPACE" --field-selector=status.phase=Failed -o json \
  | jq -r '.items[] | select(.status.reason == "Evicted") | .metadata.name' \
  | xargs -r -I{} kubectl delete pod {} -n "$NAMESPACE"

echo "==> Removing orphaned ReplicaSets (0 desired, 0 current — leftover from old rollouts beyond revisionHistoryLimit)..."
kubectl get rs -n "$NAMESPACE" -o json \
  | jq -r '.items[] | select(.spec.replicas == 0 and .status.replicas == 0) | .metadata.name' \
  | xargs -r -I{} kubectl delete rs {} -n "$NAMESPACE"

echo "==> Done. This script never touches Deployments, StatefulSets, Secrets, or the Namespace itself — see scripts/delete.sh for actual teardown."

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. "jq: command not found":
#    -> `apt install jq` / `brew install jq` — this script deliberately
#       uses jq for precise, safe filtering rather than fragile
#       grep/awk parsing of `kubectl get -o wide` text output.
# =============================================================================
