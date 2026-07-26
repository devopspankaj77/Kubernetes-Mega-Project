#!/usr/bin/env bash
# =============================================================================
# FILE: scripts/verify.sh
# PURPOSE: PRE-FLIGHT check — run BEFORE deploying to a cluster for the
#          first time (or after any cluster-level change) to confirm every
#          prerequisite this repo assumes actually exists. Distinct from
#          healthcheck.sh (which checks an ALREADY-DEPLOYED app's runtime
#          health) — this script checks the CLUSTER's readiness to accept
#          a deployment at all. Directly implements the pre-flight list
#          documented in kubernetes/overlays/prod/kustomization.yaml's
#          apply comments.
#
# USAGE:
#   ./scripts/verify.sh
# =============================================================================
set -uo pipefail

FAILURES=0
ok() { echo "  ✓ $1"; }
fail() { echo "  ✗ $1"; FAILURES=$((FAILURES+1)); }
warn() { echo "  ! $1"; }

echo "=== Local tooling ==="
for tool in kubectl kustomize helm; do
  if command -v "$tool" >/dev/null 2>&1; then
    ok "$tool installed ($(${tool} version --short 2>/dev/null || ${tool} version --client 2>/dev/null | head -1 || echo 'version unknown'))"
  else
    fail "$tool not installed"
  fi
done
for tool in kubeconform conftest cosign syft trivy; do
  if command -v "$tool" >/dev/null 2>&1; then
    ok "$tool installed"
  else
    warn "$tool not installed (used by scripts/deploy.sh and cicd/ pipelines — install before relying on those)"
  fi
done

echo
echo "=== Cluster connectivity ==="
if kubectl cluster-info >/dev/null 2>&1; then
  ok "kubectl can reach the cluster: $(kubectl config current-context)"
else
  fail "kubectl cannot reach a cluster — check your kubeconfig/context"
  echo
  echo "Stopping here — nothing else can be checked without cluster access."
  exit 1
fi

echo
echo "=== Required CRDs (from optional components) ==="
declare -A crds=(
  ["servicemonitors.monitoring.coreos.com"]="Prometheus Operator (monitoring/) — required before kubernetes/base/servicemonitor/ or overlays/prod"
  ["certificates.cert-manager.io"]="cert-manager — required before kubernetes/base/ingress TLS annotations do anything"
  ["clusterpolicies.kyverno.io"]="Kyverno — optional, only if using security/kyverno/"
  ["constrainttemplates.templates.gatekeeper.sh"]="OPA Gatekeeper — optional, only if using security/opa-gatekeeper/"
  ["externalsecrets.external-secrets.io"]="External Secrets Operator — required before kubernetes/overlays/prod (uses ExternalSecret)"
  ["applications.argoproj.io"]="ArgoCD — required for cicd/gitops/"
)
for crd in "${!crds[@]}"; do
  if kubectl get crd "$crd" >/dev/null 2>&1; then
    ok "$crd installed"
  else
    warn "$crd NOT installed — ${crds[$crd]}"
  fi
done

echo
echo "=== Cluster-scoped prerequisites (apply separately, never via a namespaced overlay) ==="
if kubectl get priorityclass webapp-critical >/dev/null 2>&1; then
  ok "PriorityClass webapp-critical exists"
else
  warn "PriorityClass webapp-critical missing — run: kubectl apply -f Namespace/priorityclass.yaml"
fi
if kubectl get clusterrolebinding prometheus-reader-binding >/dev/null 2>&1; then
  ok "ClusterRoleBinding prometheus-reader-binding exists"
else
  warn "ClusterRoleBinding prometheus-reader-binding missing — run: kubectl apply -f kubernetes/base/rbac/clusterrole-clusterrolebinding.yaml"
fi

echo
echo "=== StorageClass ==="
if kubectl get storageclass webapp-fast-ssd >/dev/null 2>&1; then
  ok "StorageClass webapp-fast-ssd exists"
else
  warn "StorageClass webapp-fast-ssd not found yet — will be created by kubernetes/base/storage/ on first deploy, this is just informational for a brand-new cluster"
fi

echo
echo "=== metrics-server (required for HPA) ==="
if kubectl get apiservice v1beta1.metrics.k8s.io >/dev/null 2>&1; then
  ok "metrics-server API is registered"
else
  fail "metrics-server not installed — HPA will show <unknown> targets. Minikube: 'minikube addons enable metrics-server'"
fi

echo
echo "=== Summary ==="
if [[ "$FAILURES" -eq 0 ]]; then
  echo "No blocking failures. Warnings above (if any) are for OPTIONAL components — install what your deploy actually needs before proceeding."
  exit 0
else
  echo "${FAILURES} blocking failure(s) — resolve these before deploying."
  exit 1
fi

# =============================================================================
# TROUBLESHOOTING / notes
# -----------------------------------------------------------------------------
# This script distinguishes FAIL (blocks any deploy: no cluster access, no
# metrics-server) from WARN (blocks only specific features: no cert-manager
# means TLS won't issue, but a plain HTTP dev deploy still works). Read the
# distinction before assuming every warning must be fixed first.
# =============================================================================
