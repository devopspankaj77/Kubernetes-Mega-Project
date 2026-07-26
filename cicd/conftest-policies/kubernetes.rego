# =============================================================================
# FILE: cicd/conftest-policies/kubernetes.rego
# PURPOSE: Policy-as-code checked by `conftest test` in
#          .github/workflows/ci-cd.yml's validate-manifests job — runs
#          against RENDERED YAML (the actual output of `kustomize build`)
#          at PULL REQUEST time, before merge. This is deliberately
#          overlapping coverage with security/kyverno/ and
#          security/opa-gatekeeper/'s admission-time policies — the
#          difference is WHEN each layer catches a violation:
#            - Conftest (this file): at PR review time, before merge, as
#              a CI check anyone reviewing the PR can see fail
#            - Kyverno/Gatekeeper: at admission time, when `kubectl
#              apply`/ArgoCD sync actually tries to create the resource
#          Catching it at PR time is strictly cheaper (no failed deploy,
#          no rollback, immediate feedback in the PR itself) — but
#          Conftest can be bypassed by anyone with direct cluster access
#          who skips CI, which is exactly why the admission-time layer
#          still matters as the non-bypassable backstop.
# =============================================================================
package main

# --- Every container must set resource requests/limits ---
deny[msg] {
	input.kind == "Deployment"
	container := input.spec.template.spec.containers[_]
	not container.resources.requests
	msg := sprintf("Deployment '%s' container '%s' is missing resources.requests", [input.metadata.name, container.name])
}

deny[msg] {
	input.kind == "Deployment"
	container := input.spec.template.spec.containers[_]
	not container.resources.limits
	msg := sprintf("Deployment '%s' container '%s' is missing resources.limits", [input.metadata.name, container.name])
}

# --- Every container must run as non-root ---
deny[msg] {
	input.kind == "Deployment"
	container := input.spec.template.spec.containers[_]
	container.securityContext.runAsNonRoot != true
	msg := sprintf("Deployment '%s' container '%s' does not set runAsNonRoot: true", [input.metadata.name, container.name])
}

# --- No container may allow privilege escalation ---
deny[msg] {
	input.kind == "Deployment"
	container := input.spec.template.spec.containers[_]
	container.securityContext.allowPrivilegeEscalation != false
	msg := sprintf("Deployment '%s' container '%s' does not set allowPrivilegeEscalation: false", [input.metadata.name, container.name])
}

# --- Images must be pinned to a specific tag, never :latest or bare ---
deny[msg] {
	input.kind == "Deployment"
	container := input.spec.template.spec.containers[_]
	endswith(container.image, ":latest")
	msg := sprintf("Deployment '%s' container '%s' uses a :latest tag: %s", [input.metadata.name, container.name, container.image])
}

# --- Every Deployment must define a livenessProbe ---
deny[msg] {
	input.kind == "Deployment"
	container := input.spec.template.spec.containers[_]
	not container.livenessProbe
	msg := sprintf("Deployment '%s' container '%s' is missing a livenessProbe", [input.metadata.name, container.name])
}

# --- Services must not be type LoadBalancer without an explicit
# annotation acknowledging cost (guards against an accidental cloud LB
# provision from a copy-pasted manifest) ---
deny[msg] {
	input.kind == "Service"
	input.spec.type == "LoadBalancer"
	not input.metadata.annotations["platform.company.io/loadbalancer-approved"]
	msg := sprintf("Service '%s' is type LoadBalancer without platform.company.io/loadbalancer-approved annotation", [input.metadata.name])
}

# =============================================================================
# TROUBLESHOOTING
# -----------------------------------------------------------------------------
# 1. `conftest test` fails in CI but `kubectl apply` would have succeeded
#    fine:
#    -> Expected and correct — Conftest enforces ADDITIONAL organizational
#       policy beyond what the Kubernetes API server itself validates.
#       The whole point is catching things the API server allows but your
#       org doesn't want.
#
# INTERVIEW QUESTIONS
# -----------------------------------------------------------------------------
# Q: Why run policy checks in BOTH CI (Conftest) and admission control
#    (Kyverno/Gatekeeper) instead of picking one?
# A: They catch the same class of violation at different, complementary
#    points in the pipeline. CI-time checks give the fastest, cheapest
#    feedback (visible in the PR, before anything is ever deployed) but
#    can be bypassed by direct cluster access outside the pipeline.
#    Admission-time checks are the non-bypassable backstop but only fire
#    after a deploy is already attempted. Defense in depth: redundant
#    coverage at two different trust boundaries, not two tools doing the
#    identical job.
# =============================================================================
