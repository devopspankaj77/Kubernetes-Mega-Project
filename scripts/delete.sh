#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/delete.sh
# PURPOSE: ACTUAL TEARDOWN of an entire environment — deletes the
#          namespace and everything in it, including the MySQL
#          StatefulSet's PVC (which, per kubernetes/base/storage/
#          storageclass.yaml's reclaimPolicy: Retain, leaves the
#          underlying cloud disk ORPHANED-BUT-RECOVERABLE rather than
#          immediately destroyed — this script does not undo that
#          safety net, it just deletes the Kubernetes-level objects).
#          Deliberately a SEPARATE script from cleanup.sh (routine,
#          low-risk housekeeping) so the two can never be confused —
#          "cleanup" and "delete" are different words for a reason.
#
# USAGE:
#   ./scripts/delete.sh dev
# =============================================================================
set -euo pipefail

ENV="${1:-}"
if [[ -z "$ENV" ]]; then
  echo "Usage: $0 <env>" >&2
  exit 1
fi
NAMESPACE="webapp-${ENV}"

if [[ "$ENV" == "prod" ]]; then
  echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
  echo "!! Refusing to delete 'prod' via this script."
  echo "!! Production teardown (if genuinely required — e.g. decommissioning"
  echo "!! this application entirely) must go through a change-managed,"
  echo "!! multi-person-reviewed process, not a single local script"
  echo "!! invocation. This restriction is intentional and not a bug."
  echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
  exit 1
fi

if ! kubectl get namespace "$NAMESPACE" >/dev/null 2>&1; then
  echo "Namespace ${NAMESPACE} doesn't exist — nothing to delete."
  exit 0
fi

echo "The following will be PERMANENTLY DELETED from namespace ${NAMESPACE}:"
kubectl get all,pvc,ingress,configmap,secret -n "$NAMESPACE" 2>/dev/null
echo
echo "This includes the MySQL StatefulSet's PersistentVolumeClaim. The"
echo "underlying cloud disk will be RETAINED (orphaned, recoverable) per"
echo "the StorageClass's reclaimPolicy — but it will require manual"
echo "operator intervention to actually recover any data from it, and the"
echo "PVC object + its binding will be gone."
echo
read -r -p "Type the namespace name (${NAMESPACE}) to confirm permanent deletion: " confirm
if [[ "$confirm" != "$NAMESPACE" ]]; then
  echo "Confirmation did not match. Aborted."
  exit 1
fi

echo "==> Deleting namespace ${NAMESPACE}..."
kubectl delete namespace "$NAMESPACE"

echo "==> Waiting for namespace deletion to complete..."
while kubectl get namespace "$NAMESPACE" >/dev/null 2>&1; do
  echo "  ...still terminating"
  sleep 5
done

echo "==> ${NAMESPACE} fully deleted."
echo "==> Reminder: this did NOT delete any cluster-scoped objects"
echo "    (PriorityClass, ClusterRoleBinding, StorageClass) — those are"
echo "    shared across environments and must be removed separately and"
echo "    deliberately if truly no longer needed by anything."

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. "still terminating" loops forever:
#    -> Same finalizer-stuck scenario documented in
#       Namespace/namespace.yaml's troubleshooting section — usually a
#       resource with a finalizer that can't complete (a LoadBalancer
#       Service whose cloud LB failed to delete). Investigate BEFORE
#       force-removing finalizers, which can leak cloud resources billing
#       forever with nothing left in Kubernetes to show for it.
# =============================================================================
