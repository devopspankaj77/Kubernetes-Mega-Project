#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/healthcheck.sh
# PURPOSE: Fast, human-readable health summary of an environment — what
#          you run right after a deploy, or first thing when investigating
#          an incident. Checks pod readiness, HPA status, PDB status, and
#          actually curls the app's own health endpoints through the
#          Ingress, not just "are the pods Running" (a Running pod can
#          still be failing its readinessProbe and serving zero traffic).
#
# USAGE:
#   ./scripts/healthcheck.sh prod
# =============================================================================
set -uo pipefail   # deliberately NOT -e here — we want to keep checking
                    # every category even if one check fails, and report a
                    # full summary rather than stopping at the first problem.

ENV="${1:-}"
if [[ -z "$ENV" ]]; then
  echo "Usage: $0 <env>" >&2
  exit 1
fi
NAMESPACE="webapp-${ENV}"
FAILURES=0

section() { echo; echo "=== $1 ==="; }
fail() { echo "  ✗ $1"; FAILURES=$((FAILURES+1)); }
ok() { echo "  ✓ $1"; }

section "Namespace"
if kubectl get namespace "$NAMESPACE" >/dev/null 2>&1; then
  ok "Namespace ${NAMESPACE} exists"
else
  fail "Namespace ${NAMESPACE} not found — nothing else will work, stopping here."
  exit 1
fi

section "Deployments"
for d in frontend backend; do
  desired=$(kubectl get deployment "$d" -n "$NAMESPACE" -o jsonpath='{.spec.replicas}' 2>/dev/null || echo "")
  ready=$(kubectl get deployment "$d" -n "$NAMESPACE" -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
  if [[ -z "$desired" ]]; then
    fail "Deployment/${d} not found"
  elif [[ "$ready" == "$desired" ]]; then
    ok "${d}: ${ready}/${desired} ready"
  else
    fail "${d}: only ${ready:-0}/${desired} ready"
  fi
done

section "StatefulSet (mysql)"
desired=$(kubectl get statefulset mysql -n "$NAMESPACE" -o jsonpath='{.spec.replicas}' 2>/dev/null || echo "")
ready=$(kubectl get statefulset mysql -n "$NAMESPACE" -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
if [[ -z "$desired" ]]; then
  fail "StatefulSet/mysql not found"
elif [[ "$ready" == "$desired" ]]; then
  ok "mysql: ${ready}/${desired} ready"
else
  fail "mysql: only ${ready:-0}/${desired} ready"
fi

section "HorizontalPodAutoscalers"
kubectl get hpa -n "$NAMESPACE" --no-headers 2>/dev/null | while read -r line; do
  name=$(echo "$line" | awk '{print $1}')
  targets=$(echo "$line" | awk '{print $3}')
  if [[ "$targets" == *"<unknown>"* ]]; then
    echo "  ✗ ${name}: metrics unavailable (is metrics-server installed?)"
  else
    echo "  ✓ ${name}: ${targets}"
  fi
done

section "PodDisruptionBudgets"
kubectl get pdb -n "$NAMESPACE" --no-headers 2>/dev/null | while read -r line; do
  name=$(echo "$line" | awk '{print $1}')
  allowed=$(echo "$line" | awk '{print $4}')
  echo "  → ${name}: ${allowed} disruptions currently allowed"
done

section "Recent warning events (last 15 min)"
kubectl get events -n "$NAMESPACE" --field-selector type=Warning \
  --sort-by='.lastTimestamp' 2>/dev/null | tail -10 || echo "  (none, or events API unavailable)"

section "Application endpoints (via Ingress)"
INGRESS_HOST=$(kubectl get ingress webapp-ingress -n "$NAMESPACE" -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || echo "")
if [[ -n "$INGRESS_HOST" ]]; then
  if curl -sf --max-time 5 "https://${INGRESS_HOST}/api/health" >/dev/null 2>&1; then
    ok "https://${INGRESS_HOST}/api/health responds"
  else
    fail "https://${INGRESS_HOST}/api/health did not respond (DNS not propagated yet? cert not issued yet? check separately before assuming an app bug)"
  fi
else
  fail "No Ingress host found for ${NAMESPACE}"
fi

section "Summary"
if [[ "$FAILURES" -eq 0 ]]; then
  echo "All checks passed."
  exit 0
else
  echo "${FAILURES} check(s) failed — see above."
  exit 1
fi

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. HPA shows "<unknown>" for every target:
#    -> metrics-server isn't installed or isn't reachable — see
#       kubernetes/base/autoscaling/README.md's prerequisite note.
#
# 2. Everything shows healthy here but users still report errors:
#    -> This script checks INFRASTRUCTURE health (pods ready, endpoints
#       responding), not business-logic correctness. Check
#       monitoring/prometheus/prometheus-rules.yaml's alerts and
#       application logs (Loki) next.
# =============================================================================
